import SwiftUI

@main
struct FiresideKnitApp: App {
    @State private var app = AppModel()

    init() {
        // UI テスト（-uiTestFresh）では画面の切り替えの動きを止める（遅いシミュレータで「押せない」と誤って落ちないように）
        if ProcessInfo.processInfo.arguments.contains("-uiTestFresh") {
            UIView.setAnimationsEnabled(false)
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(app)
                .environment(\.locale, app.options.japaneseScene ? Locale(identifier: "ja_JP") : Locale.current)
                .preferredColorScheme(.dark)
        }
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        @Bindable var app = app
        Group {
            if let scene = app.options.sceneName {
                ScreenshotScene(name: scene)
            } else {
                NavigationStack(path: $app.path) {
                    HomeView()
                        .toolbar(.hidden, for: .navigationBar)
                        .navigationDestination(for: Route.self) { route in
                            switch route {
                            case .play(let spec): PlayScreen(spec: spec)
                            case .wardrobe: WardrobeView()
                            }
                        }
                }
                .fullScreenCover(isPresented: $app.showOnboarding) {
                    OnboardingView()
                }
            }
        }
        .transaction { t in
            if app.options.calm { t.disablesAnimations = true }
        }
        .sheet(isPresented: $app.showPaywall) { PaywallView() }
        .sheet(isPresented: $app.showSettings) { SettingsView() }
        .task { await app.store.load() }
        .task {
            guard app.options.demo else { return }
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            app.open(app.dailySong, difficulty: .hard)
        }
    }
}

/// -screenshotScene <名前> で開く画面（CI の撮影）。名前の後ろの _ja は日本語で開く
struct ScreenshotScene: View {
    @Environment(AppModel.self) private var app
    let name: String
    @State private var model: PlayModel?
    @State private var ready = false

    var body: some View {
        Group {
            if ready { content } else { Theme.roomBackground().ignoresSafeArea() }
        }
        .task { prepare() }
    }

    @ViewBuilder
    private var content: some View {
        switch name {
        case "onboarding": OnboardingView(startPage: 0)
        case "onboarding2": OnboardingView(startPage: 1)
        case "onboarding3": OnboardingView(startPage: 2)
        case "paywall": PaywallView()
        case "settings": SettingsView()
        case "wardrobe": NavigationStack { WardrobeView() }
        case "empty": NavigationStack { WardrobeView() }
        case "play", "ready", "result", "unravel", "practice":
            if let model { NavigationStack { PlayView(model: model) } }
        case "wide":
            if let model { WideFrame { NavigationStack { PlayView(model: model) } } }
        case "widehome":
            WideFrame { NavigationStack { HomeView().toolbar(.hidden, for: .navigationBar) } }
        default:
            NavigationStack { HomeView().toolbar(.hidden, for: .navigationBar) }
        }
    }

    private func prepare() {
        app.progress = name == "empty" ? Progress(onboarded: true) : SampleProgress.make(today: app.today)
        let song = Catalog.song(2)
        switch name {
        case "play", "wide":
            let m = PlayModel(spec: PlaySpec(songID: song.id, difficulty: .normal), calm: true)
            m.freeze(at: 0.58)
            model = m
        case "practice":
            let m = PlayModel(spec: PlaySpec(songID: 12, difficulty: .hard, practice: true), calm: true)
            m.freeze(at: 0.4, sigma: 0.06)
            model = m
        case "ready":
            model = PlayModel(spec: PlaySpec(songID: app.dailySong.id, difficulty: .normal, isDaily: true), calm: true)
        case "result":
            let m = PlayModel(spec: PlaySpec(songID: song.id, difficulty: .normal), calm: true)
            m.forceFinish(unravel: false)
            m.savedAsBest = true
            model = m
        case "unravel":
            let m = PlayModel(spec: PlaySpec(songID: 5, difficulty: .hard), calm: true)
            m.forceFinish(unravel: true)
            model = m
        default:
            break
        }
        ready = true
    }
}

/// 撮影用の見本の記録
enum SampleProgress {
    static func make(today: Int) -> Progress {
        var p = Progress(onboarded: true)
        let picks: [(Int, Difficulty, Double, YarnPalette, Int)] = [
            (1, .normal, 0.03, .berry, 0), (3, .easy, 0.04, .pine, 1), (2, .normal, 0.05, .oat, 2),
            (7, .hard, 0.045, .berry, 3), (6, .normal, 0.035, .pine, 5), (8, .easy, 0.03, .oat, 6),
        ]
        var rng = SeededRandom(seed: 21)
        for (id, difficulty, sigma, palette, back) in picks {
            let chart = Catalog.song(id).chart(difficulty)
            var s = KnitSession(chart: chart)
            s.autoplay(until: chart.duration + 1, rng: &rng) { max(-0.1, min(0.1, $0.gauss(sigma))) }
            p.record(s, songID: id, difficulty: difficulty, palette: palette, day: today - back, isDaily: back % 2 == 0)
        }
        for back in [4, 7, 8, 9, 11] { p.knitDays.insert(today - back) }
        p.totalStitches = 2_316
        return p
    }
}

/// 広い画面（iPhone Duo の内側）の並びを、普通の画面に縮めて撮る
struct WideFrame<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        GeometryReader { proxy in
            let size = CGSize(width: 900, height: 640)
            let scale = proxy.size.width / size.width
            content()
                .environment(\.horizontalSizeClass, .regular)
                .frame(width: size.width, height: size.height)
                .scaleEffect(scale, anchor: .topLeading)
                .frame(width: proxy.size.width, height: size.height * scale, alignment: .topLeading)
                .frame(maxHeight: .infinity, alignment: .center)
        }
        .background(Theme.roomBackground().ignoresSafeArea())
    }
}
