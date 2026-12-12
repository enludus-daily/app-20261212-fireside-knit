import Foundation

// 遊びの決まり（画面から切り離してテストする）。数字は scripts/sim/knit.py の写しと同じ。
// 1 目 = 1 つの印。拍に合わせて叩くと 1 目編め、ずれると目が飛んで穴になる。穴が 1 割を超えるとほつれて最初から。

/// 編み方（＝印の種類と、指の動き）
enum StitchKind: String, Codable, Sendable, CaseIterable {
    /// 表目：タップ
    case knit
    /// 裏目：長押し
    case purl
    /// 色替え：スワイプ
    case swap
}

/// 1 目の判定
enum Judgment: String, Codable, Sendable {
    case perfect, good, hole

    var code: Character {
        switch self {
        case .perfect: "P"
        case .good: "G"
        case .hole: "H"
        }
    }

    init?(code: Character) {
        switch code {
        case "P": self = .perfect
        case "G": self = .good
        case "H": self = .hole
        default: return nil
        }
    }
}

enum Rules {
    /// ぴったり（±40ms）
    static let perfect = 0.040
    /// よし（±90ms）。それより外は目が飛ぶ
    static let good = 0.090
    /// 叩いた時刻から、この幅の中のいちばん早い目を判定する（外は空振りとして数えない）
    static let catchWindow = 0.150
    /// これ以上押し続けると長押し（裏目）
    static let hold = 0.18
    /// これ以上指が動くとスワイプ（色替え）
    static let swipeDistance = 28.0
    /// 穴がこの割合を超えるとほつれる
    static let unravelFraction = 0.10
    /// 身ごろの幅（目）
    static let width = 12
    /// ゴム編みの段
    static let ribRows = 2
    /// 曲の頭の、数える拍
    static let countInBeats = 4.0
}

/// 難しさの段。印の密度は 1.0 / 1.5 / 2.2 個 / 拍
enum Difficulty: Int, Codable, Sendable, CaseIterable, Identifiable {
    case easy, normal, hard

    var id: Int { rawValue }

    /// 印から次の印までの拍（くり返し）
    var steps: [Double] {
        switch self {
        case .easy: [1.0]
        case .normal: [0.5, 0.5, 1.0]
        case .hard: [0.5, 0.5, 0.25, 0.5, 0.5]
        }
    }

    var density: Double { Double(steps.count) / steps.reduce(0, +) }
}

/// 1 目（身ごろのどこに、何色で、どう編むか）
struct Stitch: Sendable, Equatable {
    let kind: StitchKind
    /// 差し色か
    let contrast: Bool
    /// 下から数えた段
    let row: Int
    let column: Int
}

/// 流れてくる印
struct Note: Sendable, Equatable {
    let index: Int
    /// 曲の頭からの秒
    let time: Double
    let beat: Double
    let kind: StitchKind
}

/// 曲 × 難しさ × 模様から作る譜面
struct Chart: Sendable {
    let stitches: [Stitch]
    let notes: [Note]
    let bpm: Double
    /// 最後の印のあと 2 拍まで（秒）
    let duration: Double
    let rows: Int
    /// 編む拍の長さ（数える拍を除く。最後の印のあとの 1 歩を含む）
    let playedBeats: Double

    var secondsPerBeat: Double { 60 / bpm }

    /// 模様の行（上から、# は差し色、p は裏目）から、編む順の目を作る。下の 2 段はゴム編み（表・裏の交互）
    static func stitches(motif: [String]) -> [Stitch] {
        var out: [Stitch] = []
        var row = 0
        for _ in 0..<Rules.ribRows {
            for c in 0..<Rules.width {
                out.append(Stitch(kind: c % 2 == 0 ? .knit : .purl, contrast: false, row: row, column: c))
            }
            row += 1
        }
        var previousContrast = false
        for line in motif.reversed() {
            let chars = Array(line)
            for c in 0..<Rules.width {
                let ch = c < chars.count ? chars[c] : "."
                let contrast = ch == "#"
                let kind: StitchKind = contrast != previousContrast ? .swap : (ch == "p" ? .purl : .knit)
                out.append(Stitch(kind: kind, contrast: contrast, row: row, column: c))
                previousContrast = contrast
            }
            row += 1
        }
        return out
    }

