import SwiftUI

/// 編み棒と、流れてくる印（自作の Canvas）。右から左へ流れ、左の輪で叩く。
/// 表目＝生成りの輪、裏目＝緑のこぶ、色替え＝金のひし形と矢印。拍ごとに輪が小さく脈打つ
struct LaneView: View {
    let model: PlayModel

    var body: some View {
        TimelineView(.animation(minimumInterval: nil, paused: model.phase != .playing || model.frozenTime != nil)) { timeline in
            Canvas { ctx, size in
                LaneDrawing(chart: model.chart, session: model.session, time: model.now,
                            lastEvent: model.lastEvent, lastEventTime: model.lastEventTime).draw(&ctx, size: size)
            }
            .onChange(of: timeline.date) { _, _ in model.tick() }
        }
        .accessibilityHidden(true)
    }
}

/// 描き方（値だけ。撮影・説明の見本でも使う）
struct LaneDrawing {
    let chart: Chart
    let session: KnitSession
    let time: Double
    var lastEvent: KnitEvent?
    var lastEventTime = -10.0

    static let lead = 2.1
    static let tail = 0.5

    func draw(_ ctx: inout GraphicsContext, size: CGSize) {
        let hitX = size.width * 0.2
        let midY = size.height * 0.5
        let speed = (size.width - hitX) / CGFloat(Self.lead)
        let spb = chart.secondsPerBeat
        let beatPhase = time >= 0 ? (time / spb).truncatingRemainder(dividingBy: 1) : 0
        let pulse = CGFloat(pow(1 - beatPhase, 2))

        // 火の明かりが拍で脈打つ
        ctx.fill(Path(ellipseIn: CGRect(x: hitX - 140, y: midY - 140, width: 280, height: 280)),
                 with: .radialGradient(Gradient(colors: [Theme.ember.opacity(0.18 + 0.14 * Double(pulse)), .clear]),
                                       center: CGPoint(x: hitX, y: midY), startRadius: 0, endRadius: 140))

        // 編み棒（木）。先は輪の左でとがる
        let rodH: CGFloat = 12
        var rod = Path()
        rod.move(to: CGPoint(x: hitX - 46, y: midY))
        rod.addLine(to: CGPoint(x: hitX - 10, y: midY - rodH / 2))
        rod.addLine(to: CGPoint(x: size.width + 10, y: midY - rodH / 2))
        rod.addLine(to: CGPoint(x: size.width + 10, y: midY + rodH / 2))
        rod.addLine(to: CGPoint(x: hitX - 10, y: midY + rodH / 2))
        rod.closeSubpath()
        ctx.fill(rod, with: .linearGradient(Gradient(colors: [Theme.wood, Theme.woodDark]),
                                            startPoint: CGPoint(x: 0, y: midY - rodH / 2), endPoint: CGPoint(x: 0, y: midY + rodH / 2)))
        // 右下の毛糸玉から編み棒へ渡る糸（飾り）
        let ballC = CGPoint(x: size.width - 34, y: size.height - 30)
        var thread = Path()
        thread.move(to: CGPoint(x: ballC.x - 8, y: ballC.y - 14))
        thread.addQuadCurve(to: CGPoint(x: hitX + 4, y: midY + rodH / 2),
                            control: CGPoint(x: size.width * 0.55, y: size.height * 0.98))
        ctx.stroke(thread, with: .color(Theme.berry.opacity(0.75)), style: StrokeStyle(lineWidth: 3, lineCap: .round))
        let ball = Path(ellipseIn: CGRect(x: ballC.x - 22, y: ballC.y - 22, width: 44, height: 44))
        ctx.fill(ball, with: .color(Theme.berry))
        for k in 0..<4 {
            var arc = Path()
            arc.addArc(center: CGPoint(x: ballC.x - 30 + CGFloat(k) * 9, y: ballC.y - 4), radius: 26,
                       startAngle: .degrees(-55), endAngle: .degrees(55), clockwise: false)
            var clipped = ctx
            clipped.clip(to: ball)
            clipped.stroke(arc, with: .color(.black.opacity(0.22)), lineWidth: 3)
        }
        // 上の段の目安：これから編む段の小さな見本（12 目）
        drawRowGuide(&ctx, size: size)

        // 拍の刻み（木目）
        let firstBeat = Int(((time - Self.tail) / spb).rounded(.down))
        let lastBeat = Int(((time + Self.lead) / spb).rounded(.up))
        if lastBeat >= firstBeat {
            for b in firstBeat...lastBeat {
                let x = hitX + CGFloat(Double(b) * spb - time) * speed
                guard x > hitX - 4 else { continue }
                let bar = b % 4 == 0
                ctx.fill(Path(CGRect(x: x - 1, y: midY - rodH / 2 - (bar ? 8 : 4), width: 2, height: rodH + (bar ? 16 : 8))),
                         with: .color(Theme.cream.opacity(bar ? 0.35 : 0.18)))
            }
        }

        // 叩く輪
        let ringR: CGFloat = 32 * (1 + 0.08 * pulse)
        let ring = Path(ellipseIn: CGRect(x: hitX - ringR, y: midY - ringR, width: ringR * 2, height: ringR * 2))
        ctx.stroke(ring, with: .color(Theme.flame.opacity(0.9)), lineWidth: 3)
        ctx.stroke(Path(ellipseIn: CGRect(x: hitX - ringR - 7, y: midY - ringR - 7, width: (ringR + 7) * 2, height: (ringR + 7) * 2)),
                   with: .color(Theme.flame.opacity(0.25)), style: StrokeStyle(lineWidth: 1.5, dash: [4, 5]))

        // 判定の広がる輪
        let since = time - lastEventTime
        if let e = lastEvent, since >= 0, since < 0.35 {
            let k = CGFloat(since / 0.35)
            let r = ringR * (1 + 0.9 * k)
            let color: Color = e.judgment == .hole ? Theme.berry : (e.judgment == .perfect ? Theme.glow : Theme.flame)
            ctx.stroke(Path(ellipseIn: CGRect(x: hitX - r, y: midY - r, width: r * 2, height: r * 2)),
                       with: .color(color.opacity(Double(1 - k))), lineWidth: 4 * (1 - k) + 1)
        }

        // 印
        for note in chart.notes {
            let dt = note.time - time
            if dt > Self.lead { break }
            if dt < -Self.tail { continue }
            let result = note.index < session.results.count ? session.results[note.index] : nil
            var x = hitX + CGFloat(dt) * speed
            var y = midY
            var alpha = 1.0
            if let result {
                guard result == .hole else { continue }
                // 飛んだ目は落ちる
                let fall = max(0, -dt)
                y += CGFloat(fall) * 260
                alpha = max(0, 1 - fall * 2.2)
                x = max(x, hitX - 30)
            } else if dt < 0 {
                alpha = max(0, 1 + dt * 4)
            }
            var c = ctx
            c.opacity = alpha
            drawMark(&c, kind: note.kind, at: CGPoint(x: x, y: y), dim: result == .hole)
        }
    }

