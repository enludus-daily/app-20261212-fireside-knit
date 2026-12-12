import Foundation
import SwiftUI

/// 1 曲（自作の合成音）と、その曲で編む模様
struct Song: Identifiable, Sendable, Hashable {
    let id: Int
    let ja: String
    let en: String
    let bpm: Double
    /// 主音（MIDI の番号）
    let root: Int
    let minor: Bool
    /// 12 目 × 10 段（上の段から。# は差し色、p は裏目）
    let motif: [String]

    /// 編む順の目（模様から作る。何度も使うので 1 度だけ作る）
    var stitches: [Stitch] { Catalog.stitches[id - 1] }

    /// 11 曲目からは Pro
    var isPro: Bool { id > Catalog.freeCount }

    func title(_ locale: Locale) -> String {
        locale.language.languageCode?.identifier == "ja" ? ja : en
    }

    func chart(_ difficulty: Difficulty, practice: Bool = false, limitSeconds: Double? = nil) -> Chart {
        Chart(motif: motif, difficulty: difficulty, bpm: practice ? (bpm * 0.75).rounded() : bpm, limitSeconds: limitSeconds)
    }

    static func == (a: Song, b: Song) -> Bool { a.id == b.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

/// 毛糸の色（地の色・差し色）
enum YarnPalette: Int, Codable, CaseIterable, Identifiable, Sendable {
    case berry, pine, oat, navy, mustard, plum, rose, charcoal

    var id: Int { rawValue }
    var isPro: Bool { rawValue >= 3 }

    var main: Color {
        switch self {
        case .berry: Color(hex: 0xB8322A)
        case .pine: Color(hex: 0x2F6142)
        case .oat: Color(hex: 0xEADBC0)
        case .navy: Color(hex: 0x24365E)
        case .mustard: Color(hex: 0xC99A2E)
        case .plum: Color(hex: 0x6A2C4E)
        case .rose: Color(hex: 0xD88B8B)
        case .charcoal: Color(hex: 0x3B3A3C)
        }
    }

    var contrast: Color {
        switch self {
        case .berry, .pine, .navy, .charcoal: Color(hex: 0xF4E7D0)
        case .oat: Color(hex: 0xB8322A)
        case .mustard: Color(hex: 0x4A2C1A)
        case .plum: Color(hex: 0xE9C46A)
        case .rose: Color(hex: 0xFFF6EC)
        }
    }

    var nameKey: LocalizedStringKey {
        switch self {
        case .berry: "木いちご × 生成り"
        case .pine: "もみの葉 × 生成り"
        case .oat: "オートミール × 赤"
        case .navy: "夜の紺 × 雪"
        case .mustard: "からし × こげ茶"
        case .plum: "すもも × 金"
        case .rose: "ばら × ミルク"
        case .charcoal: "炭 × 生成り"
        }
    }
}

enum Catalog {
    static let freeCount = 10

    /// 曲ごとの目（起動時に 1 度だけ作る）
    static let stitches: [[Stitch]] = songs.map { Chart.stitches(motif: $0.motif) }

    static func song(_ id: Int) -> Song { songs.first { $0.id == id } ?? songs[0] }

    /// 2026-01-01 からの日数（端末の暦）
    static func dayNumber(for date: Date, calendar: Calendar = .current) -> Int {
        let start = calendar.date(from: DateComponents(year: 2026, month: 1, day: 1)) ?? Date(timeIntervalSince1970: 0)
        return calendar.dateComponents([.day], from: calendar.startOfDay(for: start), to: calendar.startOfDay(for: date)).day ?? 0
    }

    /// 今夜の一曲（日付で決まる。全員同じ。Pro の曲も無料で編める）
    static func dailySong(day: Int) -> Song {
        var rng = SeededRandom(seed: UInt64(bitPattern: Int64(day)) &* 2_654_435_761)
        return songs[rng.int(songs.count)]
    }
}

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: alpha)
    }
}
