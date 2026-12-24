import SwiftUI

/// The object on each Studio tile: what the tool works on, standing in the Fold's projection.
enum ToolDrawing {
    enum Subject: Hashable {
        case canvas, gild, cards, alchemy, signet, bluetooth, network, mac, vault, phone, sample
        case preflight, team, builds, presets, copied, folder, crash, bench, receipts, open, covered
    }

    /// Size of the drawing in its own units.
    static func size(_ subject: Subject) -> CGSize {
        switch subject {
        case .canvas: CGSize(width: 88, height: 142)
        case .gild: CGSize(width: 96, height: 130)
        case .cards: CGSize(width: 114, height: 125)
        case .alchemy: CGSize(width: 108, height: 140)
        case .signet: CGSize(width: 84, height: 120)
        case .bluetooth, .network: CGSize(width: 106, height: 134)
        case .mac: CGSize(width: 204, height: 142)
        case .vault: CGSize(width: 88, height: 124)
        case .phone, .sample: CGSize(width: 104, height: 158)
        case .preflight: CGSize(width: 104, height: 128)
        case .team: CGSize(width: 116, height: 128)
        case .builds: CGSize(width: 110, height: 134)
        case .presets: CGSize(width: 94, height: 132)
        case .copied: CGSize(width: 98, height: 134)
        case .crash: CGSize(width: 90, height: 134)
        case .folder: CGSize(width: 100, height: 126)
        case .bench: CGSize(width: 98, height: 132)
        case .receipts: CGSize(width: 84, height: 136)
        case .open, .covered: CGSize(width: 94, height: 146)
        }
    }

    static func draw(_ subject: Subject, _ context: GraphicsContext, ink: ArtInk) {
        var pen = FoldPen(context, ink)
        switch subject {
        case .canvas: pen.g.translateBy(x: 2, y: 28); canvas(pen)
        case .gild: pen.g.translateBy(x: 3, y: 34); gild(pen)
        case .cards: pen.g.translateBy(x: 2, y: 48); cards(pen)
        case .alchemy: pen.g.translateBy(x: 3, y: 41); alchemy(pen)
        case .signet: pen.g.translateBy(x: 3, y: 33); signet(pen)
        case .bluetooth: pen.g.translateBy(x: 3, y: 41); signals(pen)
        case .network: pen.g.translateBy(x: 3, y: 41); addresses(pen)
        case .mac: pen.g.translateBy(x: 4, y: 104); mac(pen)
        case .vault: pen.g.translateBy(x: 3, y: 31); vault(pen)
        case .phone: pen.g.translateBy(x: 8, y: 34); phone(pen, real: true)
        case .sample: pen.g.translateBy(x: 8, y: 34); phone(pen, real: false)
        case .preflight: pen.g.translateBy(x: 3, y: 31); preflight(pen)
        case .team: pen.g.translateBy(x: 3, y: 31); team(pen)
        case .builds: pen.g.translateBy(x: 3, y: 31); builds(pen)
        case .presets: pen.g.translateBy(x: 4, y: 33); presets(pen)
        case .copied: pen.g.translateBy(x: 4, y: 33); copied(pen)
        case .folder: pen.g.translateBy(x: 4, y: 50); folder(pen)
        case .crash: pen.g.translateBy(x: 4, y: 33); crash(pen)
        case .bench: pen.g.translateBy(x: 4, y: 35); bench(pen)
        case .receipts: pen.g.translateBy(x: 3, y: 28); receipts(pen)
        case .open: pen.g.translateBy(x: 6, y: 30); cover(pen, shut: false)
        case .covered: pen.g.translateBy(x: 6, y: 30); cover(pen, shut: true)
        }
    }

    // MARK: Studio

