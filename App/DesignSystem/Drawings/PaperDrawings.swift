import SwiftUI

/// The objects at the top of tools that have no Studio tile: papers, a key, a box and a cover.
extension ToolDrawing {
    // MARK: Signing

    /// One certificate, held up to the profiles it might be in.
    static func preflight(_ pen: FoldPen) {
        let ink = pen.ink, w: CGFloat = 58, h: CGFloat = 78, seat = CGPoint(x: 35, y: 53), front: CGFloat = 16, held: CGFloat = 54
        let paper = Path.soft(0, 0, w, h, 6 * ink.corner)
        pen.sheet(paper, depth: 1.6, fill: ink.cardBack, edge: ink.cardEdge)
        pen.sheet(paper, z: front, depth: 1.6, fill: ink.card, edge: ink.cardEdge) { g in
            g.fill(.soft(8, 9, 28, 5, 2), ink.cardInk)
            g.fill(.pill(8, 20, 42, 3.6), ink.rule); g.fill(.pill(8, 28, 33, 3.6), ink.rule)
            g.stroke(rosette(seat, 15), with: .color(ink.unknown), style: StrokeStyle(lineWidth: 1.4, dash: [3.6, 3]))
        }
        for x in [seat.x - 16, seat.x + 16] { pen.guide(x, seat.y, from: front, to: held) }
        pen.sheet(rosette(seat, 15), z: held, depth: 4, fill: ink.sheet, edge: ink.sheetEdge) { g in
            g.stroke(.ring(seat.x, seat.y, 8.4), with: .color(ink.sheetInk), lineWidth: 2.6)
        }
    }

    /// A team's key, and the profile it will make.
    static func team(_ pen: FoldPen) {
        let ink = pen.ink
        pen.sheet(.soft(0, 0, 58, 78, 6 * ink.corner), depth: 1.6, fill: ink.body, edge: ink.bodyEdge)
        pen.ghost(.soft(0, 0, 58, 78, 6 * ink.corner), z: 24)
        pen.sheet(key, x: -6, y: 24, z: 52, depth: 5, fill: ink.sheet, edge: ink.sheetEdge, eoFill: true)
    }
    private static let key: Path = {
        let r: CGFloat = 16, half: CGFloat = 4.4, top = r - half, low = r + half
        var p = Path()
        p.addArc(center: CGPoint(x: r, y: r), radius: r, startAngle: .radians(Double(asin(half / r))), endAngle: .radians(2 * .pi - Double(asin(half / r))), clockwise: false)
        for (x, y) in [(CGFloat(69), top), (73, r), (69, low), (66, low), (66, low + 7), (60, low + 7), (60, low), (54, low), (54, low + 10), (48, low + 10), (48, low)] {
            p.addLine(to: CGPoint(x: x, y: y))
        }
        p.closeSubpath()
        p.addPath(.ring(12, r, 5.4))
        return p
    }()

    /// A build in its box, and the signature it doesn't have yet.
    static func builds(_ pen: FoldPen) {
        let ink = pen.ink, a: CGFloat = 56, tall: CGFloat = 50, tape: CGFloat = 13
        func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> Path { Path(CGRect(x: x, y: y, width: w, height: h)) }
        pen.g.fill(rect(0, 0, a, tall).applying(Fold.side()), ink.rule)
        pen.g.fill(rect(0, 0, a, tall).applying(Fold.face(z: a)), ink.card)
        pen.g.fill(rect(0, 0, a, a).applying(Fold.flat()), ink.cardBack)
        pen.g.fill(rect((a - tape) / 2, 0, tape, a).applying(Fold.flat()), ink.sheet)
        pen.g.fill(rect((a - tape) / 2, 0, tape, 13).applying(Fold.face(z: a)), ink.sheetEdge)
        for edge in [[Fold.point(0, 0, a), Fold.point(a, 0, a)], [Fold.point(0, 0, 0), Fold.point(0, 0, a)], [Fold.point(0, 0, a), Fold.point(0, tall, a)]] {
            pen.g.stroke(.polyline(edge), with: .color(ink.cardEdge), lineWidth: 0.9)
        }
        pen.ghost(.soft(0, 0, 36, 36, 9 * ink.corner), x: 3, y: 9, z: a + 24)
    }

