import AVFoundation
import Foundation
import QuartzCore

/// 曲の音を自前で合成する（外の音源なし。著作権のある曲・効果音は使わない）。
/// 値だけで書き、別のスレッドで作る。暖炉のぱちぱち・足踏みの拍・ベース・和音・印ごとのオルゴール
enum SongSynth {
    static let sampleRate = 22_050.0

    static func midi(_ m: Double) -> Double { 440 * pow(2, (m - 69) / 12) }

    /// 小節ごとの和音（主音からの半音・短調か）
    static func chords(minor: Bool) -> [(Int, Bool)] {
        minor ? [(0, true), (8, false), (3, false), (10, false)] : [(0, false), (9, true), (5, false), (7, false)]
    }

    static func render(song: Song, chart: Chart) -> [Float] {
        let sr = sampleRate
        let count = Int((chart.duration + 1.5) * sr)
        var buf = [Float](repeating: 0, count: count)
        var rng = SeededRandom(seed: UInt64(song.id) &* 7919)
        let spb = chart.secondsPerBeat
        let totalBeats = Int((chart.duration / spb).rounded(.up))
        let progression = chords(minor: song.minor)
        let root = Double(song.root)

        func add(at start: Double, length: Double, _ f: (Double) -> Double) {
            let s0 = max(0, Int(start * sr))
            let s1 = min(count, Int((start + length) * sr))
            guard s1 > s0 else { return }
            for i in s0..<s1 {
                let t = Double(i) / sr - start
                buf[i] += Float(f(t))
            }
        }

        // 拍：数える 4 拍は編み棒の「かちっ」、そのあとは足踏みの「とん」と、裏拍のしゃかしゃか
        for b in 0..<totalBeats {
            let t = Double(b) * spb
            if Double(b) < Rules.countInBeats {
                add(at: t, length: 0.08) { x in (sin(2 * .pi * 1760 * x) * 0.6 + sin(2 * .pi * 990 * x) * 0.4) * exp(-x * 60) * 0.35 }
            } else {
                add(at: t, length: 0.25) { x in sin(2 * .pi * (62 - 20 * x) * x) * exp(-x * 14) * 0.5 }
                var noise = SeededRandom(seed: UInt64(b) &+ 11)
                add(at: t + spb / 2, length: 0.06) { x in noise.uniform(-1, 1) * exp(-x * 55) * 0.05 }
            }
        }

        // 和音とベース（1 小節 = 4 拍ごと。数える拍のあとから）
        let bars = Int((Double(totalBeats) - Rules.countInBeats) / 4) + 1
        for bar in 0..<max(bars, 0) {
            let t = (Rules.countInBeats + Double(bar) * 4) * spb
            let (offset, isMinor) = progression[bar % progression.count]
            let base = root + Double(offset)
            let len = 4 * spb
            let bass = midi(base - 24)
            add(at: t, length: len) { x in (sin(2 * .pi * bass * x) + 0.3 * sin(4 * .pi * bass * x)) * exp(-x * 1.6) * 0.22 }
            for interval in [0.0, isMinor ? 3 : 4, 7] {
                let f = midi(base - 12 + interval)
                add(at: t, length: len) { x in
                    let env = min(1, x / 0.3) * max(0, 1 - x / len)
                    return sin(2 * .pi * f * x) * env * 0.045
                }
            }
        }

        // 印ごとのオルゴール（叩く所が耳でも分かる）
        for note in chart.notes {
            let bar = max(0, Int((note.beat - Rules.countInBeats) / 4))
            let (offset, isMinor) = progression[bar % progression.count]
            let tones = [0.0, isMinor ? 3 : 4, 7, 12]
            var pick = tones[(note.index * 5 + song.id) % tones.count]
            if note.kind == .purl { pick -= 12 }
            let f = midi(root + Double(offset) + 12 + pick)
            let sparkle = note.kind == .swap ? 0.35 : 0
            add(at: note.time, length: 0.45) { x in
                (sin(2 * .pi * f * x) + 0.4 * sin(4 * .pi * f * x) + sparkle * sin(6 * .pi * f * x)) * exp(-x * 7) * 0.16
            }
        }

        // 暖炉のぱちぱち（1 秒に 5 つほど）
        var t = 0.0
        while t < chart.duration + 1 {
            t += rng.uniform(0.05, 0.35)
            let amp = rng.uniform(0.02, 0.07)
            var noise = SeededRandom(seed: rng.next())
            add(at: t, length: 0.012) { x in noise.uniform(-1, 1) * amp * exp(-x * 300) }
        }

        // 終わりの和音
        if let last = chart.notes.last {
            let end = last.time + spb
            for interval in [0.0, song.minor ? 3 : 4, 7, 12] {
                let f = midi(root + interval)
                add(at: end, length: 1.4) { x in sin(2 * .pi * f * x) * exp(-x * 2.5) * 0.08 }
            }
        }

        // やわらかく丸める
        for i in 0..<count { buf[i] = Float(tanh(Double(buf[i]) * 1.2)) * 0.9 }
        return buf
    }
}

