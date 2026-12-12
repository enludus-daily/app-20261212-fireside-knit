import Foundation
import Testing
@testable import FiresideKnit

// 決まりのテスト。数字は scripts/sim/knit.py の写しで決めた（監督の指示 #95 の「うれしい・惜しい・怖い」）

/// テスト用の弾き手：ずれ error 秒、wrong の割合で違う編み方を叩く
func play(_ chart: Chart, unravels: Bool = true, seed: UInt64, wrong: Double = 0, error: (inout SeededRandom) -> Double) -> KnitSession {
    var s = KnitSession(chart: chart, unravels: unravels)
    var rng = SeededRandom(seed: seed)
    for note in chart.notes {
        if s.isFinished { break }
        let t = note.time + error(&rng)
        _ = s.tick(at: t)
        var kind = note.kind
        if rng.unit() < wrong {
            let others = StitchKind.allCases.filter { $0 != note.kind }
            kind = others[rng.int(others.count)]
        }
        s.press(at: t)
        switch kind {
        case .knit: _ = s.release(at: t + 0.05)
        case .swap: _ = s.drag(distance: Rules.swipeDistance + 4)
        case .purl: _ = s.tick(at: t + Rules.hold)
        }
    }
    _ = s.tick(at: chart.duration + 1)
    return s
}

/// でたらめに叩く：0.15〜0.6 秒おきに、でたらめな編み方
func randomPlay(_ chart: Chart, seed: UInt64) -> KnitSession {
    var s = KnitSession(chart: chart)
    var rng = SeededRandom(seed: seed)
    var t = (chart.notes.first?.time ?? 0) - 1
    let end = chart.duration + 1
    while t < end, !s.isFinished {
        t += rng.uniform(0.15, 0.6)
        _ = s.tick(at: t)
        s.press(at: t)
        switch StitchKind.allCases[rng.int(3)] {
        case .knit: _ = s.release(at: t + 0.05)
        case .swap: _ = s.drag(distance: 40)
        case .purl: _ = s.tick(at: t + Rules.hold)
        }
    }
    _ = s.tick(at: end + 1)
    return s
}

struct CatalogTests {
    @Test func thirtySongsAndTenAreFree() {
        #expect(Catalog.songs.count == 30)
        #expect(Catalog.songs.filter { !$0.isPro }.count == 10)
        #expect(Set(Catalog.songs.map(\.id)).count == 30)
    }

    @Test func everyMotifIsTwelveStitchesByTenRows() {
        for song in Catalog.songs {
            #expect(song.motif.count == 10, "\(song.en)")
            for row in song.motif { #expect(row.count == Rules.width, "\(song.en): \(row)") }
        }
    }

    @Test func everySongFitsInThreeMinutes() {
        for song in Catalog.songs {
            #expect(song.chart(.easy).duration < 180, "\(song.en)")
            #expect(song.bpm <= 116, "\(song.en)")
        }
    }

    @Test func dailySongIsTheSameForEveryoneThatDay() {
        #expect(Catalog.dailySong(day: 345).id == Catalog.dailySong(day: 345).id)
        let picks = Set((0..<60).map { Catalog.dailySong(day: $0).id })
        #expect(picks.count >= 15)
    }
}

struct ChartTests {
    @Test(arguments: Difficulty.allCases)
    func densityIsOneOneAndHalfTwoPointTwo(_ difficulty: Difficulty) {
        let expected: Double = [1.0, 1.5, 2.2][difficulty.rawValue]
        for song in Catalog.songs {
            let chart = song.chart(difficulty)
            let density = Double(chart.notes.count) / chart.playedBeats
            #expect(abs(density - expected) < 0.1, "\(song.en): \(density)")
        }
    }

    @Test func ribRowsAlternateKnitAndPurl() {
        let stitches = Chart.stitches(motif: Catalog.songs[0].motif)
        #expect(stitches.count == Rules.width * 12)
        #expect(stitches.prefix(24).map(\.kind) == Array(repeating: [StitchKind.knit, .purl], count: 12).flatMap { $0 })
    }

    @Test func colorChangesBecomeSwaps() {
        let stitches = Chart.stitches(motif: Catalog.songs[0].motif)
        var previous = false
        for st in stitches.dropFirst(24) {
            #expect((st.kind == .swap) == (st.contrast != previous))
            previous = st.contrast
        }
    }

    @Test func purlAndSwapHaveHalfABeatAfterThem() {
        for song in Catalog.songs {
            let notes = song.chart(.hard).notes
            for (a, b) in zip(notes, notes.dropFirst()) where a.kind != .knit {
                #expect(b.beat - a.beat >= 0.5 - 1e-9, "\(song.en) #\(a.index)")
            }
        }
    }

