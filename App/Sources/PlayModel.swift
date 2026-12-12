import Foundation
import Observation

/// 何を編むか（画面の行き先）
struct PlaySpec: Hashable, Sendable {
    let songID: Int
    let difficulty: Difficulty
    var practice = false
    var isDaily = false
}

/// 1 曲を編む間の状態。判定は音の時計（SongPlayer.time）で行い、画面の描き直しに頼らない
@MainActor
@Observable
final class PlayModel {
    enum Phase: Equatable { case ready, playing, paused, finished }

    let spec: PlaySpec
    let song: Song
    let chart: Chart
    private(set) var session: KnitSession
    private(set) var phase: Phase = .ready
    private(set) var lastEvent: KnitEvent?
    /// 判定のたびに 1 増える（手応えのきっかけ）
    private(set) var feedbackSerial = 0
    private(set) var holeSerial = 0
    private(set) var comboSerial = 0
    private(set) var loading = false
    /// 新しい 1 枚として棚にかかったか
    var savedAsBest = false
    /// 撮影：この時刻で止まった絵
    var frozenTime: Double?
    /// 最後の判定の時刻（曲の秒。ぱっと広がる輪に使う）
    private(set) var lastEventTime = -10.0

    @ObservationIgnored let calm: Bool
    @ObservationIgnored var autoplay = false
    @ObservationIgnored var offset = 0.0
    @ObservationIgnored var onFinish: ((KnitSession) -> Void)?
    @ObservationIgnored private var samples: [Float]?
    @ObservationIgnored private var rng = SeededRandom(seed: 42)
    @ObservationIgnored private let player = SongPlayer.shared

    init(spec: PlaySpec, calm: Bool = false, limitSeconds: Double? = nil) {
        self.spec = spec
        song = Catalog.song(spec.songID)
        chart = song.chart(spec.difficulty, practice: spec.practice, limitSeconds: limitSeconds)
        session = KnitSession(chart: chart, unravels: !spec.practice)
        self.calm = calm
    }

    /// 曲の頭からの秒（調整ずみ）
    var now: Double {
        if let frozenTime { return frozenTime }
        switch phase {
        case .ready: return 0
        case .finished: return max(chart.duration, player.time - offset)
        default: return player.time - offset
        }
    }

    var holesLeft: Int { max(0, session.holeLimit - session.holes) }

    /// 曲の音を先に作っておく（別のスレッド）
    func prepare() async {
        guard !calm, samples == nil else { return }
        loading = true
        let song = self.song
        let chart = self.chart
        samples = await Task.detached(priority: .userInitiated) { SongSynth.render(song: song, chart: chart) }.value
        loading = false
    }

    func start() async {
        guard phase == .ready else { return }
        if calm {
            // UI テスト：止まった絵のまま、決まった弾き手で 1 曲を終える
            var s = session
            s.autoplay(until: chart.duration + 1, rng: &rng)
            session = s
            finish()
            return
        }
        await prepare()
        player.play(samples ?? [])
        phase = .playing
    }

    func pause() {
        guard phase == .playing else { return }
        player.pause()
        var s = session
        _ = s.release(at: now)
        session = s
        phase = .paused
    }

    func resume() {
        guard phase == .paused else { return }
        player.resume()
        phase = .playing
    }

    func restart() {
        player.stop()
        session = KnitSession(chart: chart, unravels: !spec.practice)
        lastEvent = nil
        savedAsBest = false
        phase = .ready
    }

    func leave() {
        player.stop()
    }

    /// 1 こまごと（TimelineView から）
    func tick() {
        guard phase == .playing, frozenTime == nil else { return }
        let t = now
        var s = session
        var events: [KnitEvent] = []
        if autoplay {
            let before = s.judgedCount
            s.autoplay(until: t, rng: &rng, spread: 0.025)
            if s.judgedCount > before, let i = s.results.lastIndex(where: { $0 != nil }), let j = s.results[i] {
                events.append(KnitEvent(index: i, judgment: j, kind: chart.notes[i].kind))
            }
        }
        events += s.tick(at: t)
        if !events.isEmpty || s.pendingPress != session.pendingPress {
            session = s
            handle(events, at: t)
        }
        if session.isFinished { finish() }
    }

    func press() {
        guard phase == .playing else { return }
        var s = session
        s.press(at: now)
        session = s
    }

    func drag(_ distance: Double) {
        guard phase == .playing, session.pendingPress != nil else { return }
        var s = session
        if let e = s.drag(distance: distance) {
            session = s
            handle([e], at: now)
        }
    }

    func release() {
        guard phase == .playing else { return }
        var s = session
        let e = s.release(at: now)
        session = s
        if let e { handle([e], at: now) }
    }

    private func handle(_ events: [KnitEvent], at t: Double) {
        guard let e = events.last else { return }
        lastEvent = e
        lastEventTime = t
        feedbackSerial += 1
        if events.contains(where: { $0.judgment == .hole }) {
            holeSerial += 1
            player.snag()
        } else {
            switch e.kind {
            case .knit: player.knit()
            case .purl: player.purl()
            case .swap: player.swap()
            }
            if session.combo > 0, session.combo % 10 == 0 {
                comboSerial += 1
                player.chime()
            }
        }
        if session.unraveled { finish() }
    }

    private func finish() {
        guard phase != .finished else { return }
        phase = .finished
        if session.unraveled {
            player.stop()
            player.unravel()
        } else {
            player.fanfare()
        }
        onFinish?(session)
    }

    // MARK: 撮影

    /// 撮影：ゆらぐ弾き手で途中まで編み、その時刻で止める
    func freeze(at fraction: Double, sigma: Double = 0.045, seed: UInt64 = 3) {
        let t = chart.duration * fraction
        var r = SeededRandom(seed: seed)
        var s = KnitSession(chart: chart, unravels: !spec.practice)
        s.autoplay(until: t, rng: &r) { max(-0.1, min(0.1, $0.gauss(sigma))) }
        session = s
        if let i = s.results.lastIndex(where: { $0 != nil }), let j = s.results[i] {
            lastEvent = KnitEvent(index: i, judgment: j, kind: chart.notes[i].kind)
            lastEventTime = t - 0.08
            feedbackSerial += 1
        }
        frozenTime = t
        phase = s.isFinished ? .finished : .playing
    }

    /// 撮影：仕上がり・ほつれの場面
    func forceFinish(unravel: Bool, seed: UInt64 = 9) {
        var r = SeededRandom(seed: seed)
        var s = KnitSession(chart: chart, unravels: true)
        if unravel {
            s.autoplay(until: chart.duration + 1, rng: &r) { $0.gauss(0.075) }
        } else {
            s.autoplay(until: chart.duration + 1, rng: &r) { max(-0.1, min(0.1, $0.gauss(0.03))) }
        }
        session = s
        frozenTime = chart.duration
        phase = .finished
    }
}
