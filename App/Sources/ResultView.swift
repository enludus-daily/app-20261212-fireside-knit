import SwiftUI

/// 1 曲を終えたあと：仕上がり（星・数）か、ほつれ（上の段からほどけて落ちる）
struct ResultPanel: View {
    @Environment(AppModel.self) private var app
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let model: PlayModel
    @State private var shown = false
    @State private var loosen = 0.0
    @State private var unravelStart: Date?
    @State private var shareImage: UIImage?

    private var session: KnitSession { model.session }

    var body: some View {
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea()
                .allowsHitTesting(false)
            VStack(spacing: 12) {
                ScrollView {
                    VStack(spacing: 12) {
                        Text(title)
                            .font(Theme.title(30))
                            .foregroundStyle(session.unraveled ? Theme.berry : Theme.flame)
                        Text(message)
                            .font(Theme.body)
                            .foregroundStyle(Theme.cream.opacity(0.92))
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                        TimelineView(.animation(minimumInterval: nil, paused: unravelStart == nil)) { timeline in
                            SweaterView(stitches: model.chart.stitches, results: session.results, palette: app.palette,
                                        loosen: currentLoosen(at: timeline.date))
                        }
                        .frame(height: 230)
                            .scaleEffect(shown || reduceMotion ? 1 : 0.85)
                        if session.isCleared {
                            StarRow(stars: session.stars, size: 28)
                                .scaleEffect(shown || reduceMotion ? 1 : 0.4)
                        }
                        stats
                        if model.savedAsBest {
                            Label("物干しに新しい 1 枚", systemImage: "sparkles")
                                .font(Theme.label)
                                .foregroundStyle(Theme.gold)
                        }
                    }
                    .padding(20)
                    .frame(maxWidth: .infinity)
                }
                .scrollBounceBehavior(.basedOnSize)
                buttons
            }
            .padding(.top, 8)
            .padding(.bottom, 12)
            .padding(.horizontal, 16)
            .feltPlate(fill: Theme.feltHigh, radius: Theme.radiusL)
            .padding(.horizontal, 12)
            .padding(.vertical, 16)
            .frame(maxWidth: 600)
        }
        .onAppear(perform: appear)
    }

    /// ほつれの動き：1.4 秒で上の段からほどけて落ちる（ease-in）。終わったら止める
    private func currentLoosen(at date: Date) -> Double {
        guard let start = unravelStart else { return loosen }
        let k = min(1, max(0, date.timeIntervalSince(start) / 1.4))
        if k >= 1 {
            Task { @MainActor in
                loosen = 1
                unravelStart = nil
            }
        }
        return k * k
    }

    private var title: LocalizedStringKey {
        if session.unraveled { return "ほつれた…" }
        if model.spec.practice { return "練習の 1 枚" }
        return session.stars == 3 ? "穴ひとつない 1 枚" : "仕上がった！"
    }

    private var message: LocalizedStringKey {
        if session.unraveled { return "穴が \(session.holeLimit) を超えると、ほどけてしまう。足踏みの「とん」に合わせて、もう一度" }
        if model.spec.practice { return "練習の 1 枚は棚にかけません。本番で、物干しにかけよう" }
        if session.holes == 0 { return "どの目もそろった。暖炉の前で、いちばんの 1 枚" }
        return "穴 \(session.holes) つ。ぴったりの拍で、穴は消せる"
    }

    private var stats: some View {
        HStack(spacing: 8) {
            stat(value: session.perfects, label: "ぴったり", color: Theme.glow)
            stat(value: session.goods, label: "よし", color: Theme.flame)
            stat(value: session.holes, label: "穴", color: Theme.berry)
            stat(value: session.bestCombo, label: "れんぞく", color: Theme.cream)
        }
    }

    private func stat(value: Int, label: LocalizedStringKey, color: Color) -> some View {
        VStack(spacing: 2) {
            Text(verbatim: String(value))
                .font(Theme.number(24))
                .foregroundStyle(color)
            Text(label)
                .font(Theme.caption)
                .foregroundStyle(Theme.creamSoft)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: Theme.radiusS).fill(Theme.felt))
    }

    @ViewBuilder
    private var buttons: some View {
        if session.unraveled {
            Button("ほどいて編みなおす") { model.restart() }
                .buttonStyle(YarnButtonStyle())
                .accessibilityIdentifier("main.retry")
            Button("部屋へ戻る") { goHome() }
                .buttonStyle(YarnButtonStyle(prominent: false))
                .accessibilityIdentifier("main.hang")
        } else {
            Button(model.spec.practice ? L("部屋へ戻る") : L("物干しにかける")) { goHome() }
                .buttonStyle(YarnButtonStyle())
                .accessibilityIdentifier("main.hang")
            HStack(spacing: 10) {
                Button("もう一度") { model.restart() }
                    .buttonStyle(YarnButtonStyle(prominent: false))
                    .accessibilityIdentifier("main.retry")
                if let shareImage {
                    let image = Image(uiImage: shareImage)
                    ShareLink(item: image, preview: SharePreview(Text("わたしの冬服"), image: image)) {
                        Label("見せる", systemImage: "square.and.arrow.up")
                    }
                    .buttonStyle(YarnButtonStyle(prominent: false))
                }
            }
        }
    }

    private func goHome() {
        let cleared = session.isCleared && !model.spec.practice
        model.leave()
        if !app.path.isEmpty { app.path.removeLast() }
        if cleared { app.offerProAfterClear() }
    }

    private func appear() {
        if reduceMotion || model.calm {
            shown = true
            loosen = session.unraveled ? 0.55 : 0
        } else {
            withAnimation(.spring(response: 0.45, dampingFraction: 0.6)) { shown = true }
            if session.unraveled { unravelStart = Date().addingTimeInterval(0.2) }
        }
        if session.isCleared && !model.calm {
            let card = ShareCard(song: model.song, chart: model.chart, results: session.results, stars: session.stars,
                                 palette: app.palette, locale: locale)
            let renderer = ImageRenderer(content: card)
            renderer.scale = 3
            shareImage = renderer.uiImage
        }
    }
}

/// 共有の札（360 × 480）：セーターと曲の名前と星
struct ShareCard: View {
    let song: Song
    let chart: Chart
    let results: [Judgment?]
    let stars: Int
    let palette: YarnPalette
    let locale: Locale

    var body: some View {
        VStack(spacing: 12) {
            Text("だんろの編みもの")
                .font(Theme.caption)
                .foregroundStyle(Theme.flame)
            SweaterView(stitches: chart.stitches, results: results, palette: palette)
                .frame(height: 300)
            Text(song.title(locale))
                .font(Theme.title(24))
                .foregroundStyle(Theme.cream)
            StarRow(stars: stars, size: 22)
        }
        .padding(24)
        .frame(width: 360, height: 480)
        .background(Theme.roomBackground())
        .environment(\.locale, locale)
    }
}
