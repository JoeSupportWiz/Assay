import SwiftUI

/// Colours for a miniature of Assay itself, used wherever a theme or scene is previewed.
struct MiniInk {
    var ground: Color, stripe: Color?
    var ink: Color, ink2: Color
    var hero: [Color], heroInk: Color, plane: Color?
    var accent: Color, accentInk: Color
    var tileA: Color, tileB: Color
    var edge: Color
    var bar: Color, barOn: Color
    var button: Color, buttonInk: Color
    /// The coloured bar Millennium and Pinstripe carry across the top.
    var title: [Color]? = nil
    var corner: CGFloat = 1
    /// Drawings on the featured card, and on the page.
    var art: ArtInk, pageArt: ArtInk
}

/// Assay's Home in 150 by 313 units, front on.
enum MiniAssay {
    static let size = CGSize(width: 150, height: 313)
    static let radius: CGFloat = 23

    static func draw(_ context: GraphicsContext, ink m: MiniInk, reading: DeviceReading, greeting: String = "Your workbench.") {
        var g = context
        let w = size.width, h = size.height, k = m.corner
        g.clip(to: .soft(0, 0, w, h, radius))
        g.fill(Path(CGRect(origin: .zero, size: size)), m.ground)
        if let stripe = m.stripe { for i in 0..<54 { g.fill(Path(CGRect(x: CGFloat(i) * 2.8, y: 0, width: 0.9, height: h)), stripe) } }
        var top = m.ink
        if let title = m.title {
            g.fill(Path(CGRect(x: 0, y: 0, width: w, height: 33)), with: .linearGradient(Gradient(colors: title), startPoint: .zero, endPoint: CGPoint(x: 0, y: 33)))
            top = .white
        }
        g.write("9:41", 6.6, .semibold, top, at: CGPoint(x: 16, y: 13), anchor: .leading)
        g.statusGlyphs(at: CGPoint(x: 110, y: 10.4), scale: 0.38, top)
        g.write(greeting, 13.6, .bold, m.ink, at: CGPoint(x: 9, y: 43), anchor: .leading, tracking: -0.55)
        g.write("What are we making?", 13.6, .bold, m.ink2, at: CGPoint(x: 9, y: 58), anchor: .leading, tracking: -0.55)

        let card = Path.soft(9, 72, 130, 128, 12 * k)
        if let plane = m.plane { g.fill(card.offsetBy(dx: 2, dy: 2.4), plane) }
        g.fill(card, with: .linearGradient(Gradient(colors: m.hero), startPoint: CGPoint(x: 0, y: 72), endPoint: CGPoint(x: 0, y: 200)))
        var phone = g
        phone.translateBy(x: 14, y: 76); phone.scaleBy(x: 0.345, y: 0.345)
        OpenedPhone.draw(phone, ink: m.art, reading: reading)
        for (i, width) in [CGFloat(27), 32, 29, 34].enumerated() {
            let y = 86 + CGFloat(i) * 19
            g.fill(.pill(90, y, width, 3.4), m.heroInk); g.fill(.pill(90, y + 6, width * 0.66, 2.4), m.heroInk.opacity(0.5))
        }
        g.fill(.pill(16, 184, 38, 3.6), m.heroInk); g.fill(.pill(16, 190, 26, 2.4), m.heroInk.opacity(0.5))
        g.fill(.soft(94, 180, 38, 14, 7 * k), m.button)
        g.fill(.pill(103, 185.6, 20, 2.8), m.buttonInk)

        g.fill(.soft(9, 207, 132, 25, 11 * k), m.accent)
        g.fill(.soft(16, 213.5, 12, 12, 3.2 * k), m.accentInk.opacity(0.85)); g.fill(.pill(34, 215, 40, 3.4), m.accentInk); g.fill(.pill(34, 221.4, 28, 2.4), m.accentInk.opacity(0.55))
        for (x, colour) in [(CGFloat(9), m.tileA), (78, m.tileB)] {
            let tile = Path.soft(x, 239, 63, 66, 9 * k)
            g.fill(tile, colour); g.stroke(tile, with: .color(m.edge), lineWidth: 0.6)
        }
        var pen = FoldPen(g, m.art)
        pen.g.translateBy(x: 27, y: 254); pen.g.scaleBy(x: 0.36, y: 0.36)
        pen.sheet(.soft(0, 0, 50, 70, 5), fill: Color(hex: 0x2C6482), edge: .clear); pen.sheet(.soft(0, 0, 50, 70, 5), z: 34, fill: Color(hex: 0xF2AC7C), edge: .clear)
        pen.g = g
        pen.g.translateBy(x: 94, y: 256); pen.g.scaleBy(x: 0.36, y: 0.36)
        pen.sheet(.soft(0, 0, 60, 60, 9), fill: m.pageArt.body, edge: .clear); pen.sheet(.soft(0, 0, 60, 60, 9), z: 30, fill: m.pageArt.known, edge: .clear)
        if m.pageArt.corner < 1 { pen.g.stroke(Path.soft(0, 0, 60, 60, 9).applying(Fold.face(z: 30)), with: .color(m.pageArt.knownEdge), lineWidth: 1.4) }

        g.fill(.soft(8, h - 34, 134, 26, 13 * k), m.bar); g.fill(.soft(10, h - 32, 28, 22, 11 * k), m.barOn)
        for i in 0..<5 { g.stroke(.soft(21 + CGFloat(i) * 25.5, h - 24, 6, 6, 1.8), with: .color(m.ink), lineWidth: 1.1) }
    }
}