    @Test func notesStartAfterTheCountIn() {
        let chart = Catalog.songs[0].chart(.normal)
        #expect(abs(chart.notes[0].beat - Rules.countInBeats) < 1e-9)
        #expect(zip(chart.notes, chart.notes.dropFirst()).allSatisfy { $0.time < $1.time })
    }
}

struct JudgingTests {
    let chart = Catalog.songs[0].chart(.easy)

    private func first(_ kind: StitchKind) -> Note { chart.notes.first { $0.kind == kind }! }

    @Test func onTheBeatIsPerfect() {
        var s = KnitSession(chart: chart)
        let n = first(.knit)
        _ = s.tick(at: n.time - 0.01)
        s.press(at: n.time + 0.03)
        let r1 = s.release(at: n.time + 0.08)

        #expect(r1?.judgment == .perfect)
    }

    @Test func slightlyLateIsGood() {
        var s = KnitSession(chart: chart)
        let n = first(.knit)
        s.press(at: n.time + 0.07)
        let r2 = s.release(at: n.time + 0.1)

        #expect(r2?.judgment == .good)
    }

    @Test func tooLateIsAHole() {
        var s = KnitSession(chart: chart)
        let n = first(.knit)
        s.press(at: n.time + 0.12)
        let r3 = s.release(at: n.time + 0.15)

        #expect(r3?.judgment == .hole)
    }

    @Test func wrongStitchIsAHole() {
        var s = KnitSession(chart: chart)
        let n = first(.purl)
        _ = s.tick(at: n.time - 0.3)
        s.press(at: n.time)
        let r4 = s.release(at: n.time + 0.05)

        #expect(r4?.judgment == .hole)
    }

    @Test func holdingBecomesPurl() {
        var s = KnitSession(chart: chart)
        let n = first(.purl)
        _ = s.tick(at: n.time - 0.3)
        s.press(at: n.time - 0.01)
        let events = s.tick(at: n.time - 0.01 + Rules.hold)
        #expect(events.first?.judgment == .perfect)
        #expect(events.first?.kind == .purl)
    }

    @Test func swipeBecomesSwap() {
        let n = chart.notes.first { $0.kind == .swap }!
        // 前の目を飛ばすとほつれるので、ほつれない練習で確かめる
        var s = KnitSession(chart: chart, unravels: false)
        _ = s.tick(at: n.time - 0.3)
        s.press(at: n.time + 0.02)
        let r5 = s.drag(distance: 10)

        #expect(r5 == nil)
        let r6 = s.drag(distance: 30)

        #expect(r6?.judgment == .perfect)
    }

    @Test func strayTapFarFromAnyStitchIsIgnored() {
        var s = KnitSession(chart: chart)
        s.press(at: 0.3)
        let r7 = s.release(at: 0.35)

        #expect(r7 == nil)
        #expect(s.judgedCount == 0)
    }

    @Test func missedStitchesBecomeHolesAndUnravel() {
        var s = KnitSession(chart: chart)
        let limit = s.holeLimit
        #expect(limit == 14)
        _ = s.tick(at: chart.notes[limit - 1].time + 0.2)
        #expect(s.holes == limit)
        #expect(!s.unraveled)
        _ = s.tick(at: chart.notes[limit].time + 0.2)
        #expect(s.unraveled)
        #expect(s.stars == 0)
    }

    @Test func practiceNeverUnravels() {
        var s = KnitSession(chart: chart, unravels: false)
        _ = s.tick(at: chart.duration + 1)
        #expect(s.holes == chart.notes.count)
        #expect(!s.unraveled)
        #expect(s.isFinished)
    }
}

/// うれしい・惜しい・怖い（監督の指示 #95 の表）
struct TensionTests {
    /// うれしい：±40ms 以内で叩けば、どの曲・どの難しさでも穴 0
    @Test(arguments: Difficulty.allCases)
    func onTheBeatLeavesNoHoles(_ difficulty: Difficulty) {
        for song in Catalog.songs {
            let s = play(song.chart(difficulty), seed: UInt64(song.id)) { $0.uniform(-0.035, 0.035) }
            #expect(s.holes == 0, "\(song.en)")
            #expect(s.stars == 3)
            #expect(s.pattern.allSatisfy { $0 != "." && $0 != "H" })
        }
    }