    // MARK: Presets

    /// A set of switches, written to a file.
    static func presets(_ pen: FoldPen) {
        let ink = pen.ink, w: CGFloat = 62, h: CGFloat = 76
        pen.sheet(.soft(0, 0, w, h, 9 * ink.corner), depth: 2, fill: ink.body, edge: ink.bodyEdge)
        pen.sheet(document(w, h), z: 38, depth: 2, fill: ink.known, edge: ink.knownEdge) { g in
            dogEar(g, w, ink.knownEdge)
            switches(g, [true, false], top: 27, label: ink.print, on: ink.chip, off: ink.knownRest, knob: ink.chipInk)
        }
    }

    /// A preset with two switches on, and a copy with them off.
    static func copied(_ pen: FoldPen) {
        let ink = pen.ink, w: CGFloat = 62, h: CGFloat = 76
        pen.sheet(document(w, h), depth: 2, fill: ink.card, edge: ink.cardEdge) { g in
            dogEar(g, w, ink.cardEdge)
            switches(g, [true, true], top: 27, label: ink.cardInk, on: ink.cardInk, off: ink.rule, knob: ink.card)
        }
        pen.sheet(document(w, h), z: 44, depth: 2, fill: ink.known, edge: ink.knownEdge) { g in
            dogEar(g, w, ink.knownEdge)
            switches(g, [false, false], top: 27, label: ink.print, on: ink.chip, off: ink.knownRest, knob: ink.chipInk)
        }
    }

    // MARK: Lab

    /// An app that came apart, and what it wrote down.
    static func crash(_ pen: FoldPen) {
        let ink = pen.ink, a: CGFloat = 62, r = 17 * ink.corner
        /// The part of the tile on one side of the crack.
        func half(_ side: CGFloat) -> Path {
            var p = Path()
            p.move(to: CGPoint(x: abs(side - r), y: 0))
            for (x, y) in [(CGFloat(38), CGFloat(0)), (29, 17), (39, 27), (26, 44), (33, a)] { p.addLine(to: CGPoint(x: x, y: y)) }
            p.addLine(to: CGPoint(x: abs(side - r), y: a)); p.addQuadCurve(to: CGPoint(x: side, y: a - r), control: CGPoint(x: side, y: a))
            p.addLine(to: CGPoint(x: side, y: r)); p.addQuadCurve(to: CGPoint(x: abs(side - r), y: 0), control: CGPoint(x: side, y: 0))
            p.closeSubpath()
            return p
        }
        pen.sheet(half(0), depth: 3, fill: ink.body, edge: ink.bodyEdge)
        pen.sheet(half(a), x: 7, y: 5, depth: 3, fill: ink.body, edge: ink.bodyEdge)
        pen.sheet(.soft(0, 0, 54, 66, 6 * ink.corner), x: 2, y: 16, z: 36, depth: 1.6, fill: ink.card, edge: ink.cardEdge) { g in
            g.fill(.soft(8, 9, 26, 5, 2), ink.cardInk)
            for (y, end) in [(CGFloat(26), CGFloat(46)), (38, 28), (50, 46)] {
                g.stroke(.polyline([CGPoint(x: 8, y: y), CGPoint(x: end, y: y)]), with: .color(end < 40 ? ink.cardInk : ink.rule), style: StrokeStyle(lineWidth: 3.4, lineCap: .round))
            }
            g.fill(.ring(30, 38, 4.6), ink.cardInk)
        }
    }