/// A scene: the look it gives Assay, standing in front of its own five colours.
enum SceneDeck {
    static func size(width: CGFloat, gap: CGFloat) -> CGSize {
        let height = width / MiniAssay.size.width * MiniAssay.size.height
        return CGSize(width: 0.866 * (width + gap * 5) + 2, height: height + width * 0.5 + gap * 2.5 + 2)
    }
    static func draw(_ context: GraphicsContext, palette: [Color], mini: MiniInk, reading: DeviceReading, greeting: String = "Your workbench.", width: CGFloat, gap: CGFloat, spread: CGFloat = 1) {
        let k = width / MiniAssay.size.width, height = MiniAssay.size.height * k, gap = gap * spread
        var pen = FoldPen(context, mini.art)
        pen.g.translateBy(x: 1 + 0.866 * gap * 5, y: 1 + width * 0.5 + gap * 2.5)
        let outline = Path.soft(0, 0, width, height, MiniAssay.radius * k)
        for (i, colour) in palette.enumerated() { pen.g.fill(outline.applying(Fold.face(z: -CGFloat(palette.count - i) * gap)), colour) }
        var face = pen.g
        face.concatenate(Fold.face()); face.scaleBy(x: k, y: k)
        MiniAssay.draw(face, ink: mini, reading: reading, greeting: greeting)
        pen.g.stroke(outline.applying(Fold.face()), with: .color(.black.opacity(0.18)), lineWidth: 0.8)
    }
    /// The place where a scene would stand.
    static func blank(_ context: GraphicsContext, ink: ArtInk, width: CGFloat, gap: CGFloat) {
        let height = width / MiniAssay.size.width * MiniAssay.size.height, arm = width * 0.13
        var pen = FoldPen(context, ink)
        pen.g.translateBy(x: 1, y: 1 + width * 0.5 + gap * 2.5)
        pen.ghost(.soft(0, 0, width, height, MiniAssay.radius * width / MiniAssay.size.width), width: 1.6)
        var plus = Path()
        plus.addLines([CGPoint(x: width / 2 - arm, y: height / 2), CGPoint(x: width / 2 + arm, y: height / 2)])
        plus.move(to: CGPoint(x: width / 2, y: height / 2 - arm)); plus.addLine(to: CGPoint(x: width / 2, y: height / 2 + arm))
        pen.g.stroke(plus.applying(Fold.face()), with: .color(ink.ink), style: StrokeStyle(lineWidth: 2.6, lineCap: .round))
    }
}

/// What a plan will change: that part of the phone, lifted off so it can be looked at.
enum ChangeDrawing {
    struct Item: Hashable { var id: String; var on: Bool; var tier: Tier; var number: Int? = nil }
    static let size = CGSize(width: 262, height: 236)

    /// - Parameter lift: 0 with everything in place, 1 lifted.
    static func draw(_ context: GraphicsContext, ink: ArtInk, picture: (Tier) -> PictureInk, items: [Item], top: DeviceReading.Top = .island, lift: CGFloat = 1) {
        var pen = FoldPen(context, ink)
        pen.g.translateBy(x: 24, y: 108)
        let w: CGFloat = 196, h: CGFloat = 116
        PhoneTop.body(pen, width: w, height: h, top: top)
        if items.count == 1, items[0].id == "SBShowStatusBarOverridesForRecording" {
            pen.g.fill(PhoneTop.stripShape(w, around: top).applying(Fold.face()), with: .color(ink.slot), style: FillStyle(eoFill: true))
            for x in [CGFloat(22), w - 22] { pen.guide(x, 9, from: 0, to: 74 * lift) }
            PhoneTop.strip(pen, width: w, z: max(74 * lift, 2), around: top)
            return
        }
        if items.count == 1, items[0].id == "SBShowAuthenticationEngineeringUI" {
            pen.g.fill(Path.pill(10, 34, w - 20, 5).applying(Fold.face()), ink.slot)
            for x in [CGFloat(12), w - 12] { pen.guide(x, 36, from: 0, to: 62 * lift) }
            PhoneTop.unlockLine(pen, width: w, z: max(62 * lift, 1), y: 34)
            return
        }
        // Anything else is shown as a picture of the setting. Several changes fan out, the first in front.
        let shown = Array(items.prefix(3)), k: CGFloat = shown.count == 1 ? 1.62 : 1.34
        let pw = TweakPicture.size.width * k, ph = TweakPicture.size.height * k
        let x = (w - pw) / 2 - (shown.count > 1 ? 14 : 0), outline = Path.soft(0, 0, pw, ph, 11 * k * ink.corner)
        let y: CGFloat = 20
        pen.g.fill(outline.applying(Fold.face(x, y)), ink.slot)
        for corner in [x + 4, x + pw - 4] { pen.guide(corner, y + 4, from: 0, to: 34 * lift) }
        for (i, item) in shown.enumerated().reversed() {
            let z = (46 + CGFloat(shown.count - 1 - i) * 24) * lift, colours = picture(item.tier)
            pen.sheet(outline, x: x, y: y, z: max(z, 1), depth: 2.4, fill: colours.ground, edge: ink.cardEdge) { context in
                var g = context
                g.scaleBy(x: k, y: k)
                TweakPicture.draw(g, id: item.id, on: item.on, number: item.number, ink: colours)
            }
        }
    }
}