    /// ±100ms でゆらぐ弾き手は、1 曲に穴 5〜15（平均）
    @Test(arguments: [2, 9, 15, 28])
    func wobblyPlayerLeavesFiveToFifteenHoles(_ id: Int) {
        let chart = Catalog.song(id).chart(.normal)
        let holes = (0..<100).map { i in
            play(chart, unravels: false, seed: UInt64(i) &+ 1000) { max(-0.1, min(0.1, $0.gauss(0.045))) }.holes
        }
        let mean = Double(holes.reduce(0, +)) / Double(holes.count)
        #expect(mean >= 5 && mean <= 15, "mean \(mean)")
    }

    /// 怖い：でたらめに叩くと、必ずほつれる
    @Test(arguments: Difficulty.allCases)
    func randomTappingAlwaysUnravels(_ difficulty: Difficulty) {
        let chart = Catalog.song(4).chart(difficulty)
        for i in 0..<100 {
            #expect(randomPlay(chart, seed: UInt64(i)).unraveled)
        }
    }

    /// 惜しい：少し雑な弾き手（ずれ 50ms・2% 違う編み方）は、ほつれる夜が 15〜65%
    @Test(arguments: [1, 6, 13, 21])
    func sloppyPlayerSometimesUnravels(_ id: Int) {
        let chart = Catalog.song(id).chart(.normal)
        let runs = 200
        let unraveled = (0..<runs).filter { i in
            play(chart, seed: UInt64(i) &+ 77, wrong: 0.02) { $0.gauss(0.05) }.unraveled
        }.count
        let rate = Double(unraveled) / Double(runs)
        #expect(rate >= 0.15 && rate <= 0.65, "rate \(rate)")
    }

    @Test func starsFollowHoles() {
        let chart = Catalog.songs[0].chart(.easy)
        let clean = play(chart, seed: 1) { _ in 0 }
        #expect(clean.stars == 3)
        let wobbly = play(chart, unravels: false, seed: 2) { max(-0.1, min(0.1, $0.gauss(0.06))) }
        #expect(wobbly.holes > 0)
        #expect(wobbly.stars == (wobbly.holes <= 5 ? 2 : 1))
    }

    @Test func autoplayKnitsEverything() {
        let chart = Catalog.song(12).chart(.hard)
        var s = KnitSession(chart: chart)
        var rng = SeededRandom(seed: 5)
        s.autoplay(until: chart.duration + 1, rng: &rng)
        #expect(s.isCleared)
        #expect(s.holes == 0)
    }
}

struct ProgressTests {
    private func session(_ id: Int, sigma: Double, seed: UInt64) -> KnitSession {
        play(Catalog.song(id).chart(.normal), unravels: false, seed: seed) { max(-0.1, min(0.1, $0.gauss(sigma))) }
    }

    @Test func keepsOnlyTheBetterSweater() {
        var p = Progress()
        let rough = session(1, sigma: 0.06, seed: 3)
        let clean = session(1, sigma: 0.0, seed: 3)
        let first = p.record(rough, songID: 1, difficulty: .normal, palette: .berry, day: 10, isDaily: false)
        let better = p.record(clean, songID: 1, difficulty: .normal, palette: .pine, day: 11, isDaily: true)
        let worse = p.record(rough, songID: 1, difficulty: .normal, palette: .berry, day: 12, isDaily: false)
        #expect(first)
        #expect(better)
        #expect(!worse)
        #expect(p.sweater(1, .normal)?.holes == 0)
        #expect(p.sweater(1, .normal)?.palette == .pine)
        #expect(p.dailyDone == [11])
        #expect(p.knitDays == [10, 11, 12])
    }

    @Test func unraveledSweaterIsNotHung() {
        var p = Progress()
        let chart = Catalog.song(1).chart(.normal)
        var s = KnitSession(chart: chart)
        _ = s.tick(at: chart.duration)
        let hung = p.record(s, songID: 1, difficulty: .normal, palette: .berry, day: 3, isDaily: true)
        #expect(!hung)
        #expect(p.best.isEmpty)
        #expect(p.unravelCount == 1)
        #expect(p.knitDays.isEmpty)
    }

    @Test func streakCountsBackFromTodayOrYesterday() {
        var p = Progress()
        p.knitDays = [5, 6, 7, 9]
        #expect(p.streak(today: 9) == 1)
        #expect(p.streak(today: 8) == 3)
        #expect(p.streak(today: 10) == 1)
        #expect(p.streak(today: 11) == 0)
    }

    @Test func patternRoundTrips() {
        let s = session(3, sigma: 0.06, seed: 8)
        var p = Progress()
        p.record(s, songID: 3, difficulty: .normal, palette: .oat, day: 1, isDaily: false)
        let saved = p.sweater(3, .normal)!
        #expect(saved.results == s.results)
        let data = try! JSONEncoder().encode(p)
        #expect(try! JSONDecoder().decode(Progress.self, from: data) == p)
    }
}
