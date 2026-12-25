import SwiftUI

/// The phone, opened: its body, then what Assay read, then the glass iOS keeps to itself.
enum OpenedPhone {
    static let width: CGFloat = 86, height: CGFloat = 180
    private static let depth: CGFloat = 8, readZ: CGFloat = 50, glassZ: CGFloat = 108, inset: CGFloat = 4
    /// Size of the whole drawing, and where the phone's own origin sits inside it.
    static let size = CGSize(width: 188, height: 290)
    static let origin = CGPoint(x: 19, y: 55)

    enum Part { case model, system, storage, battery, override, wallpaper }

    /// Where a label's line should start, in drawing units.
    /// The sample device shares fewer facts, so its version takes up the middle of the sheet.
    static func anchor(_ part: Part, open: CGFloat = 1, sample: Bool = false) -> CGPoint {
        let p: CGPoint
        switch part {
        case .model: p = Fold.point(width * 0.86, 1, 0)
        case .system: p = Fold.point(inset + 71, inset + (sample ? 70 : 24), readZ * open)
        case .storage: p = Fold.point(inset + 71, inset + 56, readZ * open)
        case .battery: p = Fold.point(inset + 71, inset + 104, readZ * open)
        case .override: p = Fold.point(inset + 71, inset + 18, readZ * open)
        case .wallpaper: p = Fold.point(66, 152, glassZ * open)
        }
        return CGPoint(x: p.x + origin.x, y: p.y + origin.y)
    }

    /// `open` runs from 0, everything folded onto the phone, to 1.
    static func draw(_ context: GraphicsContext, ink: ArtInk, reading r: DeviceReading, open: CGFloat = 1) {
        var pen = FoldPen(context, ink)
        pen.g.translateBy(x: origin.x, y: origin.y)
        let k = ink.corner * (r.top == .home ? 0.7 : 1)
        let outline = Path.soft(0, 0, width, height, 15.5 * k)

        pen.g.fill(outline.applying(Fold.face(z: -depth - 13)), ink.sheet)
        pen.sheet(outline, depth: depth, fill: ink.body, edge: ink.bodyEdge)
        for (y, length) in [(CGFloat(34), CGFloat(9)), (52, 15), (71, 15)] {
            pen.g.fill(Path.soft(0, 0, 3.4, length, 1.6).applying(Fold.side(-1.2, y, z: 2.4 - depth)), ink.button)
        }
        pen.g.fill(Path.soft(3.4, 3.4, width - 6.8, height - 6.8, 12.5 * k).applying(Fold.face()), ink.tray)

        let corner = 15.5 * k * 0.3
        for (x, y) in [(corner, corner), (width - corner, corner), (corner, height - corner)] { pen.guide(x, y, from: 0, to: glassZ * open) }

        let w = width - inset * 2, h = height - inset * 2
        pen.sheet(.soft(0, 0, w, h, 12 * k), x: inset, y: inset, z: max(readZ * open, 1), depth: 3, fill: ink.known, edge: ink.knownEdge) { g in
            if r.override != nil || (r.battery == nil && !r.batteryHidden && r.storage == nil) { sample(g, ink, r, w, h) } else { full(g, ink, r, w, h) }
        }
        // Folded shut, the glass is simply on the phone. Its outline only appears as it lifts away.
        if open > 0.02 {
            // It stands in front of the readings, so where the two cross it is only hinted at.
            let read = Path.soft(inset, inset, w, h, 12 * k).applying(Fold.face(z: readZ * open))
            var clear = pen, crossing = pen
            clear.g.clip(to: read, options: .inverse)
            clear.ghost(outline, z: glassZ * open)
            crossing.g.clip(to: read)
            crossing.g.opacity = 0.22
            crossing.ghost(outline, z: glassZ * open)
        }
        let glass = Fold.face(z: glassZ * open)
        switch r.top {
        case .island: pen.g.fill(Path.pill((width - 26) / 2, 6.6, 26, 7.8).applying(glass), ink.glassIsland)
        case .notch: pen.g.fill(PhoneTop.notch(width, top: -1, height: 11).applying(glass), ink.glassIsland) // Over its stretch of the dashed edge.
        case .home:
            pen.g.fill(Path.pill((width - 16) / 2, 8, 16, 2.6).applying(glass), ink.glassIsland)
            pen.g.stroke(Path.ring(width / 2, height - 12, 7.5).applying(glass), with: .color(ink.unknown), lineWidth: 1.5)
        }
    }

