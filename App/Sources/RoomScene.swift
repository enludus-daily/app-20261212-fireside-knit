import SwiftUI

/// 暖炉の部屋の絵（自作の Canvas）：窓の外の雪、石の暖炉と火、物干しにかかった冬服
struct RoomScene: View {
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let paused = app.options.calm || reduceMotion || !app.path.isEmpty
        GeometryReader { proxy in
            ZStack(alignment: .topLeading) {
                TimelineView(.animation(minimumInterval: 1.0 / 24, paused: paused)) { timeline in
                    let t = paused ? 12.0 : timeline.date.timeIntervalSinceReferenceDate
                    Canvas { ctx, size in
                        RoomDrawing.draw(&ctx, size: size, time: t)
                    }
                }
                clothesline(width: proxy.size.width)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: Theme.radiusL, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.radiusL, style: .continuous)
                .stroke(Theme.cream.opacity(0.2), style: StrokeStyle(lineWidth: 1.5, dash: [5, 5]))
                .allowsHitTesting(false)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("暖炉の部屋。物干しに \(min(app.progress.best.count, 4)) 枚"))
    }

    /// 物干しのひも（上の段）と、新しい順に 4 枚
    private func clothesline(width: CGFloat) -> some View {
        let hung = Array(app.progress.wardrobe.prefix(4))
        return ZStack(alignment: .topLeading) {
            Path { p in
                p.move(to: CGPoint(x: 0, y: 22))
                p.addQuadCurve(to: CGPoint(x: width, y: 22), control: CGPoint(x: width / 2, y: 40))
            }
            .stroke(Theme.creamSoft.opacity(0.7), lineWidth: 1.5)
            if hung.isEmpty {
                Text("仕上げた冬服は、ここに干される")
                    .font(Theme.caption)
                    .foregroundStyle(Theme.cream.opacity(0.85))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(Theme.night.opacity(0.55)))
                    .position(x: width * 0.5, y: 52)
            }
            ForEach(Array(hung.enumerated()), id: \.element.id) { i, sweater in
                let x = width * (0.14 + CGFloat(i) * 0.2)
                let sag = 22 + 18 * (1 - pow((x - width / 2) / (width / 2), 2))
                VStack(spacing: 0) {
                    // 洗濯ばさみ
                    RoundedRectangle(cornerRadius: 2).fill(Theme.wood).frame(width: 6, height: 12)
                    SweaterView(stitches: Chart.stitches(motif: Catalog.song(sweater.songID).motif), results: sweater.results, palette: sweater.palette)
                        .frame(width: 64, height: 58)
                        .offset(y: -6)
                }
                .rotationEffect(.degrees(Double(i % 2 == 0 ? -4 : 3)), anchor: .top)
                .position(x: x, y: sag + 30)
            }
        }
        .allowsHitTesting(false)
    }
}

