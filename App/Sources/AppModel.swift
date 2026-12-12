import Foundation
import Observation
import SwiftUI

/// 起動引数（UI テスト・撮影・デモ）
struct LaunchOptions: Sendable {
    let uiTestFresh: Bool
    let screenshotScene: String?
    let demo: Bool

    static var current: LaunchOptions {
        let args = ProcessInfo.processInfo.arguments
        let scene = UserDefaults.standard.string(forKey: "screenshotScene")
        return LaunchOptions(uiTestFresh: args.contains("-uiTestFresh"),
                             screenshotScene: (scene?.isEmpty ?? true) ? nil : scene,
                             demo: args.contains("-demo"))
    }

    /// 保存されたデータを読まず・書かない
    var isEphemeral: Bool { uiTestFresh || screenshotScene != nil || demo }
    /// 動きと音を止める（止まった絵）
    var calm: Bool { uiTestFresh || screenshotScene != nil }
    /// 撮影の名前の _ja：日本語で開く（印の無い名前はシミュレータの言語＝英語で撮られる）
    var japaneseScene: Bool { screenshotScene?.hasSuffix("_ja") ?? false }
    var sceneName: String? {
        guard let s = screenshotScene else { return nil }
        return s.hasSuffix("_ja") ? String(s.dropLast(3)) : s
    }
}

enum Route: Hashable {
    case play(PlaySpec)
    case wardrobe
}

@MainActor
@Observable
final class AppModel {
    static let progressKey = "firesideknit.progress.v1"
    static let settingsKey = "firesideknit.settings.v1"

    struct Settings: Codable, Equatable {
        var music = true
        var effects = true
        var haptics = true
        /// 叩く時刻の調整（ミリ秒。+ は「遅れて聞こえる」）
        var offsetMS = 0
        var palette: YarnPalette = .berry
        var difficulty: Difficulty = .normal
    }

    let options: LaunchOptions
    var progress: Progress
    var settings: Settings { didSet { applySettings(); saveSettings() } }
    var path: [Route] = []
    var showOnboarding: Bool
    var showPaywall = false
    var showSettings = false
    let store: PurchaseStore
    /// 撮影で Pro の見た目を見せるときだけ true
    var previewPro = false

    var isPro: Bool { previewPro || store.entitlements.isPro }
    var palette: YarnPalette { (settings.palette.isPro && !isPro) ? .berry : settings.palette }

    static var bundleID: String { Bundle.main.bundleIdentifier ?? "com.enludus.daily.034" }
    static var proID: String { ProductID.pro(bundleID: bundleID) }

    init(options: LaunchOptions = .current) {
        self.options = options
        var loaded = Progress()
        var loadedSettings = Settings()
        if !options.isEphemeral {
            let defaults = UserDefaults.standard
            if let data = defaults.data(forKey: Self.progressKey), let p = try? JSONDecoder().decode(Progress.self, from: data) {
                loaded = p
            }
            if let data = defaults.data(forKey: Self.settingsKey), let s = try? JSONDecoder().decode(Settings.self, from: data) {
                loadedSettings = s
            }
        }
        progress = loaded
        settings = loadedSettings
        showOnboarding = !loaded.onboarded && !options.isEphemeral
        store = PurchaseStore(productIDs: [Self.proID], proProductIDs: [Self.proID])
        applySettings()
    }

    var today: Int { Catalog.dayNumber(for: Date()) }
    var dailySong: Song { Catalog.dailySong(day: today) }

    /// 編めるか（Pro の曲も、今夜の一曲なら編める）
    func canPlay(_ song: Song) -> Bool { !song.isPro || isPro || song.id == dailySong.id }

    func open(_ song: Song, difficulty: Difficulty? = nil, practice: Bool = false) {
        guard canPlay(song) else {
            showPaywall = true
            return
        }
        if practice && !isPro {
            showPaywall = true
            return
        }
        path.append(.play(PlaySpec(songID: song.id, difficulty: difficulty ?? settings.difficulty,
                                   practice: practice, isDaily: song.id == dailySong.id)))
    }

    func finishOnboarding() {
        progress.onboarded = true
        showOnboarding = false
        save()
    }

    /// 1 曲を終えた（1 曲ごとに保存）。新しい 1 枚なら true
    @discardableResult
    func finish(_ spec: PlaySpec, session: KnitSession) -> Bool {
        guard !spec.practice else { return false }
        let best = progress.record(session, songID: spec.songID, difficulty: spec.difficulty, palette: palette,
                                   day: today, isDaily: spec.isDaily)
        save()
        return best
    }

    /// 初めて仕上げた・星 3 のあとに、同じ日に 1 度だけ Pro を見せる
    func offerProAfterClear() {
        guard !isPro, progress.paywallShownDay != today, !options.isEphemeral else { return }
        progress.paywallShownDay = today
        save()
        showPaywall = true
    }

    func save() {
        guard !options.isEphemeral, let data = try? JSONEncoder().encode(progress) else { return }
        UserDefaults.standard.set(data, forKey: Self.progressKey)
    }

    private func saveSettings() {
        guard !options.isEphemeral, let data = try? JSONEncoder().encode(settings) else { return }
        UserDefaults.standard.set(data, forKey: Self.settingsKey)
    }

    private func applySettings() {
        let player = SongPlayer.shared
        player.allowed = !options.calm
        player.musicOn = settings.music
        player.effectsOn = settings.effects
    }
}