    /// Everything a real iPhone tells an app: version, uptime, heat, free space, power and battery.
    private static func full(_ g: GraphicsContext, _ ink: ArtInk, _ r: DeviceReading, _ w: CGFloat, _ h: CGFloat) {
        let m: CGFloat = 6.5, k = ink.corner, column: CGFloat = 32, columnWidth = w - m - column
        if let days = r.uptimeDays {
            for i in 0..<4 {
                let share = min(max(days - Double(i), 0), 1), y = 9 + CGFloat(i) * 8.9
                g.fill(.soft(m, y, 10, 7.3, 1.9 * k), ink.knownRest)
                if share > 0 { g.fill(.soft(m, y, max(10 * share, 1.4), 7.3, (share < 1 ? 0.7 : 1.9) * k), ink.chip) }
            }
        }
        if let heat = r.thermal {
            for i in 0..<4 { g.fill(.soft(m + 12.5, 9 + CGFloat(3 - i) * 8.9, 10, 7.3, 1.9 * k), i <= heat ? ink.chip : ink.knownRest) }
        }
        if let system = r.system {
            g.fill(.soft(column, 9, columnWidth, 34, 7 * k), ink.chip)
            g.write(system, system.count > 4 ? 11.5 : 14.2, .bold, ink.chipInk, at: CGPoint(x: column + columnWidth / 2, y: 26), tracking: -0.5)
        }
        if let storage = r.storage {
            g.fill(.soft(column, 46.5, columnWidth, 18.5, 5 * k), ink.chip)
            g.write(storage, storage.count > 5 ? 9.4 : 11.2, .bold, ink.chipInk, at: CGPoint(x: column + columnWidth / 2, y: 55.8), tracking: -0.3)
        }
        if let low = r.lowPower {
            g.fill(.pill(m, 49.5, 22.5, 12.5), low ? ink.chip : ink.knownRest)
            g.fill(.ring(m + (low ? 16.25 : 6.25), 55.75, 4.4), low ? ink.chipInk : ink.chip)
        }
        battery(g, ink, r, CGRect(x: m, y: 70, width: w - 2 * m, height: 88))
        g.fill(.pill(w / 2 - 8, 162.6, 16, 4.4), ink.chip)
    }

    private static func battery(_ g: GraphicsContext, _ ink: ArtInk, _ r: DeviceReading, _ box: CGRect) {
        let cell = Path.soft(box.minX, box.minY, box.width, box.height, 9.5 * ink.corner)
        guard let level = r.battery else {
            g.stroke(cell, with: .color(ink.print.opacity(0.7)), style: StrokeStyle(lineWidth: 1.3, dash: [4, 3.2]))
            return
        }
        g.fill(cell, ink.knownRest)
        var filled = g
        filled.clip(to: cell)
        let height = box.height * CGFloat(level) / 100
        filled.fill(Path(CGRect(x: box.minX, y: box.maxY - height, width: box.width, height: height)), ink.knownFill)
        let middle = CGPoint(x: box.midX, y: box.minY + 50)
        let number = Text("\(level)").font(.system(size: 25, weight: .bold)).tracking(-1.1).foregroundStyle(ink.knownInk)
        let sign = Text("%").font(.system(size: 15, weight: .bold)).foregroundStyle(ink.knownInk)
        g.draw(number + sign, at: middle, anchor: .center)
        if r.charging { g.bolt(at: CGPoint(x: box.midX - 6, y: box.minY + 64), size: 15, ink.knownInk) }
    }

    /// The sample device shares two facts and one educated guess.
    private static func sample(_ g: GraphicsContext, _ ink: ArtInk, _ r: DeviceReading, _ w: CGFloat, _ h: CGFloat) {
        let m: CGFloat = 6.5, inner = w - 2 * m, k = ink.corner
        var y: CGFloat = 9
        if r.override != nil {
            let strip = Path.pill(m, y, inner, 19)
            var half = g
            half.clip(to: Path(CGRect(x: m, y: y, width: inner / 2, height: 19)))
            half.fill(strip, ink.inferred)
            g.stroke(.pill(m + 0.6, y + 0.6, inner - 1.2, 17.8), with: .color(ink.inferredInk), lineWidth: 1.2)
            g.write("9:41", 9.6, .bold, ink.inferredInk, at: CGPoint(x: m + 7, y: y + 9.6), anchor: .leading, tracking: -0.2)
            g.statusGlyphs(at: CGPoint(x: m + inner - 28, y: y + 7.5), scale: 0.33, ink.print)
            y += 24
        }
        if let system = r.system {
            let tall = 156 - y - (r.build == nil ? 0 : 27)
            g.fill(.soft(m, y, inner, tall, 9 * k), ink.chip)
            g.write(system, 27, .bold, ink.chipInk, at: CGPoint(x: m + inner / 2, y: y + tall / 2), tracking: -1.2)
            y += tall + 5
        }
        if let build = r.build {
            g.fill(.soft(m, y, inner, 22, 6 * k), ink.knownRest)
            g.write(build, 11, .semibold, ink.print, at: CGPoint(x: m + inner / 2, y: y + 11), tracking: -0.2)
        }
        g.fill(.pill(w / 2 - 8, 162.6, 16, 4.4), ink.chip)
    }
}

