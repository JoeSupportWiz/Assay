import SwiftUI

// Assay's drawing language, taken from the Fold mark: upright sheets seen at 30 degrees.
//
// One rule runs through every drawing. Solid: Assay read it. Half solid: Assay worked it out.
// Dashed: iOS doesn't say. A part is only drawn when there is a fact behind it.
//
// Object space: x runs along a sheet, y down it and z towards you.

enum Fold {
    /// tan(30°): how far a sheet rises for each point of width on screen.
    static let slope: CGFloat = 0.577_350_269
    private static let c: CGFloat = 0.866_025_404
    private static let s: CGFloat = 0.5

    static func point(_ x: CGFloat, _ y: CGFloat, _ z: CGFloat = 0) -> CGPoint {
        CGPoint(x: c * (x + z), y: y - s * x + s * z)
    }
    /// An upright sheet that faces you.
    static func face(_ x: CGFloat = 0, _ y: CGFloat = 0, z: CGFloat = 0) -> CGAffineTransform {
        let o = point(x, y, z)
        return CGAffineTransform(a: c, b: -s, c: 0, d: 1, tx: o.x, ty: o.y)
    }
    /// The narrow wall that runs away from you.
    static func side(_ x: CGFloat = 0, _ y: CGFloat = 0, z: CGFloat = 0) -> CGAffineTransform {
        let o = point(x, y, z)
        return CGAffineTransform(a: c, b: s, c: 0, d: 1, tx: o.x, ty: o.y)
    }
    /// A table top: x along it, y towards you.
    static func flat(_ x: CGFloat = 0, _ y: CGFloat = 0, z: CGFloat = 0) -> CGAffineTransform {
        let o = point(x, y, z)
        return CGAffineTransform(a: c, b: -s, c: c, d: s, tx: o.x, ty: o.y)
    }
}

extension Path {
    /// A rounded rectangle with iOS's continuous corners.
    static func soft(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, _ radius: CGFloat) -> Path {
        Path(roundedRect: CGRect(x: x, y: y, width: width, height: height), cornerRadius: radius, style: .continuous)
    }
    static func pill(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat) -> Path {
        Path(roundedRect: CGRect(x: x, y: y, width: width, height: height), cornerRadius: min(width, height) / 2, style: .circular)
    }
    static func ring(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
    }
    static func polyline(_ points: [CGPoint]) -> Path { var p = Path(); p.addLines(points); return p }

    /// A closed polygon with softened corners.
    init(softPolygon points: [CGPoint], radius: CGFloat) {
        self.init()
        guard points.count > 2 else { return }
        func step(from a: CGPoint, toward b: CGPoint) -> CGPoint {
            let dx = b.x - a.x, dy = b.y - a.y
            let length = max((dx * dx + dy * dy).squareRoot(), 0.001)
            let k = min(radius, length / 2) / length
            return CGPoint(x: a.x + dx * k, y: a.y + dy * k)
        }
        for i in points.indices {
            let corner = points[i]
            let start = step(from: corner, toward: points[(i + points.count - 1) % points.count])
            if i == points.startIndex { move(to: start) } else { addLine(to: start) }
            addQuadCurve(to: step(from: corner, toward: points[(i + 1) % points.count]), control: corner)
        }
        closeSubpath()
    }

    /// One sheet in screen space. `y` is the top of the right-hand edge and `height` the length of each upright side.
    init(sheetAt x: CGFloat, _ y: CGFloat, width: CGFloat, height: CGFloat, radius: CGFloat = 5) {
        let rise = width * Fold.slope
        self.init(softPolygon: [
            CGPoint(x: x, y: y + rise), CGPoint(x: x + width, y: y),
            CGPoint(x: x + width, y: y + height), CGPoint(x: x, y: y + height + rise)
        ], radius: radius)
    }
}

