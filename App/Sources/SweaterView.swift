import SwiftUI

/// セーターの身ごろ（自作の Canvas）。表目は V の字の 2 本の足、裏目は横のこぶ、目が飛ぶと穴と垂れた糸。
/// まだ編んでいない目は点線の下書き。編み棒は、いま編んでいる段の上に渡る
struct SweaterView: View {
    let stitches: [Stitch]
    /// 目ごとの判定（まだなら nil）。stitches より短くてよい
    let results: [Judgment?]
    let palette: YarnPalette
    /// 編み棒を描く（遊んでいる間）
    var showNeedle = false
    /// ほつれ（0…1）。上の段からほどけて落ちる
    var loosen: Double = 0

    var rows: Int { max(1, stitches.count / Rules.width) }

    var body: some View {
        Canvas { ctx, size in
            draw(&ctx, size: size)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(accessibilityText))
    }

    private var knittedCount: Int { results.prefix(stitches.count).filter { $0 != nil && $0 != .hole }.count }
    private var holeCount: Int { results.filter { $0 == .hole }.count }

    private var accessibilityText: String {
        String(localized: "セーター：\(knittedCount) 目、穴 \(holeCount)")
    }

    private func draw(_ ctx: inout GraphicsContext, size: CGSize) {
        let sleeve = 3.0
        let neck = 1.4
        let s = min(size.width / (CGFloat(Rules.width) + 2 * sleeve), size.height / (CGFloat(rows) + neck + 0.4))
        let bodyW = s * CGFloat(Rules.width)
        let bodyH = s * CGFloat(rows)
        let x0 = (size.width - bodyW) / 2
        let y0 = (size.height - bodyH - neck * s) / 2 + neck * s
        let body = CGRect(x: x0, y: y0, width: bodyW, height: bodyH)
        let main = palette.main

        // 袖と肩（編み上がりの形の下書き。ゴム編みの袖口）
        for side in [-1.0, 1.0] {
            var p = Path()
            let shoulderX = side < 0 ? body.minX : body.maxX
            let outX = shoulderX + CGFloat(side) * s * sleeve
            p.move(to: CGPoint(x: shoulderX, y: body.minY))
            p.addLine(to: CGPoint(x: outX - CGFloat(side) * s * 0.4, y: body.minY + s * 0.8))
            p.addLine(to: CGPoint(x: outX, y: body.minY + bodyH * 0.78))
            p.addLine(to: CGPoint(x: outX - CGFloat(side) * s * 1.6, y: body.minY + bodyH * 0.8))
            p.addLine(to: CGPoint(x: shoulderX, y: body.minY + s * 2.4))
            p.closeSubpath()
            ctx.fill(p, with: .color(main.opacity(0.5)))
            ctx.stroke(p, with: .color(Theme.cream.opacity(0.25)), style: StrokeStyle(lineWidth: 1.2, dash: [3, 4]))
            // 袖口の筋
            for k in 0..<3 {
                let y = body.minY + bodyH * 0.78 - CGFloat(k) * s * 0.35
                var cuff = Path()
                cuff.move(to: CGPoint(x: outX - CGFloat(side) * s * 0.1, y: y))
                cuff.addLine(to: CGPoint(x: outX - CGFloat(side) * s * 1.5, y: y + s * 0.02))
                ctx.stroke(cuff, with: .color(.black.opacity(0.18)), lineWidth: 1.4)
            }
        }

        // 身ごろの下書き
        let outline = Path(roundedRect: body.insetBy(dx: -s * 0.12, dy: -s * 0.12), cornerRadius: s * 0.4)
        ctx.fill(outline, with: .color(main.opacity(0.22)))
        ctx.stroke(outline, with: .color(Theme.cream.opacity(0.3)), style: StrokeStyle(lineWidth: 1.2, dash: [3, 4]))

        // 襟（丸首。身ごろの上にのぞくゴム編みの輪と、首の開き）
        let collar = CGRect(x: body.midX - s * 2.6, y: body.minY - s * 0.95, width: s * 5.2, height: s * 1.9)
        ctx.fill(Path(ellipseIn: collar), with: .color(main.opacity(0.85)))
        for k in 0..<9 {
            let x = collar.minX + collar.width * CGFloat(k + 1) / 10
            var rib = Path()
            rib.move(to: CGPoint(x: x, y: collar.minY + s * 0.12))
            rib.addLine(to: CGPoint(x: x, y: collar.minY + s * 0.5))
            ctx.stroke(rib, with: .color(.black.opacity(0.2)), lineWidth: max(0.6, s * 0.06))
        }
        ctx.fill(Path(ellipseIn: collar.insetBy(dx: s * 0.6, dy: s * 0.45)), with: .color(Theme.night.opacity(0.85)))

        // 目
        var lastRow = -1
        for (i, st) in stitches.enumerated() {
            let r: Judgment? = i < results.count ? results[i] : nil
            let cell = CGRect(x: body.minX + CGFloat(st.column) * s,
                              y: body.maxY - CGFloat(st.row + 1) * s,
                              width: s, height: s)
            guard let r else {
                // 下書き：これから編む模様を淡い点で見せる（差し色は大きく）
                let dot = st.contrast ? s * 0.16 : s * 0.07
                ctx.fill(Path(ellipseIn: CGRect(x: cell.midX - dot, y: cell.midY - dot, width: dot * 2, height: dot * 2)),
                         with: .color(st.contrast ? palette.contrast.opacity(0.45) : Theme.cream.opacity(0.18)))
                continue
            }
            lastRow = max(lastRow, st.row)
            let fall = loosen > 0 ? loosen * Double(st.row + 1) / Double(rows) : 0
            var c = ctx
            if fall > 0 {
                c.translateBy(x: 0, y: CGFloat(fall) * s * 3)
                c.opacity = max(0, 1 - fall * 1.4)
            }
            let color = st.contrast ? palette.contrast : main
            switch r {
            case .hole:
                c.fill(Path(ellipseIn: cell.insetBy(dx: s * 0.18, dy: s * 0.2)), with: .color(Theme.night.opacity(0.9)))
                var tail = Path()
                tail.move(to: CGPoint(x: cell.midX, y: cell.midY))
                tail.addQuadCurve(to: CGPoint(x: cell.midX + s * 0.25, y: cell.maxY + s * 0.35),
                                  control: CGPoint(x: cell.midX - s * 0.35, y: cell.maxY))
                c.stroke(tail, with: .color(color.opacity(0.9)), style: StrokeStyle(lineWidth: max(1, s * 0.12), lineCap: .round))
            case .perfect, .good:
                if st.kind == .purl {
                    let bump = Path(roundedRect: CGRect(x: cell.minX + s * 0.08, y: cell.midY - s * 0.2, width: s * 0.84, height: s * 0.42), cornerRadius: s * 0.21)
                    c.fill(bump, with: .color(color))
                    c.stroke(bump, with: .color(.black.opacity(0.22)), lineWidth: max(0.6, s * 0.05))
                } else {
                    let tilt = r == .good ? 34.0 : 26.0
                    for side in [-1.0, 1.0] {
                        var leg = c
                        leg.translateBy(x: cell.midX + CGFloat(side) * s * 0.19, y: cell.midY)
                        leg.rotate(by: .degrees(-side * tilt))
                        let e = Path(ellipseIn: CGRect(x: -s * 0.19, y: -s * 0.47, width: s * 0.38, height: s * 0.94))
                        leg.fill(e, with: .color(color))
                        leg.stroke(e, with: .color(.black.opacity(0.2)), lineWidth: max(0.6, s * 0.05))
                        // 毛羽
                        leg.stroke(Path(CGRect(x: -s * 0.02, y: -s * 0.3, width: s * 0.04, height: s * 0.55)), with: .color(.white.opacity(0.14)), lineWidth: max(0.5, s * 0.03))
                    }
                }
            }
        }

        // 編み棒（いま編んでいる段の上）
        if showNeedle && loosen == 0 {
            let row = max(lastRow + 1, 0)
            let y = body.maxY - CGFloat(min(row, rows)) * s - s * 0.15
            let needle = Path(roundedRect: CGRect(x: body.minX - s * 1.6, y: y - s * 0.12, width: bodyW + s * 3.2, height: s * 0.24), cornerRadius: s * 0.12)
            ctx.fill(needle, with: .linearGradient(Gradient(colors: [Theme.wood, Theme.woodDark]),
                                                   startPoint: CGPoint(x: 0, y: y - s * 0.12), endPoint: CGPoint(x: 0, y: y + s * 0.12)))
            ctx.fill(Path(ellipseIn: CGRect(x: body.maxX + s * 1.4, y: y - s * 0.3, width: s * 0.6, height: s * 0.6)), with: .color(Theme.woodDark))
        }
    }
}

extension Sweater {
    /// 保存した模様から、目ごとの判定
    var results: [Judgment?] { pattern.map { Judgment(code: $0) } }
}