    /// 拍から印の時刻を決める。裏目と色替えのあとは 0.5 拍以上あけ、足りない分はあとの表目で詰める
    init(motif: [String], difficulty: Difficulty, bpm: Double, limitSeconds: Double? = nil) {
        let all = Chart.stitches(motif: motif)
        let pattern = difficulty.steps
        var beat = Rules.countInBeats
        var debt = 0.0
        var notes: [Note] = []
        let spb = 60 / bpm
        for (i, stitch) in all.enumerated() {
            let time = beat * spb
            if let limitSeconds, time > limitSeconds { break }
            notes.append(Note(index: i, time: time, beat: beat, kind: stitch.kind))
            var step = pattern[i % pattern.count]
            if stitch.kind != .knit && step < 0.5 {
                debt += 0.5 - step
                step = 0.5
            } else if stitch.kind == .knit, debt > 0, step >= 0.5, i + 1 < all.count, all[i + 1].kind == .knit {
                debt -= 0.25
                step -= 0.25
            }
            beat += step
        }
        stitches = all
        self.notes = notes
        self.bpm = bpm
        rows = all.count / Rules.width
        playedBeats = beat - Rules.countInBeats
        duration = (notes.last?.time ?? 0) + 2 * spb
    }

}

/// 判定のできごと（手応え・音・振動のきっかけ）
struct KnitEvent: Sendable, Equatable {
    let index: Int
    let judgment: Judgment
    let kind: StitchKind
}

/// 1 曲ぶんの編み。画面はこれの状態だけを見る
struct KnitSession: Sendable {
    let chart: Chart
    /// false なら穴があってもほつれない（練習）
    let unravels: Bool
    private(set) var results: [Judgment?]
    private(set) var holes = 0
    private(set) var perfects = 0
    private(set) var goods = 0
    private(set) var combo = 0
    private(set) var bestCombo = 0
    private(set) var pendingPress: Double?
    private(set) var unraveled = false
    private(set) var judgedCount = 0
    /// まだ判定していない最初の目（探す所を狭める）
    private var cursor = 0

    init(chart: Chart, unravels: Bool = true) {
        self.chart = chart
        self.unravels = unravels
        results = Array(repeating: nil, count: chart.notes.count)
    }

    /// これを超えるとほつれる
    var holeLimit: Int { Int(Double(chart.notes.count) * Rules.unravelFraction) }
    var isFinished: Bool { unraveled || judgedCount == chart.notes.count }
    var isCleared: Bool { isFinished && !unraveled }
    var progress: Double { chart.notes.isEmpty ? 0 : Double(judgedCount) / Double(chart.notes.count) }

    /// 星：穴なし 3、穴 5 まで 2、ほかは 1。ほつれたら 0
    var stars: Int {
        guard isCleared else { return 0 }
        if holes == 0 { return 3 }
        return holes <= 5 ? 2 : 1
    }

    /// 保存用の模様（P・G・H、まだの目は .）
    var pattern: String { String(results.map { $0?.code ?? "." }) }

    mutating func press(at time: Double) {
        guard !isFinished else { return }
        pendingPress = time
    }

    /// 指が動いた。一定より動いたら色替え
    mutating func drag(distance: Double) -> KnitEvent? {
        guard pendingPress != nil, distance >= Rules.swipeDistance else { return nil }
        return resolve(.swap)
    }

    /// 指を離した。短ければ表目、長ければ裏目
    mutating func release(at time: Double) -> KnitEvent? {
        guard let start = pendingPress else { return nil }
        return resolve(time - start >= Rules.hold - 1e-9 ? .purl : .knit)
    }