enum RoomDrawing {
    static func draw(_ ctx: inout GraphicsContext, size: CGSize, time t: Double) {
        let w = size.width, h = size.height
        // 壁（木の板）
        ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(Gradient(colors: [Color(hex: 0x3A2018), Color(hex: 0x24130E)]),
                                                                                  startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
        var x: CGFloat = 0
        var plank = 0
        while x < w {
            ctx.fill(Path(CGRect(x: x, y: 0, width: 1, height: h)), with: .color(.black.opacity(0.25)))
            x += plank % 2 == 0 ? 46 : 38
            plank += 1
        }

        // 窓（右）：夜の青と雪
        let win = CGRect(x: w * 0.58, y: h * 0.26, width: w * 0.34, height: h * 0.5)
        let winPath = Path(roundedRect: win, cornerRadius: 8)
        ctx.fill(winPath, with: .linearGradient(Gradient(colors: [Color(hex: 0x14203A), Theme.windowNight]),
                                                startPoint: CGPoint(x: 0, y: win.minY), endPoint: CGPoint(x: 0, y: win.maxY)))
        var snowCtx = ctx
        snowCtx.clip(to: winPath)
        // 遠くの雪の丘
        var hill = Path()
        hill.move(to: CGPoint(x: win.minX, y: win.maxY - win.height * 0.18))
        hill.addQuadCurve(to: CGPoint(x: win.maxX, y: win.maxY - win.height * 0.24), control: CGPoint(x: win.midX, y: win.maxY - win.height * 0.42))
        hill.addLine(to: CGPoint(x: win.maxX, y: win.maxY))
        hill.addLine(to: CGPoint(x: win.minX, y: win.maxY))
        hill.closeSubpath()
        snowCtx.fill(hill, with: .color(Theme.snow.opacity(0.85)))
        var rng = SeededRandom(seed: 17)
        for _ in 0..<26 {
            let sx = rng.uniform(0, 1), speed = rng.uniform(0.04, 0.1), r = rng.uniform(1.2, 2.6), phase = rng.uniform(0, 1)
            let fy = (phase + t * speed).truncatingRemainder(dividingBy: 1)
            let fx = sx + 0.03 * sin(t * 0.8 + phase * 6)
            let p = CGPoint(x: win.minX + CGFloat(fx) * win.width, y: win.minY + CGFloat(fy) * win.height)
            snowCtx.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r)), with: .color(Theme.snow.opacity(0.9)))
        }
        // 窓枠
        ctx.stroke(winPath, with: .color(Theme.woodDark), lineWidth: 6)
        ctx.fill(Path(CGRect(x: win.midX - 2, y: win.minY, width: 4, height: win.height)), with: .color(Theme.woodDark))
        ctx.fill(Path(CGRect(x: win.minX, y: win.midY - 2, width: win.width, height: 4)), with: .color(Theme.woodDark))

        // 暖炉（左下）：石のアーチ
        let fp = CGRect(x: w * 0.06, y: h * 0.42, width: w * 0.42, height: h * 0.58)
        ctx.fill(Path(roundedRect: fp, cornerRadius: 10), with: .color(Color(hex: 0x6B5A50)))
        var stones = SeededRandom(seed: 5)
        for row in 0..<5 {
            for col in 0..<5 {
                let sw = fp.width / 5, sh = fp.height / 5
                let rect = CGRect(x: fp.minX + CGFloat(col) * sw + (row % 2 == 0 ? 0 : sw / 2), y: fp.minY + CGFloat(row) * sh, width: sw - 3, height: sh - 3)
                guard rect.maxX <= fp.maxX + 1 else { continue }
                ctx.fill(Path(roundedRect: rect, cornerRadius: 4), with: .color(Color(hex: 0x7D6A5E).opacity(stones.uniform(0.5, 1))))
            }
        }
        let mouth = CGRect(x: fp.minX + fp.width * 0.18, y: fp.minY + fp.height * 0.3, width: fp.width * 0.64, height: fp.height * 0.7)
        var arch = Path()
        arch.move(to: CGPoint(x: mouth.minX, y: mouth.maxY))
        arch.addLine(to: CGPoint(x: mouth.minX, y: mouth.minY + mouth.width / 2))
        arch.addArc(center: CGPoint(x: mouth.midX, y: mouth.minY + mouth.width / 2), radius: mouth.width / 2, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
        arch.addLine(to: CGPoint(x: mouth.maxX, y: mouth.maxY))
        arch.closeSubpath()
        ctx.fill(arch, with: .color(Color(hex: 0x120806)))
        // 火の明かり
        ctx.fill(Path(ellipseIn: CGRect(x: mouth.midX - 120, y: mouth.maxY - 120, width: 240, height: 200)),
                 with: .radialGradient(Gradient(colors: [Theme.ember.opacity(0.45), .clear]), center: CGPoint(x: mouth.midX, y: mouth.maxY - 20), startRadius: 0, endRadius: 120))
        // 薪
        for k in 0..<2 {
            let log = CGRect(x: mouth.minX + mouth.width * 0.12, y: mouth.maxY - 14 - CGFloat(k) * 6, width: mouth.width * 0.76, height: 10)
            var c = ctx
            c.translateBy(x: log.midX, y: log.midY)
            c.rotate(by: .degrees(k == 0 ? 4 : -5))
            c.fill(Path(roundedRect: CGRect(x: -log.width / 2, y: -5, width: log.width, height: 10), cornerRadius: 5), with: .color(Theme.woodDark))
        }
        // 炎（3 枚。ゆらぐ）
        let flames: [(Double, Double, Color)] = [(0.0, 1.0, Theme.emberDeep), (0.9, 0.78, Theme.ember), (1.7, 0.5, Theme.flame)]
        for (k, (ph, scale, color)) in flames.enumerated() {
            for j in 0..<3 {
                let cx = mouth.midX + CGFloat(j - 1) * mouth.width * 0.2
                let flick = 0.85 + 0.15 * sin(t * (5.2 + Double(j)) + ph + Double(k))
                let fh = mouth.height * 0.62 * CGFloat(scale * flick) * (j == 1 ? 1 : 0.75)
                let fw = mouth.width * 0.22 * CGFloat(scale)
                let base = mouth.maxY - 16
                let sway = CGFloat(sin(t * 3.1 + Double(j) * 2 + ph)) * fw * 0.25
                var f = Path()
                f.move(to: CGPoint(x: cx - fw / 2, y: base))
                f.addQuadCurve(to: CGPoint(x: cx + sway, y: base - fh), control: CGPoint(x: cx - fw * 0.6, y: base - fh * 0.5))
                f.addQuadCurve(to: CGPoint(x: cx + fw / 2, y: base), control: CGPoint(x: cx + fw * 0.6, y: base - fh * 0.5))
                f.closeSubpath()
                ctx.fill(f, with: .color(color))
            }
        }
        // 炉棚
        ctx.fill(Path(roundedRect: CGRect(x: fp.minX - 8, y: fp.minY - 10, width: fp.width + 16, height: 12), cornerRadius: 4), with: .color(Theme.wood))
        // 床
        ctx.fill(Path(CGRect(x: 0, y: h - 8, width: w, height: 8)), with: .color(Theme.woodDark))
        // 毛糸のかご（窓の下）
        let basket = CGRect(x: w * 0.66, y: h - 44, width: w * 0.2, height: 36)
        ctx.fill(Path(ellipseIn: CGRect(x: basket.minX + 8, y: basket.minY - 14, width: 26, height: 26)), with: .color(Theme.berry))
        ctx.fill(Path(ellipseIn: CGRect(x: basket.minX + 28, y: basket.minY - 18, width: 28, height: 28)), with: .color(Theme.cream))
        ctx.fill(Path(ellipseIn: CGRect(x: basket.maxX - 32, y: basket.minY - 12, width: 24, height: 24)), with: .color(Theme.pine))
        ctx.fill(Path(roundedRect: basket, cornerRadius: 8), with: .color(Theme.wood))
        for k in 0..<3 {
            ctx.fill(Path(CGRect(x: basket.minX, y: basket.minY + 8 + CGFloat(k) * 9, width: basket.width, height: 2)), with: .color(Theme.woodDark.opacity(0.6)))
        }
    }
}