/// Colours for the drawings. Each theme has a set for its page and one for its featured card.
struct ArtInk {
    // The offset sheet behind an object.
    var sheet = Color(hex: 0xDCD1FF), sheetEdge = Color(hex: 0xA894F0), sheetInk = Color(hex: 0x111113)
    // The phone itself.
    var body = Color(hex: 0x111113), bodyEdge = Color(hex: 0x45454C), tray = Color(hex: 0x1C1C20)
    var button = Color(hex: 0x6A6A73), island = Color.black, glassIsland = Color(hex: 0x111113)
    // What was read.
    var known = Color(hex: 0xC4E6FF), knownEdge = Color(hex: 0x7DB9E8), knownFill = Color(hex: 0x6DBBFF)
    var knownRest = Color(hex: 0xE6F4FF), knownInk = Color(hex: 0x0A2740), chip = Color(hex: 0x0B2E4F), chipInk = Color.white
    /// Anything printed straight onto the read sheet.
    var print = Color(hex: 0x0A2740)
    // What was worked out.
    var inferred = Color(hex: 0xDCD1FF), inferredInk = Color(hex: 0x2B1B73)
    // What iOS doesn't say, and the lines between parts.
    var unknown = Color(hex: 0x6B6B72), leader = Color(hex: 0x9A9AA1), slot = Color(hex: 0x33333A)
    // Paper objects, and the surface everything stands on.
    var card = Color.white, cardInk = Color(hex: 0x111113), cardEdge = Color(hex: 0xCFCDC5), cardBack = Color(hex: 0xEAE8E1), rule = Color(hex: 0xCFCDC5)
    var ink = Color(hex: 0x111113), ground = Color(hex: 0xF3F2EE)
    var corner: CGFloat = 1