    /// いま編んでいる段の 12 目（編んだ目は塗り、これからの目は輪郭）。上の余白に小さく
    private func drawRowGuide(_ ctx: inout GraphicsContext, size: CGSize) {
        let next = session.results.firstIndex(where: { $0 == nil }) ?? chart.notes.count
        let row = min(next / Rules.width, chart.rows - 1)
        let cell: CGFloat = min(16, (size.width - 40) / CGFloat(Rules.width))
        let x0 = (size.width - cell * CGFloat(Rules.width)) / 2
        let y = 14.0
        for c in 0..<Rules.width {
            let i = row * Rules.width + c
            guard i < chart.stitches.count else { break }
            let st = chart.stitches[i]
            let r = CGRect(x: x0 + CGFloat(c) * cell + 2, y: y, width: cell - 4, height: cell - 4)
            let done = i < session.results.count && session.results[i] != nil
            let color: Color = st.contrast ? Theme.cream : Theme.berry
            if done {
                let hole = session.results[i] == .hole
                ctx.fill(Path(roundedRect: r, cornerRadius: 3), with: .color(hole ? Theme.night : color))
            } else {
                ctx.stroke(Path(roundedRect: r, cornerRadius: 3), with: .color(color.opacity(i == next ? 1 : 0.45)), lineWidth: i == next ? 2 : 1)
            }
        }
    }

    func drawMark(_ ctx: inout GraphicsContext, kind: StitchKind, at p: CGPoint, dim: Bool) {
        switch kind {
        case .knit:
            let loop = Path(ellipseIn: CGRect(x: p.x - 13, y: p.y - 21, width: 26, height: 42))
            ctx.stroke(loop, with: .color(dim ? Theme.creamSoft.opacity(0.5) : Theme.cream), lineWidth: 7)
            ctx.stroke(loop, with: .color(.black.opacity(0.18)), lineWidth: 1)
        case .purl:
            let bump = Path(roundedRect: CGRect(x: p.x - 22, y: p.y - 13, width: 44, height: 26), cornerRadius: 13)
            ctx.fill(bump, with: .color(dim ? Theme.pine.opacity(0.4) : Theme.pine))
            ctx.stroke(bump, with: .color(Theme.cream.opacity(0.8)), style: StrokeStyle(lineWidth: 2, dash: [3, 3]))
            // 長押しの印：中の横棒
            ctx.fill(Path(roundedRect: CGRect(x: p.x - 12, y: p.y - 2.5, width: 24, height: 5), cornerRadius: 2.5), with: .color(Theme.cream))
        case .swap:
            var d = Path()
            d.move(to: CGPoint(x: p.x, y: p.y - 22))
            d.addLine(to: CGPoint(x: p.x + 17, y: p.y))
            d.addLine(to: CGPoint(x: p.x, y: p.y + 22))
            d.addLine(to: CGPoint(x: p.x - 17, y: p.y))
            d.closeSubpath()
            ctx.fill(d, with: .color(dim ? Theme.gold.opacity(0.4) : Theme.gold))
            ctx.stroke(d, with: .color(Theme.night.opacity(0.4)), lineWidth: 1.5)
            // スワイプの矢印
            var a = Path()
            a.move(to: CGPoint(x: p.x - 6, y: p.y + 3))
            a.addLine(to: CGPoint(x: p.x, y: p.y - 5))
            a.addLine(to: CGPoint(x: p.x + 6, y: p.y + 3))
            ctx.stroke(a, with: .color(Theme.night), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
        }
    }
}