    /// Two wallpaper layers, pulled apart.
    private static func canvas(_ pen: FoldPen) {
        let w: CGFloat = 50, h: CGFloat = 88, outline = Path.soft(0, 0, w, h, 5.5 * max(pen.ink.corner, 0.5))
        pen.sheet(outline, depth: 2, fill: Color(hex: 0x6FCBB0), edge: Color(hex: 0x1D4A62)) { contours($0, outline, w, h, sky: Color(hex: 0x6FCBB0), land: Color(hex: 0x2C6482)) }
        pen.guide(w - 2, 2, from: 0, to: 44); pen.guide(2, h - 2, from: 0, to: 44)
        pen.sheet(outline, z: 44, depth: 2, fill: Color(hex: 0xF2AC7C), edge: Color(hex: 0x46305F)) { contours($0, outline, w, h, sky: Color(hex: 0xF2AC7C), land: Color(hex: 0x6A478A)) }
    }
    /// The hills and contour lines in Assay's own sample wallpaper.
    static func contours(_ context: GraphicsContext, _ outline: Path, _ w: CGFloat, _ h: CGFloat, sky: Color, land: Color) {
        var g = context
        g.clip(to: outline)
        g.fill(outline, sky)
        func ridge(_ i: Int) -> Path {
            let n = CGFloat(i), left = (62 + n * 32.6) / 640 * h, right = (143 + n * 8.6) / 640 * h, peak = (30 + n * 20) / 640 * h
            var p = Path()
            p.move(to: CGPoint(x: 0, y: left))
            p.addQuadCurve(to: CGPoint(x: w, y: right), control: CGPoint(x: (76 + n * 30) / 360 * w, y: 2 * peak - (left + right) / 2))
            return p
        }
        var ground = ridge(8)
        ground.addLine(to: CGPoint(x: w, y: h)); ground.addLine(to: CGPoint(x: 0, y: h)); ground.closeSubpath()
        g.fill(ground, land)
        for i in 0..<9 { g.stroke(ridge(i), with: .color(.white.opacity(0.75)), lineWidth: 0.8) }
    }

    /// Three presets, the front one open with two switches.
    private static func gild(_ pen: FoldPen) {
        let ink = pen.ink, w: CGFloat = 64, h: CGFloat = 74, outline = Path.soft(0, 0, w, h, 9 * ink.corner)
        pen.sheet(outline, depth: 2, fill: ink.body, edge: ink.bodyEdge)
        pen.sheet(outline, z: 20, depth: 2, fill: ink.sheet, edge: ink.sheetEdge)
        pen.sheet(outline, z: 40, depth: 2, fill: ink.known, edge: ink.knownEdge) { g in
            for (y, on) in [(CGFloat(17), true), (41, false)] {
                g.fill(.soft(8, y + 3, 20, 5.5, 2 * ink.corner), ink.print)
                g.fill(.soft(36, y, 20, 12, 6 * ink.corner), on ? ink.chip : ink.knownRest)
                let knob: CGFloat = on ? 45.7 : 37.7
                g.fill(.soft(knob, y + 1.7, 8.6, 8.6, 4.3 * ink.corner), on ? ink.chipInk : ink.chip)
            }
        }
    }

    /// The three starter card faces.
    private static func cards(_ pen: FoldPen) {
        let w: CGFloat = 92, h: CGFloat = 57.5, outline = Path.soft(0, 0, w, h, 6 * max(pen.ink.corner, 0.5))
        for (i, tones) in [(0x9C463D, 0x6B2D27), (0x176564, 0x0E4544), (0x634399, 0x432C6B)].enumerated() {
            pen.sheet(outline, z: CGFloat(i) * 17, depth: 1.4, fill: Color(hex: UInt32(tones.0)), edge: Color(hex: UInt32(tones.1))) { context in
                var g = context
                g.clip(to: outline)
                for line in 0..<13 {
                    let k = CGFloat(line) / 12
                    var p = Path()
                    p.move(to: CGPoint(x: w * (0.05 + k * 0.8), y: 0))
                    p.addQuadCurve(to: CGPoint(x: w * 1.08, y: h * (0.26 + k * 0.7)), control: CGPoint(x: w * (0.88 - k * 0.24), y: h * (0.06 + k * 0.56)))
                    g.stroke(p, with: .color(.white.opacity(0.36)), lineWidth: 0.8)
                }
                if i == 2 {
                    g.write("Field Notes", 9.4, .semibold, .white, at: CGPoint(x: 7, y: h - 17), anchor: .leading, tracking: -0.2)
                    g.fill(.soft(7, h - 9.5, 34, 2.6, 1.3), .white.opacity(0.8))
                }
            }
        }
    }