// MARK: - The top of the phone, with the part in question lifted off

enum PhoneTop {
    static let depth: CGFloat = 11

    static func island(_ width: CGFloat) -> CGRect {
        let w = width * 0.295
        return CGRect(x: (width - w) / 2, y: width * 0.062, width: w, height: width * 0.087)
    }

    /// The older cut-out, hanging from the top edge.
    static func notch(_ width: CGFloat, top: CGFloat, height: CGFloat) -> Path {
        let w = width * 0.36
        return UnevenRoundedRectangle(bottomLeadingRadius: height * 0.62, bottomTrailingRadius: height * 0.62, style: .continuous)
            .path(in: CGRect(x: (width - w) / 2, y: top, width: w, height: height))
    }

    static func body(_ pen: FoldPen, width w: CGFloat, height h: CGFloat, top: DeviceReading.Top = .island) {
        let ink = pen.ink, r = w * (top == .home ? 0.13 : 0.172) * ink.corner, bezel: CGFloat = 5
        func outline(_ inset: CGFloat) -> Path {
            UnevenRoundedRectangle(topLeadingRadius: r - inset, bottomLeadingRadius: 0, bottomTrailingRadius: 0, topTrailingRadius: r - inset, style: .continuous)
                .path(in: CGRect(x: inset, y: inset, width: w - inset * 2, height: h - inset))
        }
        pen.g.fill(outline(0).applying(Fold.face(z: -depth - 13)), ink.sheet)
        pen.sheet(outline(0), depth: depth, fill: ink.body, edge: ink.bodyEdge)
        for (y, length) in [(h * 0.56, CGFloat(11)), (h * 0.56 + 21, 20)] where y + length < h - 4 {
            pen.g.fill(Path.soft(0, 0, 4.4, length, 2).applying(Fold.side(-1.4, y, z: 3.4 - depth)), ink.button)
        }
        pen.g.fill(outline(bezel).applying(Fold.face()), ink.tray)
        switch top {
        case .island: let i = island(w); pen.g.fill(Path.pill(i.minX, i.minY, i.width, i.height).applying(Fold.face()), ink.island)
        case .notch: pen.g.fill(notch(w, top: 4, height: 21).applying(Fold.face()), ink.body)
        case .home: break
        }
    }

    /// A status bar cut to fit around whatever sits at the top of the screen.
    static func stripShape(_ width: CGFloat, around cut: DeviceReading.Top = .island, margin: CGFloat = 11, top: CGFloat = 7, height: CGFloat = 30) -> Path {
        var p = Path.pill(margin, top, width - margin * 2, height)
        switch cut {
        case .island:
            let i = island(width), gap: CGFloat = 2.6
            p.addPath(.pill(i.minX - gap, i.minY - gap, i.width + gap * 2, i.height + gap * 2))
        case .notch: p.addPath(notch(width, top: top, height: 20))
        case .home: break
        }
        return p
    }

    static func strip(_ pen: FoldPen, width w: CGFloat, z: CGFloat, around cut: DeviceReading.Top = .island, margin: CGFloat = 11, top: CGFloat = 7, height: CGFloat = 30, size: CGFloat = 15) {
        let ink = pen.ink, glyphs = 0.6 * w / 214, middle = top + height / 2
        pen.sheet(stripShape(w, around: cut, margin: margin, top: top, height: height), z: z, depth: 2, fill: ink.known, edge: ink.knownEdge, eoFill: true) { g in
            g.write("9:41", size, .semibold, ink.print, at: CGPoint(x: margin + height * 0.5, y: middle), anchor: .leading, tracking: -0.4)
            g.statusGlyphs(at: CGPoint(x: w - margin - height * 0.42 - 70 * glyphs, y: middle - 6 * glyphs), scale: glyphs, ink.print)
        }
    }

    /// The red and green unlock line some builds leave across the Lock Screen.
    static func unlockLine(_ pen: FoldPen, width w: CGFloat, z: CGFloat, y: CGFloat = 8) {
        let length = w - 20
        pen.g.fill(Path.pill(10, y, length, 5).applying(Fold.face(z: z - 1.6)), Color(hex: 0x7A2A2D))
        var g = pen.g
        g.concatenate(Fold.face(z: z)); g.clip(to: .pill(10, y, length, 5))
        g.fill(Path(CGRect(x: 10, y: y, width: length / 2, height: 5)), Color(hex: 0xE5484D))
        g.fill(Path(CGRect(x: w / 2, y: y, width: length / 2, height: 5)), Color(hex: 0x30A46C))
    }
}