    static let light = ArtInk()
    static let dark = ArtInk(
        sheet: Color(hex: 0x4B3D86), sheetEdge: Color(hex: 0x32285C), sheetInk: Color(hex: 0xF4F4F6),
        body: Color(hex: 0xC9C9D0), bodyEdge: Color(hex: 0x74747D), tray: Color(hex: 0x232328), button: Color(hex: 0xA5A5AE),
        island: Color(hex: 0x0B0B0D), glassIsland: Color(hex: 0xF4F4F6),
        inferred: Color(hex: 0xBBA8FF), inferredInk: Color(hex: 0x1D1250),
        unknown: Color(hex: 0xA0A0A8), leader: Color(hex: 0x74747D), slot: Color(hex: 0x3A3A42),
        card: Color(hex: 0x26262B), cardInk: Color(hex: 0xF4F4F6), cardEdge: Color(hex: 0x4A4A50), cardBack: Color(hex: 0x1D1D21), rule: Color(hex: 0x4A4A50),
        ink: Color(hex: 0xF4F4F6), ground: Color(hex: 0x0B0B0D))
    /// On the ink card, in Light and Dark.
    static let onInk: ArtInk = {
        var a = ArtInk.dark
        a.tray = Color(hex: 0x2A2A30); a.ground = Color(hex: 0x111113)
        return a
    }()
    static let millennium = ArtInk(
        sheet: Color(hex: 0x7F9DB9), sheetEdge: Color(hex: 0x5E7F9E), sheetInk: .black,
        body: Color(hex: 0x0B55DB), bodyEdge: Color(hex: 0x0836A6), tray: Color(hex: 0x2A6CEB), button: Color(hex: 0x0A3FA8),
        glassIsland: Color(hex: 0x0B55DB),
        known: .white, knownEdge: Color(hex: 0x7F9DB9), knownFill: Color(hex: 0x5CC84A), knownRest: Color(hex: 0xD6E3FA),
        knownInk: Color(hex: 0x0B2B10), chip: Color(hex: 0x0844C7), chipInk: .white, print: Color(hex: 0x0A2A6B),
        inferred: Color(hex: 0xFFF6C9), inferredInk: Color(hex: 0x5A3F00),
        unknown: Color(hex: 0x4D4D4D), leader: Color(hex: 0x7F9DB9), slot: Color(hex: 0x0836A6),
        card: .white, cardEdge: Color(hex: 0x7F9DB9), cardBack: Color(hex: 0xF4F2E8), rule: Color(hex: 0xC9C5B2),
        ink: .black, ground: Color(hex: 0xECE9D8), corner: 0.4)
    static let millenniumHero: ArtInk = {
        var a = ArtInk.millennium
        a.sheet = Color(hex: 0x0831A9); a.sheetEdge = Color(hex: 0x062680); a.body = Color(hex: 0xECE9D8); a.bodyEdge = Color(hex: 0xA9B7CC)
        a.tray = Color(hex: 0x1E5FE0); a.button = Color(hex: 0x7F9DB9); a.glassIsland = .white
        a.unknown = Color(hex: 0xD6E3FA); a.leader = Color(hex: 0xA9C6FA); a.ink = .white; a.ground = Color(hex: 0x0B55DB)
        return a
    }()
    static let pinstripe = ArtInk(
        sheet: Color(hex: 0xA7ABB2), sheetEdge: Color(hex: 0x868B94), sheetInk: Color(hex: 0x0E1420),
        body: Color(hex: 0x1B1B1D), bodyEdge: Color(hex: 0x5A5A5E), tray: Color(hex: 0x0A0A0B), button: Color(hex: 0x2E2E31),
        known: .white, knownEdge: Color(hex: 0xA7ABB2), knownFill: Color(hex: 0x4C82E0), knownRest: Color(hex: 0xE3E6EA),
        knownInk: .white, chip: Color(hex: 0x2D5FC0), chipInk: .white, print: Color(hex: 0x0E1420),
        inferred: Color(hex: 0xFBE25C), inferredInk: Color(hex: 0x3A2C00),
        unknown: Color(hex: 0x4C566C), leader: Color(hex: 0x868B94),
        card: .white, cardEdge: Color(hex: 0xA7ABB2), cardBack: Color(hex: 0xEEF0F2), rule: Color(hex: 0xC2C6CC),
        ink: Color(hex: 0x0E1420), ground: Color(hex: 0xC5CCD4), corner: 0.75)
    static let pinstripeHero: ArtInk = {
        var a = ArtInk.pinstripe
        a.sheet = Color(hex: 0x3D4A63); a.sheetEdge = Color(hex: 0x28324A); a.body = Color(hex: 0xD9DCE0); a.bodyEdge = Color(hex: 0x8E949E)
        a.tray = Color(hex: 0x1B1B1D); a.button = Color(hex: 0xA7ABB2); a.glassIsland = .white
        a.unknown = Color(hex: 0xC5CCD4); a.leader = Color(hex: 0x7B828D); a.ink = .white; a.ground = Color(hex: 0x111113)
        return a
    }()
    /// Drawn from a wallpaper's own five colours, light to dark.
    static func match(_ c: [Color]) -> ArtInk {
        guard c.count == 5 else { return .onInk }
        return ArtInk(
            sheet: c[3], sheetEdge: c[4], sheetInk: .white,
            body: c[0], bodyEdge: c[2], tray: c[4], button: c[1], island: c[4], glassIsland: c[0],
            known: c[1], knownEdge: c[2], knownFill: c[2], knownRest: c[0], knownInk: c[4], chip: c[4], chipInk: c[0], print: c[4],
            inferred: c[0], inferredInk: c[4],
            unknown: .white.opacity(0.8), leader: .white.opacity(0.45), slot: c[3],
            card: c[0], cardInk: c[4], cardEdge: c[2], cardBack: c[1], rule: c[2], ink: .white, ground: c[4])
    }
}

/// Draws in the Fold's projection. A copy keeps its own transform but paints on the same canvas.
struct FoldPen {
    var g: GraphicsContext
    let ink: ArtInk

    init(_ context: GraphicsContext, _ ink: ArtInk) { g = context; self.ink = ink }