    /// A question, and the space its answer will take.
    private static func alchemy(_ pen: FoldPen) {
        let ink = pen.ink, w: CGFloat = 78, h: CGFloat = 50, r = 13 * ink.corner
        func bubble(tail left: Bool) -> Path {
            UnevenRoundedRectangle(topLeadingRadius: r, bottomLeadingRadius: left ? 3 : r, bottomTrailingRadius: left ? r : 3, topTrailingRadius: r, style: .continuous)
                .path(in: CGRect(x: 0, y: 0, width: w, height: h))
        }
        pen.sheet(bubble(tail: true), depth: 2, fill: ink.body, edge: ink.bodyEdge) { g in
            g.write("?", 27, .bold, ink.ground, at: CGPoint(x: 20, y: h / 2))
            g.fill(.pill(34, 17, 33, 5), ink.ground.opacity(0.9))
            g.fill(.pill(34, 28, 21, 5), ink.ground.opacity(0.6))
        }
        pen.ghost(bubble(tail: false), y: 26, z: 40)
    }

    /// A build, and the paper it was signed with.
    private static func signet(_ pen: FoldPen) {
        let ink = pen.ink, w: CGFloat = 62, h: CGFloat = 78, s: CGFloat = 46
        pen.sheet(.soft(0, 0, w, h, 7 * ink.corner), depth: 2, fill: ink.card, edge: ink.cardEdge) { g in
            g.fill(.soft(9, 10, 30, 5, 2), ink.cardInk)
            g.fill(.soft(9, 21, 44, 3.6, 1.8), ink.rule)
            g.fill(.soft(9, 29, 36, 3.6, 1.8), ink.rule)
        }
        pen.sheet(.soft(0, 0, s, s, 11 * ink.corner), x: 9, y: 25, z: 34, depth: 7, fill: ink.sheet, edge: ink.sheetEdge) { g in
            var seal = Path()
            seal.move(to: CGPoint(x: 14, y: 23.5)); seal.addLine(to: CGPoint(x: 20.5, y: 30)); seal.addLine(to: CGPoint(x: 32.5, y: 16.5))
            g.stroke(seal, with: .color(ink.sheetInk), style: StrokeStyle(lineWidth: 4.4, lineCap: .round, lineJoin: .round))
        }
    }

    // MARK: Lab and backup

    /// Things nearby, by how strongly they are heard.
    private static func signals(_ pen: FoldPen) {
        let ink = pen.ink, w: CGFloat = 80, h: CGFloat = 60
        pen.sheet(.soft(0, 0, w, h, 11 * ink.corner), depth: 2, fill: ink.body, edge: ink.bodyEdge)
        pen.sheet(.soft(0, 0, w, h, 11 * ink.corner), y: 12, z: 36, depth: 2, fill: ink.known, edge: ink.knownEdge) { g in
            for (i, share) in [CGFloat(1), 0.72, 0.4].enumerated() {
                let y = 12 + CGFloat(i) * 14
                g.fill(.pill(10, y, 60, 7), ink.knownRest)
                g.fill(.pill(10, y, 60 * share, 7), ink.chip)
            }
        }
    }
    /// A name, a route and an address.
    private static func addresses(_ pen: FoldPen) {
        let ink = pen.ink, w: CGFloat = 80, h: CGFloat = 60
        pen.sheet(.soft(0, 0, w, h, 11 * ink.corner), depth: 2, fill: ink.body, edge: ink.bodyEdge)
        pen.sheet(.soft(0, 0, w, h, 11 * ink.corner), y: 12, z: 36, depth: 2, fill: ink.known, edge: ink.knownEdge) { g in
            let stops = [CGPoint(x: 14, y: 40), CGPoint(x: 31, y: 20), CGPoint(x: 49, y: 38), CGPoint(x: 66, y: 18)]
            g.stroke(.polyline(stops), with: .color(ink.chip), style: StrokeStyle(lineWidth: 2.2, lineJoin: .round))
            for (i, stop) in stops.enumerated() { g.fill(.ring(stop.x, stop.y, i == 3 ? 6.5 : 4.5), ink.chip) }
            g.fill(.ring(66, 18, 2.6), ink.chipInk)
        }
    }
    /// The Mac, a cable, and this iPhone lying beside it.
    private static func mac(_ pen: FoldPen) {
        let ink = pen.ink, w: CGFloat = 92, h: CGFloat = 58
        pen.sheet(.soft(0, 0, w, h, 6 * ink.corner), y: -h, z: 1, depth: 3, fill: ink.body, edge: ink.bodyEdge) { g in
            g.fill(.soft(4, 4, w - 8, h - 8, 2.5), ink.known)
            var paper = g
            paper.translateBy(x: 35, y: 11)
            let receipt = slip(width: 22, height: 34, teeth: 5, bite: 2)
            paper.fill(receipt, ink.card); paper.stroke(receipt, with: .color(ink.cardEdge), lineWidth: 0.8)
            paper.fill(.soft(4, 6, 10, 3, 1), ink.cardInk)
            paper.fill(.soft(4, 13, 14, 2.2, 1), ink.rule)
            paper.fill(.soft(4, 18, 11, 2.2, 1), ink.rule)
        }
        let base = Path.soft(0, 0, w, 60, 5 * ink.corner)
        for i in 0..<5 { pen.g.fill(base.applying(Fold.flat(0, CGFloat(5 - i) * 0.8)), ink.bodyEdge) }
        pen.g.fill(base.applying(Fold.flat()), ink.cardBack)
        pen.g.fill(Path.soft(8, 7, w - 16, 25, 2).applying(Fold.flat()), ink.body)
        pen.g.fill(Path.soft(30, 37, 32, 17, 2).applying(Fold.flat()), ink.rule)
        let px = w + 26, phone = Path.soft(0, 0, 66, 32, 7 * ink.corner)
        pen.g.stroke(.polyline([Fold.point(w, 2, 30), Fold.point(px, 2, 30)]), with: .color(ink.ink), lineWidth: 1.8)
        for i in 0..<4 { pen.g.fill(phone.applying(Fold.flat(px, CGFloat(4 - i) * 0.8, z: 14)), ink.bodyEdge) }
        pen.g.fill(phone.applying(Fold.flat(px, 0, z: 14)), ink.body)
        pen.g.fill(Path.soft(2.4, 2.4, 61.2, 27.2, 5 * ink.corner).applying(Fold.flat(px, 0, z: 14)), ink.known)
    }
    /// Three checkpoints of the same file.
    private static func vault(_ pen: FoldPen) {
        let ink = pen.ink, w: CGFloat = 56, h: CGFloat = 70, outline = document(w, h)
        for i in 0..<3 {
            pen.sheet(outline, z: CGFloat(i) * 19, depth: 1.6, fill: i == 2 ? ink.known : i == 1 ? ink.knownFill : ink.body, edge: i == 0 ? ink.bodyEdge : ink.knownEdge) { g in
                guard i == 2 else { return }
                dogEar(g, w, ink.knownEdge)
                for (y, length) in [(CGFloat(28), CGFloat(36)), (37, 28), (46, 32)] { g.fill(.pill(9, y, length, 4), ink.chip) }
            }
        }
    }