    /// 時間を進める：長押しを裏目として決め、過ぎた目を穴にする
    mutating func tick(at now: Double) -> [KnitEvent] {
        var events: [KnitEvent] = []
        if let start = pendingPress, now - start >= Rules.hold - 1e-9, let e = resolve(.purl) {
            events.append(e)
        }
        guard !isFinished else { return events }
        let horizon = pendingPress.map { min(now, $0) } ?? now
        var i = cursor
        while i < chart.notes.count {
            let note = chart.notes[i]
            if note.time + Rules.good >= horizon { break }
            if results[i] == nil {
                if let p = pendingPress, note.time + Rules.catchWindow >= p { i += 1; continue }
                events.append(judge(i, .hole))
                if isFinished { break }
            }
            i += 1
        }
        advanceCursor()
        return events
    }

    /// いちばん早い、まだ編んでいない目（受け付けの幅の中）を判定する
    private mutating func resolve(_ kind: StitchKind) -> KnitEvent? {
        guard let t = pendingPress else { return nil }
        pendingPress = nil
        guard !isFinished else { return nil }
        var i = cursor
        while i < chart.notes.count {
            let note = chart.notes[i]
            if note.time - t > Rules.catchWindow { return nil }
            if results[i] == nil {
                let d = abs(note.time - t)
                if d <= Rules.catchWindow {
                    let j: Judgment = (note.kind != kind || d > Rules.good) ? .hole : (d <= Rules.perfect ? .perfect : .good)
                    let e = judge(i, j)
                    advanceCursor()
                    return e
                }
            }
            i += 1
        }
        return nil
    }

    private mutating func judge(_ i: Int, _ j: Judgment) -> KnitEvent {
        results[i] = j
        judgedCount += 1
        switch j {
        case .perfect:
            perfects += 1
            combo += 1
        case .good:
            goods += 1
            combo += 1
        case .hole:
            holes += 1
            combo = 0
            if unravels && holes > holeLimit { unraveled = true }
        }
        bestCombo = max(bestCombo, combo)
        return KnitEvent(index: i, judgment: j, kind: chart.notes[i].kind)
    }

    private mutating func advanceCursor() {
        while cursor < results.count, results[cursor] != nil { cursor += 1 }
    }

    /// 自動の弾き手（デモ・撮影・UI テスト・テスト）：決まった乱数で、ずれ error 秒で正しい編み方を叩く
    mutating func autoplay(until time: Double, rng: inout SeededRandom, error: (inout SeededRandom) -> Double) {
        while cursor < chart.notes.count, !isFinished {
            let note = chart.notes[cursor]
            guard note.time <= time else { break }
            let t = note.time + error(&rng)
            _ = tick(at: t)
            guard cursor < chart.notes.count, chart.notes[cursor].index == note.index else { continue }
            press(at: t)
            switch note.kind {
            case .knit: _ = release(at: t + 0.05)
            case .swap: _ = drag(distance: Rules.swipeDistance + 4)
            case .purl: _ = tick(at: t + Rules.hold)
            }
            if pendingPress != nil { pendingPress = nil }
        }
        if time >= chart.duration { _ = tick(at: time) }
    }

    /// ±spread 秒の中で正しく叩く
    mutating func autoplay(until time: Double, rng: inout SeededRandom, spread: Double = 0.03) {
        autoplay(until: time, rng: &rng) { $0.uniform(-spread, spread) }
    }
}

/// 決まった乱数（テスト・撮影・デモで毎回同じ）。SplitMix64
struct SeededRandom: Sendable {
    private var state: UInt64

    init(seed: UInt64) { state = seed &+ 0x9E37_79B9_7F4A_7C15 }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// 0..<1
    mutating func unit() -> Double { Double(next() >> 11) / Double(1 << 53) }

    mutating func uniform(_ a: Double, _ b: Double) -> Double { a + (b - a) * unit() }

    mutating func int(_ n: Int) -> Int { Int(next() % UInt64(max(n, 1))) }

    /// 正規分布（Box-Muller）
    mutating func gauss(_ sigma: Double) -> Double {
        let u1 = max(unit(), 1e-12)
        let u2 = unit()
        return sqrt(-2 * log(u1)) * cos(2 * .pi * u2) * sigma
    }
}