    /// Today's checks in front of the last ones.
    static func bench(_ pen: FoldPen) {
        let ink = pen.ink, w: CGFloat = 66, h: CGFloat = 74, outline = Path.soft(0, 0, w, h, 9 * ink.corner)
        pen.sheet(outline, depth: 2, fill: ink.body, edge: ink.bodyEdge)
        pen.sheet(outline, z: 38, depth: 2, fill: ink.known, edge: ink.knownEdge) { g in
            for (i, length) in [CGFloat(30), 22, 26].enumerated() {
                let y = 11 + CGFloat(i) * 19
                if i < 2 {
                    g.fill(.soft(9, y, 14, 14, 4.4 * ink.corner), ink.chip)
                    g.stroke(.polyline([CGPoint(x: 12.4, y: y + 7.3), CGPoint(x: 15.2, y: y + 10), CGPoint(x: 19.8, y: y + 4.4)]),
                             with: .color(ink.chipInk), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                } else {
                    g.stroke(.soft(9.8, y + 0.8, 12.4, 12.4, 3.8 * ink.corner), with: .color(ink.chip), lineWidth: 1.6)
                }
                g.fill(.pill(29, y + 4.8, length, 4.4), i < 2 ? ink.chip : ink.knownFill)
            }
        }
    }

    /// Receipts, newest in front, each with the stub that undoes it.
    static func receipts(_ pen: FoldPen) {
        let ink = pen.ink, w: CGFloat = 52, h: CGFloat = 86, tear: CGFloat = 58
        for (i, z) in [CGFloat(0), 19, 38].enumerated() {
            let tone = [(ink.body, ink.bodyEdge), (ink.sheet, ink.sheetEdge), (ink.card, ink.cardEdge)][i]
            pen.sheet(slip(width: w, height: h, teeth: 8, bite: 3.2), z: z, depth: 1.4, fill: tone.0, edge: tone.1) { g in
                guard i == 2 else { return }
                g.fill(.soft(8, 10, 24, 5, 2), ink.cardInk)
                for (y, length) in [(CGFloat(23), CGFloat(36)), (32, 28), (41, 33)] { g.fill(.pill(8, y, length, 3.6), ink.rule) }
                g.stroke(.polyline([CGPoint(x: 0, y: tear), CGPoint(x: w, y: tear)]), with: .color(ink.unknown), style: StrokeStyle(lineWidth: 1.2, dash: [3, 2.6]))
                var back = Path()
                back.addArc(center: CGPoint(x: 27, y: 70), radius: 6.4, startAngle: .degrees(-150), endAngle: .degrees(120), clockwise: false)
                g.stroke(back, with: .color(ink.cardInk), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
                g.fill(Path(softPolygon: [CGPoint(x: 17.6, y: 69.6), CGPoint(x: 19.6, y: 61.8), CGPoint(x: 25.2, y: 67.4)], radius: 0.8), ink.cardInk)
            }
        }
    }

    // MARK: Privacy

    /// Assay's screen and what covers it. The cover is only solid while the lock is on.
    static func cover(_ pen: FoldPen, shut: Bool) {
        let ink = pen.ink, w: CGFloat = 54, h: CGFloat = 88, outline = Path.soft(0, 0, w, h, 10 * ink.corner)
        pen.sheet(outline, depth: 5, fill: ink.known, edge: ink.bodyEdge) { g in
            g.fill(.soft(7, 9, 30, 5, 2), ink.chip)
            g.fill(.soft(7, 20, 40, 26, 5 * ink.corner), ink.chip)
            g.fill(.pill(7, 54, 40, 6), ink.knownFill); g.fill(.pill(7, 66, 26, 6), ink.knownRest)
        }
        let hole = { (g: GraphicsContext, colour: Color) in
            g.fill(.ring(w / 2, h / 2 - 4, 7.4), colour)
            g.fill(Path(softPolygon: [CGPoint(x: w / 2 - 3, y: h / 2), CGPoint(x: w / 2 + 3, y: h / 2), CGPoint(x: w / 2 + 5.6, y: h / 2 + 15), CGPoint(x: w / 2 - 5.6, y: h / 2 + 15)], radius: 1.6), colour)
        }
        if shut {
            pen.sheet(outline, z: 40, depth: 4, fill: ink.body, edge: ink.bodyEdge) { hole($0, ink.ground) }
        } else {
            pen.ghost(outline, z: 46)
        }
    }

    // MARK: Mac

    /// The folder a Mac keeps.
    static func folder(_ pen: FoldPen) {
        let ink = pen.ink, w: CGFloat = 78, h: CGFloat = 58, r = 6 * max(ink.corner, 0.3)
        let back = Path(softPolygon: [CGPoint(x: 0, y: -9), CGPoint(x: 27, y: -9), CGPoint(x: 34, y: 0), CGPoint(x: w, y: 0), CGPoint(x: w, y: h), CGPoint(x: 0, y: h)], radius: r)
        pen.sheet(back, depth: 2, fill: ink.body, edge: ink.bodyEdge)
        pen.sheet(slip(width: 50, height: 58, teeth: 8, bite: 3), x: 14, y: -10, z: 12, depth: 1.2, fill: ink.card, edge: ink.cardEdge) { g in
            g.fill(.soft(8, 10, 22, 5, 2), ink.cardInk)
            for (y, length) in [(CGFloat(21), CGFloat(34)), (29, 26)] { g.fill(.pill(8, y, length, 3.6), ink.rule) }
        }
        pen.sheet(.soft(0, 0, w, h - 12, r), y: 12, z: 30, depth: 2.4, fill: ink.known, edge: ink.knownEdge) { g in
            g.fill(.pill(9, 30, 30, 5), ink.chip)
        }
    }

    // MARK: Parts

    /// A page with its corner turned down.
    static func document(_ w: CGFloat, _ h: CGFloat, ear: CGFloat = 16) -> Path {
        var p = Path()
        p.addLines([CGPoint(x: 0, y: 4), CGPoint(x: 4, y: 0), CGPoint(x: w - ear, y: 0), CGPoint(x: w, y: ear), CGPoint(x: w, y: h), CGPoint(x: 0, y: h)])
        p.closeSubpath()
        return p
    }
    static func dogEar(_ g: GraphicsContext, _ w: CGFloat, _ colour: Color, ear: CGFloat = 16) {
        var p = Path()
        p.addLines([CGPoint(x: w - ear, y: 0), CGPoint(x: w, y: ear), CGPoint(x: w - ear, y: ear)]); p.closeSubpath()
        g.fill(p, colour)
    }
    /// Rows of a label and its switch.
    private static func switches(_ g: GraphicsContext, _ states: [Bool], top: CGFloat, label: Color, on: Color, off: Color, knob: Color) {
        for (i, state) in states.enumerated() {
            let y = top + CGFloat(i) * 24
            g.fill(.pill(8, y + 3.4, 20, 5), label)
            g.fill(.pill(34, y, 20, 12), state ? on : off)
            g.fill(.pill(state ? 43.7 : 35.7, y + 1.7, 8.6, 8.6), state ? knob : on)
        }
    }
    /// A certificate's round seal.
    private static func rosette(_ centre: CGPoint, _ radius: CGFloat) -> Path {
        let points = 12, step = 2 * CGFloat.pi / CGFloat(points)
        func at(_ angle: CGFloat, _ r: CGFloat) -> CGPoint { CGPoint(x: centre.x + cos(angle) * r, y: centre.y + sin(angle) * r) }
        var p = Path()
        p.move(to: at(0, radius))
        for i in 0..<points { p.addQuadCurve(to: at(CGFloat(i + 1) * step, radius), control: at((CGFloat(i) + 0.5) * step, radius * 1.24)) }
        p.closeSubpath()
        return p
    }
}