    /// This phone and what it told Assay. In Demo there is a reading, but no phone behind it.
    private static func phone(_ pen: FoldPen, real: Bool) {
        let ink = pen.ink, w: CGFloat = 56, h: CGFloat = 104, outline = Path.soft(0, 0, w, h, 11 * ink.corner)
        if real {
            pen.sheet(outline, depth: 6, fill: ink.body, edge: ink.bodyEdge)
            pen.g.fill(Path.soft(2.6, 2.6, w - 5.2, h - 5.2, 8.6 * ink.corner).applying(Fold.face()), ink.tray)
        } else {
            pen.ghost(outline)
        }
        pen.sheet(.soft(0, 0, w - 6, h - 6, 9 * ink.corner), x: 3, y: 3, z: 40, depth: 2.4, fill: ink.known, edge: ink.knownEdge) { g in
            g.fill(.soft(6, 8, 38, 26, 5 * ink.corner), ink.chip)
            g.fill(.pill(6, 42, 38, 6), ink.knownRest); g.fill(.pill(6, 42, 26, 6), ink.knownFill)
            g.fill(.pill(6, 55, 38, 6), ink.knownRest); g.fill(.pill(6, 55, 16, 6), ink.knownFill)
            g.fill(.pill(6, 68, 24, 4), ink.chip)
        }
    }

    /// A strip of receipt paper.
    static func slip(width: CGFloat, height: CGFloat, teeth: Int, bite: CGFloat) -> Path {
        var p = Path()
        p.move(to: .zero); p.addLine(to: CGPoint(x: width, y: 0)); p.addLine(to: CGPoint(x: width, y: height))
        let step = width / CGFloat(teeth)
        for i in 0..<teeth {
            p.addLine(to: CGPoint(x: width - (CGFloat(i) + 0.5) * step, y: height - bite))
            p.addLine(to: CGPoint(x: width - CGFloat(i + 1) * step, y: height))
        }
        p.closeSubpath()
        return p
    }
}
