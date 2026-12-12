import SwiftUI

/// はじめの 3 ページ：拍で編む → 3 つの編み方 → 穴とほつれ（記録は端末の中だけ）
struct OnboardingView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var page: Int

    init(startPage: Int = 0) {
        _page = State(initialValue: startPage)
    }

    var body: some View {
        ZStack {
            Theme.roomBackground().ignoresSafeArea()
            VStack(spacing: 18) {
                HStack(spacing: 6) {
                    ForEach(0..<3, id: \.self) { i in
                        Capsule().fill(i == page ? Theme.flame : Theme.creamSoft.opacity(0.35))
                            .frame(width: i == page ? 26 : 10, height: 6)
                    }
                }
                .padding(.top, 20)
                Spacer(minLength: 0)
                illustration
                    .frame(height: 230)
                    .padding(.horizontal, 20)
                VStack(spacing: 10) {
                    Text(titles[page])
                        .font(Theme.title(28))
                        .foregroundStyle(Theme.cream)
                        .multilineTextAlignment(.center)
                    Text(bodies[page])
                        .font(Theme.body)
                        .foregroundStyle(Theme.cream.opacity(0.9))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 28)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: 560)
            .animation(.easeOut(duration: 0.3), value: page)
        }
        .safeAreaInset(edge: .bottom) {
            Button {
                SongPlayer.shared.tap()
                if page < 2 { page += 1 } else { app.finishOnboarding() }
            } label: {
                Text(page < 2 ? L("つぎへ") : L("暖炉の前に座る"))
            }
            .buttonStyle(YarnButtonStyle())
            .accessibilityIdentifier("main.onboarding.next")
            .padding(.horizontal, 24)
            .padding(.bottom, 10)
            .frame(maxWidth: 560)
        }
    }

    private var titles: [LocalizedStringKey] { ["拍に合わせて、1 目ずつ", "3 つの編み方", "ずれると穴、穴が増えるとほつれる"] }

    private var bodies: [LocalizedStringKey] {
        [
            "暖炉の前で、曲を聞きながらセーターを編む。印が輪に重なった瞬間に叩くと、1 目編める。",
            "タップは表目、長押しは裏目のこぶ、スワイプは色替え。色替えのところで模様が浮かぶ。",
            "ずれた目は穴になって残る。穴が 1 割を超えるとほどけて最初から。記録はこの端末の中だけに残ります。",
        ]
    }

    @ViewBuilder
    private var illustration: some View {
        switch page {
        case 0:
            // 動く見本：4 秒ごとにくり返し、自動の弾き手が 1 目ずつ編む（撮影・動きを減らす設定では止まった絵）
            TimelineView(.animation(minimumInterval: 1.0 / 30, paused: app.options.calm || reduceMotion)) { timeline in
                let loop = (app.options.calm || reduceMotion) ? 3.4 : timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 4)
                let sample = Self.sample(extra: loop)
                HStack(spacing: 12) {
                    SweaterView(stitches: sample.0.stitches, results: sample.1.results, palette: .berry, showNeedle: true)
                    Canvas { ctx, size in
                        LaneDrawing(chart: sample.0, session: sample.1, time: sample.2,
                                    lastEvent: nil, lastEventTime: -10).draw(&ctx, size: size)
                    }
                    .feltPlate()
                }
            }
        case 1:
            HStack(spacing: 12) {
                kindCard(.knit, "タップ", "表目")
                kindCard(.purl, "長押し", "裏目")
                kindCard(.swap, "スワイプ", "色替え")
            }
        default:
            let song = Catalog.songs[1]
            let chart = song.chart(.normal)
            let results: [Judgment?] = chart.notes.prefix(90).map { $0.index % 11 == 4 ? Judgment.hole : Judgment.perfect }
            SweaterView(stitches: chart.stitches, results: results, palette: .pine, loosen: 0.25)
        }
    }

    /// 見本：1 曲目を 40 目まで編んだところ
    static let sampleChart = Catalog.songs[0].chart(.normal)

    static func sample(extra: Double) -> (Chart, KnitSession, Double) {
        let chart = sampleChart
        let time = chart.notes[30].time + extra
        var session = KnitSession(chart: chart)
        var rng = SeededRandom(seed: 1)
        session.autoplay(until: time, rng: &rng)
        return (chart, session, time)
    }

    private func kindCard(_ kind: StitchKind, _ gesture: LocalizedStringKey, _ name: LocalizedStringKey) -> some View {
        VStack(spacing: 10) {
            Canvas { ctx, size in
                var c = ctx
                c.translateBy(x: size.width / 2, y: size.height / 2)
                c.scaleBy(x: 1.3, y: 1.3)
                LaneDrawing(chart: Catalog.songs[0].chart(.easy), session: KnitSession(chart: Catalog.songs[0].chart(.easy)), time: 0)
                    .drawMark(&c, kind: kind, at: .zero, dim: false)
            }
            .frame(height: 80)
            Text(gesture).font(Theme.heading(18)).foregroundStyle(Theme.flame)
            Text(name).font(Theme.label).foregroundStyle(Theme.cream)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 18)
        .feltPlate()
    }
}