/// 曲を鳴らし、拍の正確な時計を持つ。判定はこの時計で行う（画面の描き直しに頼らない）。
/// 消音スイッチに従い、ほかのアプリの音と混ぜる
@MainActor
final class SongPlayer {
    static let shared = SongPlayer()

    /// 曲の音（切っても時計は動く）
    var musicOn = true { didSet { music.volume = musicOn ? 0.9 : 0 } }
    /// 効果音
    var effectsOn = true
    /// 撮影・UI テストでは鳴らさない
    var allowed = true

    private let engine = AVAudioEngine()
    private let music = AVAudioPlayerNode()
    private var effects: [AVAudioPlayerNode] = []
    private var nextEffect = 0
    private let format = AVAudioFormat(standardFormatWithSampleRate: SongSynth.sampleRate, channels: 1)
    private var started = false
    private var cache: [String: AVAudioPCMBuffer] = [:]

    private var usingAudio = false
    private var hostStart: Double?
    private var pausedAt: Double?
    private var latency = 0.0

    private init() {}

    private func startEngine() -> Bool {
        if started { return true }
        guard allowed, let format else { return false }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.ambient, options: [.mixWithOthers])
            try session.setActive(true)
            latency = session.outputLatency + session.ioBufferDuration
        } catch {
            return false
        }
        engine.attach(music)
        engine.connect(music, to: engine.mainMixerNode, format: format)
        for _ in 0..<5 {
            let node = AVAudioPlayerNode()
            engine.attach(node)
            engine.connect(node, to: engine.mainMixerNode, format: format)
            effects.append(node)
        }
        music.volume = musicOn ? 0.9 : 0
        do { try engine.start() } catch { return false }
        started = true
        return true
    }

    private func makeBuffer(_ samples: [Float]) -> AVAudioPCMBuffer? {
        guard let format, let b = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count)),
              let data = b.floatChannelData?[0] else { return nil }
        b.frameLength = AVAudioFrameCount(samples.count)
        samples.withUnsafeBufferPointer { src in
            guard let base = src.baseAddress else { return }
            data.update(from: base, count: samples.count)
        }
        return b
    }

    /// 曲を頭から鳴らし、時計を 0 から動かす
    func play(_ samples: [Float]) {
        stop()
        usingAudio = false
        if startEngine(), let buffer = makeBuffer(samples) {
            music.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
            music.play()
            usingAudio = true
        }
        hostStart = CACurrentMediaTime()
        pausedAt = nil
    }

    /// 曲の頭からの秒（出力の遅れを引いた、耳に届いている時刻）
    var time: Double {
        if let pausedAt { return pausedAt }
        if usingAudio, let nodeTime = music.lastRenderTime, nodeTime.isSampleTimeValid,
           let playerTime = music.playerTime(forNodeTime: nodeTime), playerTime.sampleTime > 0 {
            return Double(playerTime.sampleTime) / playerTime.sampleRate - latency
        }
        guard let hostStart else { return 0 }
        return CACurrentMediaTime() - hostStart - (usingAudio ? latency : 0)
    }

    func pause() {
        guard pausedAt == nil else { return }
        pausedAt = time
        if usingAudio { music.pause() }
    }

    func resume() {
        guard let p = pausedAt else { return }
        hostStart = CACurrentMediaTime() - p - (usingAudio ? latency : 0)
        pausedAt = nil
        if usingAudio { music.play() }
    }

    func stop() {
        if started { music.stop() }
        hostStart = nil
        pausedAt = nil
        usingAudio = false
    }

    // MARK: 効果音（音量の段階：押す 0.35・裏目 0.4・色替え 0.4・穴 0.6・連続 0.5・仕上がり 0.8・ほつれ 0.8）

    private func effect(_ key: String, seconds: Double, volume: Float, _ f: (Double) -> Double) {
        guard effectsOn, startEngine(), !effects.isEmpty else { return }
        let buffer: AVAudioPCMBuffer?
        if let b = cache[key] {
            buffer = b
        } else {
            let n = Int(seconds * SongSynth.sampleRate)
            let samples = (0..<n).map { Float(f(Double($0) / SongSynth.sampleRate)) }
            buffer = makeBuffer(samples)
            cache[key] = buffer
        }
        guard let buffer else { return }
        let node = effects[nextEffect]
        nextEffect = (nextEffect + 1) % effects.count
        node.stop()
        node.volume = volume
        node.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
        node.play()
    }

    /// 表目：木の編み棒が当たる「こつ」
    func knit() {
        effect("knit", seconds: 0.06, volume: 0.35) { t in sin(2 * .pi * 1320 * t) * exp(-t * 70) * 0.5 }
    }

    /// 裏目：やわらかい「ぽふ」
    func purl() {
        effect("purl", seconds: 0.12, volume: 0.4) { t in sin(2 * .pi * (420 - 600 * t) * t) * exp(-t * 28) * 0.5 }
    }

    /// 色替え：糸をくぐらせる「しゅっ」
    func swap() {
        var noise = SeededRandom(seed: 5)
        effect("swap", seconds: 0.14, volume: 0.4) { t in noise.uniform(-1, 1) * sin(.pi * t / 0.14) * 0.35 }
    }

    /// 目が飛んだ：引っかかる低い音
    func snag() {
        effect("snag", seconds: 0.3, volume: 0.6) { t in (sin(2 * .pi * 110 * t) + sin(2 * .pi * 117 * t)) * exp(-t * 9) * 0.3 }
    }

    /// 10 目つづいた：鈴
    func chime() {
        effect("chime", seconds: 0.5, volume: 0.5) { t in (sin(2 * .pi * 1568 * t) + 0.5 * sin(2 * .pi * 2349 * t)) * exp(-t * 6) * 0.25 }
    }

    /// 仕上がった：上がる 4 音
    func fanfare() {
        let notes = [523.25, 659.25, 783.99, 1046.5]
        effect("fanfare", seconds: 1.4, volume: 0.8) { t in
            let i = min(3, Int(t / 0.14))
            let local = t - Double(i) * 0.14
            return sin(2 * .pi * notes[i] * t) * exp(-local * (i == 3 ? 2.4 : 8)) * 0.3
        }
    }

    /// ほつれた：下がっていく「しゅるる」
    func unravel() {
        effect("unravel", seconds: 0.9, volume: 0.8) { t in
            let f = 900 * exp(-t * 2.4) + 90
            return sin(2 * .pi * f * t) * (0.6 + 0.4 * sin(2 * .pi * 28 * t)) * (1 - t / 0.9) * 0.3
        }
    }

    /// ボタン
    func tap() {
        effect("tap", seconds: 0.05, volume: 0.3) { t in sin(2 * .pi * 880 * t) * exp(-t * 80) * 0.4 }
    }
}
