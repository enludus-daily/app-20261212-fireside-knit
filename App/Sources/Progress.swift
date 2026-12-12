import Foundation

/// 仕上がった 1 枚（冬服の棚に並ぶ）
struct Sweater: Codable, Equatable, Sendable, Identifiable {
    var songID: Int
    var difficulty: Difficulty
    var stars: Int
    var holes: Int
    /// 目ごとの判定（P・G・H、. はまだ）
    var pattern: String
    var palette: YarnPalette
    var day: Int

    var id: String { Progress.key(songID, difficulty) }
}

/// 端末の中だけに保存する記録（1 曲ごとに保存。毎秒は保存しない）
struct Progress: Codable, Equatable, Sendable {
    var onboarded = false
    /// 曲 × 難しさごとの、いちばん良い 1 枚
    var best: [String: Sweater] = [:]
    /// 編んだ日（今夜の一曲に限らず、1 曲仕上げた日）
    var knitDays: Set<Int> = []
    /// 今夜の一曲を仕上げた日
    var dailyDone: Set<Int> = []
    var totalStitches = 0
    var unravelCount = 0
    var paywallShownDay: Int?

    static func key(_ songID: Int, _ difficulty: Difficulty) -> String { "\(songID)-\(difficulty.rawValue)" }

    func sweater(_ songID: Int, _ difficulty: Difficulty) -> Sweater? { best[Self.key(songID, difficulty)] }

    /// その曲のいちばん多い星（難しさを問わない）
    func stars(for songID: Int) -> Int {
        Difficulty.allCases.compactMap { sweater(songID, $0)?.stars }.max() ?? 0
    }

    /// 1 曲を終えた。良い 1 枚なら置き換える。置き換えたら true
    @discardableResult
    mutating func record(_ session: KnitSession, songID: Int, difficulty: Difficulty, palette: YarnPalette, day: Int, isDaily: Bool) -> Bool {
        totalStitches += session.perfects + session.goods
        guard session.isCleared else {
            if session.unraveled { unravelCount += 1 }
            return false
        }
        knitDays.insert(day)
        if isDaily { dailyDone.insert(day) }
        let new = Sweater(songID: songID, difficulty: difficulty, stars: session.stars, holes: session.holes,
                          pattern: session.pattern, palette: palette, day: day)
        let key = Self.key(songID, difficulty)
        if let old = best[key], (old.stars, -old.holes) >= (new.stars, -new.holes) { return false }
        best[key] = new
        return true
    }

    /// 続けて編んだ日数（今日か昨日まで続いていれば数える）
    func streak(today: Int) -> Int {
        var day = knitDays.contains(today) ? today : today - 1
        var n = 0
        while knitDays.contains(day) {
            n += 1
            day -= 1
        }
        return n
    }

    /// 棚に並べる順（新しい日から）
    var wardrobe: [Sweater] {
        best.values.sorted { ($0.day, $0.songID, $0.difficulty.rawValue) > ($1.day, $1.songID, $1.difficulty.rawValue) }
    }
}
