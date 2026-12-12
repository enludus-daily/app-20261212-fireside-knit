import SwiftUI

/// 編む画面の入れ物（曲ごとに状態を作り、1 曲ごとに保存する）
struct PlayScreen: View {
    @Environment(AppModel.self) private var app
    let spec: PlaySpec
    @State private var model: PlayModel?

    var body: some View {
        Group {
            if let model {
                PlayView(model: model)
            } else {
                Theme.roomBackground().ignoresSafeArea()
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden(true)
        .task {
            guard model == nil else { return }
            let m = PlayModel(spec: spec, calm: app.options.calm, limitSeconds: app.options.demo ? 15 : nil)
            m.offset = Double(app.settings.offsetMS) / 1000
            let appModel = app
            m.onFinish = { [weak m] session in
                let best = appModel.finish(spec, session: session)
                m?.savedAsBest = best
            }
            model = m
            if app.options.demo {
                m.autoplay = true
                await m.start()
            } else {
                await m.prepare()
            }
        }
        .onDisappear { model?.leave() }
    }
}

struct PlayView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.horizontalSizeClass) private var hSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let model: PlayModel
    @State private var touching = false

    var body: some View {
        ZStack {
            Theme.roomBackground().ignoresSafeArea()
            if hSize == .regular {
                HStack(spacing: 20) {
                    VStack(spacing: 12) {
                        topBar
                        statusRow
                        laneArea
                    }
                    .frame(maxWidth: .infinity)
                    sweaterPanel
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .padding(20)
            } else {
                GeometryReader { proxy in
                    VStack(spacing: 10) {
                        topBar
                        sweaterPanel
                            .frame(maxHeight: .infinity)
                        statusRow
                        laneArea
                            .frame(height: max(230, proxy.size.height * 0.42))
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 8)
                }
            }
            overlays
        }
        .sensoryFeedback(trigger: model.feedbackSerial) { _, _ in
            guard app.settings.haptics, let e = model.lastEvent, e.judgment != .hole else { return nil }
            return e.judgment == .perfect ? .impact(weight: .light) : .selection
        }
        .sensoryFeedback(trigger: model.holeSerial) { _, _ in app.settings.haptics ? .error : nil }
        .sensoryFeedback(trigger: model.comboSerial) { _, _ in app.settings.haptics ? .impact(weight: .medium) : nil }
        .sensoryFeedback(trigger: model.phase) { _, new in
            guard app.settings.haptics, new == .finished else { return nil }
            return model.session.unraveled ? .impact(weight: .heavy) : .success
        }
    }

    // MARK: 上の段

    private var topBar: some View {
        HStack(spacing: 12) {
            if model.phase == .playing {
                Button {
                    model.pause()
                } label: {
                    Image(systemName: "pause.fill")
                        .font(.system(size: 18, weight: .heavy))
                        .foregroundStyle(Theme.cream)
                        .frame(width: 48, height: 48)
                        .background(Circle().fill(Theme.feltHigh))
                }
                .accessibilityLabel(Text("止める"))
                .accessibilityIdentifier("main.pause")
            } else {
                Button {
                    model.leave()
                    if !app.path.isEmpty { app.path.removeLast() }
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 17, weight: .heavy))
                        .foregroundStyle(Theme.cream)
                        .frame(width: 48, height: 48)
                        .background(Circle().fill(Theme.feltHigh))
                }
                .accessibilityLabel(Text("部屋へ戻る"))
                .accessibilityIdentifier("play.close")
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(model.song.title(appLocale))
                    .font(Theme.heading(18))
                    .foregroundStyle(Theme.cream)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(subtitle)
                    .font(Theme.caption)
                    .foregroundStyle(Theme.creamSoft)
                    .lineLimit(1)
            }
            Spacer(minLength: 4)
            holeMeter
        }
    }

    @Environment(\.locale) private var appLocale

    private var subtitle: LocalizedStringKey {
        let bpm = Int(model.chart.bpm)
        if model.spec.practice { return "練習・♩\(bpm)・ほつれない" }
        switch model.spec.difficulty {
        case .easy: return "やさしい・♩\(bpm)"
        case .normal: return "ふつう・♩\(bpm)"
        case .hard: return "むずかしい・♩\(bpm)"
        }
    }

    private var holeMeter: some View {
        let left = model.holesLeft
        let danger = !model.spec.practice && left <= 3
        return VStack(alignment: .trailing, spacing: 2) {
            Text(model.spec.practice ? L("ほつれない") : L("ほつれまで"))
                .font(Theme.caption)
                .foregroundStyle(Theme.creamSoft)
            HStack(spacing: 4) {
                YarnBall(color: danger ? Theme.berry : Theme.flame)
                    .frame(width: 16, height: 16)
                Text(verbatim: model.spec.practice ? "∞" : String(left))
                    .font(Theme.number(20))
                    .foregroundStyle(danger ? Theme.berry : Theme.cream)
                    .contentTransition(.numericText())
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(Capsule().fill(Theme.feltHigh))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("ほつれまで \(left)"))
    }

    // MARK: セーター

    private var sweaterPanel: some View {
        SweaterView(stitches: model.chart.stitches, results: model.session.results, palette: app.palette,
                    showNeedle: model.phase != .finished)
            .padding(12)
            .feltPlate(fill: Theme.felt.opacity(0.6), radius: Theme.radiusL)
    }

    private var statusRow: some View {
        HStack(spacing: 14) {
            Label {
                Text("れんぞく \(model.session.combo)")
                    .font(Theme.number(16))
                    .contentTransition(.numericText())
            } icon: {
                Image(systemName: "flame.fill")
            }
            .foregroundStyle(model.session.combo >= 10 ? Theme.flame : Theme.creamSoft)
            Spacer()
            ProgressView(value: model.session.progress)
                .tint(Theme.flame)
                .frame(maxWidth: 140)
                .accessibilityLabel(Text("編んだ目"))
        }
        .padding(.horizontal, 4)
    }

    // MARK: 叩く所（画面の下の広い面）

    private var laneArea: some View {
        VStack(spacing: 8) {
            ZStack {
                LaneView(model: model)
                GeometryReader { proxy in
                    judgmentLabel
                        .position(x: proxy.size.width * 0.2 + 18, y: proxy.size.height * 0.5 - 56)
                }
                .allowsHitTesting(false)
            }
            .frame(maxHeight: .infinity)
            legend
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 6)
        .feltPlate(fill: Theme.felt, radius: Theme.radiusL)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { v in
                    if !touching {
                        touching = true
                        model.press()
                    }
                    model.drag(Double(hypot(v.translation.width, v.translation.height)))
                }
                .onEnded { _ in
                    touching = false
                    model.release()
                }
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("編む所。タップで表目、長押しで裏目、スワイプで色替え"))
        .accessibilityAddTraits(.allowsDirectInteraction)
        .accessibilityIdentifier("play.lane")
    }

    @ViewBuilder
    private var judgmentLabel: some View {
        if let e = model.lastEvent, model.phase == .playing {
            Text(label(for: e.judgment))
                .font(Theme.heading(20))
                .foregroundStyle(e.judgment == .hole ? Theme.berry : (e.judgment == .perfect ? Theme.glow : Theme.flame))
                .shadow(color: .black.opacity(0.5), radius: 3, y: 2)
                .id(model.feedbackSerial)
                .transition(reduceMotion ? .opacity : .scale(scale: 0.6).combined(with: .opacity))
                .animation(reduceMotion ? nil : .spring(response: 0.22, dampingFraction: 0.55), value: model.feedbackSerial)
        }
    }

    private func label(for j: Judgment) -> LocalizedStringKey {
        switch j {
        case .perfect: "ぴったり"
        case .good: "よし"
        case .hole: "目がとんだ"
        }
    }

    private var legend: some View {
        HStack(spacing: 6) {
            legendChip(kind: .knit, text: "タップ＝表目")
            legendChip(kind: .purl, text: "長押し＝裏目")
            legendChip(kind: .swap, text: "スワイプ＝色替え")
        }
        .padding(.horizontal, 6)
    }

    private func legendChip(kind: StitchKind, text: LocalizedStringKey) -> some View {
        HStack(spacing: 4) {
            Canvas { ctx, size in
                let drawing = LaneDrawing(chart: model.chart, session: model.session, time: 0)
                drawing.drawLegendMark(&ctx, kind: kind, size: size)
            }
            .frame(width: 22, height: 22)
            Text(text)
                .font(Theme.caption)
                .foregroundStyle(Theme.cream)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: 重ねる板

    @ViewBuilder
    private var overlays: some View {
        switch model.phase {
        case .ready:
            ReadyPanel(model: model)
        case .paused:
            PausePanel(model: model)
        case .finished:
            ResultPanel(model: model)
        case .playing:
            EmptyView()
        }
    }
}

extension LaneDrawing {
    /// 説明の小さな印
    func drawLegendMark(_ ctx: inout GraphicsContext, kind: StitchKind, size: CGSize) {
        var c = ctx
        c.translateBy(x: size.width / 2, y: size.height / 2)
        c.scaleBy(x: 0.45, y: 0.45)
        drawMark(&c, kind: kind, at: .zero, dim: false)
    }
}

/// 始める前：曲の説明と「糸をかける」（下に固定）
struct ReadyPanel: View {
    @Environment(\.locale) private var locale
    let model: PlayModel

    var body: some View {
        VStack {
            Spacer()
            VStack(spacing: 12) {
                Text(model.song.title(locale))
                    .font(Theme.title(26))
                    .foregroundStyle(Theme.cream)
                    .multilineTextAlignment(.center)
                Text("拍に合わせて 1 目ずつ。輪に印が重なった瞬間に叩く。ずれると目が飛んで穴になる")
                    .font(Theme.body)
                    .foregroundStyle(Theme.cream.opacity(0.9))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 14) {
                    infoPill(icon: "metronome.fill", text: "♩\(Int(model.chart.bpm))")
                    infoPill(icon: "square.grid.3x3.fill", text: "\(model.chart.notes.count) 目")
                    infoPill(icon: "clock.fill", text: "\(Int(model.chart.duration)) 秒")
                }
                Button {
                    Task { await model.start() }
                } label: {
                    Text(model.loading ? L("糸を用意しています…") : L("糸をかける"))
                }
                .buttonStyle(YarnButtonStyle())
                .accessibilityIdentifier("main.start")
            }
            .padding(20)
            .feltPlate(fill: Theme.feltHigh, radius: Theme.radiusL)
            .padding(.horizontal, 16)
            .padding(.bottom, 12)
            .frame(maxWidth: 560)
        }
    }

    private func infoPill(icon: String, text: LocalizedStringKey) -> some View {
        Label {
            Text(text).font(Theme.number(14))
        } icon: {
            Image(systemName: icon).font(.system(size: 12, weight: .bold))
        }
        .foregroundStyle(Theme.flame)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Capsule().fill(Theme.felt))
    }
}

/// 止めている間
struct PausePanel: View {
    @Environment(AppModel.self) private var app
    let model: PlayModel

    var body: some View {
        ZStack {
            Color.black.opacity(0.5).ignoresSafeArea()
            VStack(spacing: 12) {
                Text("ひと休み")
                    .font(Theme.title(28))
                    .foregroundStyle(Theme.cream)
                Text("暖炉の火は消えません。つづきから編めます")
                    .font(Theme.body)
                    .foregroundStyle(Theme.creamSoft)
                    .multilineTextAlignment(.center)
                Button("つづける") { model.resume() }
                    .buttonStyle(YarnButtonStyle())
                    .accessibilityIdentifier("main.resume")
                HStack(spacing: 10) {
                    Button("はじめから") { model.restart() }
                        .buttonStyle(YarnButtonStyle(prominent: false))
                    Button("部屋へ戻る") {
                        model.leave()
                        if !app.path.isEmpty { app.path.removeLast() }
                    }
                    .buttonStyle(YarnButtonStyle(prominent: false))
                }
            }
            .padding(22)
            .feltPlate(fill: Theme.feltHigh, radius: Theme.radiusL)
            .padding(24)
            .frame(maxWidth: 520)
        }
    }
}