    /// A sheet with a little thickness. `detail` draws flat, in the sheet's own coordinates.
    func sheet(_ outline: Path, x: CGFloat = 0, y: CGFloat = 0, z: CGFloat = 0, depth: CGFloat = 0, fill: Color, edge: Color,
               eoFill: Bool = false, detail: ((GraphicsContext) -> Void)? = nil) {
        let style = FillStyle(eoFill: eoFill)
        if depth > 0 {
            let steps = Int((depth / 0.55).rounded(.up))
            for i in 0..<steps {
                let back = z - depth + depth * CGFloat(i) / CGFloat(steps)
                g.fill(outline.applying(Fold.face(x, y, z: back)), with: .color(edge), style: style)
            }
        }
        let place = Fold.face(x, y, z: z)
        g.fill(outline.applying(place), with: .color(fill), style: style)
        if let detail { var c = g; c.concatenate(place); detail(c) }
    }
    /// Something iOS doesn't share.
    func ghost(_ outline: Path, x: CGFloat = 0, y: CGFloat = 0, z: CGFloat = 0, width: CGFloat = 1.5) {
        g.stroke(outline.applying(Fold.face(x, y, z: z)), with: .color(ink.unknown), style: StrokeStyle(lineWidth: width, dash: [4.5, 3.6]))
    }
    func line(_ points: [CGPoint], width: CGFloat = 1) { g.stroke(.polyline(points), with: .color(ink.leader), lineWidth: width) }
    /// A guide between the same spot on two sheets.
    func guide(_ x: CGFloat, _ y: CGFloat, from a: CGFloat, to b: CGFloat) { line([Fold.point(x, y, a), Fold.point(x, y, b)], width: 0.8) }
    func dot(_ p: CGPoint, radius: CGFloat = 2.6) { g.fill(.ring(p.x, p.y, radius), with: .color(ink.ink)) }
    func openDot(_ p: CGPoint, radius: CGFloat = 3.7) {
        g.fill(.ring(p.x, p.y, radius), with: .color(ink.ground))
        g.stroke(.ring(p.x, p.y, radius), with: .color(ink.unknown), style: StrokeStyle(lineWidth: 1.5, dash: [2.3, 1.57]))
    }
}

extension GraphicsContext {
    func fill(_ path: Path, _ colour: Color) { fill(path, with: .color(colour)) }
    func write(_ text: String, _ size: CGFloat, _ weight: Font.Weight, _ colour: Color, at point: CGPoint, anchor: UnitPoint = .center, tracking: CGFloat = 0) {
        draw(Text(text).font(.system(size: size, weight: weight)).tracking(tracking).foregroundStyle(colour), at: point, anchor: anchor)
    }
    /// Signal, Wi-Fi and battery, in the proportions iOS uses. 70 by 12 units.
    func statusGlyphs(at origin: CGPoint, scale: CGFloat, _ colour: Color) {
        var c = self
        c.translateBy(x: origin.x, y: origin.y); c.scaleBy(x: scale, y: scale)
        for (i, height) in [CGFloat(4), 6.4, 9, 12].enumerated() { c.fill(.soft(CGFloat(i) * 5, 12 - height, 3, height, 0.9), colour) }
        for radius in [CGFloat(10), 6.2] {
            var arc = Path()
            arc.addArc(center: CGPoint(x: 31.5, y: 12), radius: radius, startAngle: .degrees(-134), endAngle: .degrees(-46), clockwise: false)
            c.stroke(arc, with: .color(colour), lineWidth: 2)
        }
        var wedge = Path()
        wedge.move(to: CGPoint(x: 31.5, y: 12))
        wedge.addArc(center: CGPoint(x: 31.5, y: 12), radius: 3.2, startAngle: .degrees(-134), endAngle: .degrees(-46), clockwise: false)
        wedge.closeSubpath()
        c.fill(wedge, colour)
        c.stroke(.soft(45.5, 0.5, 22, 11, 3.5), with: .color(colour.opacity(0.45)), lineWidth: 1)
        c.fill(.soft(47, 2, 19, 8, 2.2), colour)
        c.fill(.soft(68.6, 4.2, 1.6, 3.8, 0.8), colour.opacity(0.5))
    }
    func bolt(at origin: CGPoint, size: CGFloat, _ colour: Color) {
        let k = size / 10
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: origin.x + x * k, y: origin.y + y * k) }
        fill(Path(softPolygon: [p(4.6, 0), p(0.6, 5.8), p(3.4, 5.8), p(2.6, 10), p(6.8, 4), p(3.9, 4)], radius: 0.4 * k), colour)
    }
}
