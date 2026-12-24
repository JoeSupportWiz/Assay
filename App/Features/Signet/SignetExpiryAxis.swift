import SwiftUI

/// Profile expiry dates on one line, with today marked. Past dates lie to its left.
/// Distance grows with the square root of the days, so 3 and 14 days stay apart when another profile lasts a year.
enum SignetExpiryAxis {
    struct Pin: Equatable {
        let days: Double, tier: SignetExpiryTier
        /// Printed on the mark and repeated in the list below it.
        var number: Int? = nil
    }
    struct Ink {
        var line: Color, label: Color, solid: Color, onSolid: Color
    }

    static let labels: CGFloat = 24
    private static func pinSize(_ pins: [Pin]) -> CGFloat { pins.contains { $0.number != nil } ? 24 : 15 }

    static func height(_ pins: [Pin]) -> CGFloat {
        let size = pinSize(pins), levels = (levels(pins, size: size).max() ?? 0) + 1
        return CGFloat(levels) * (size + 3) + 16 + labels
    }

    static func shape(_ tier: SignetExpiryTier) -> StampShape {
        switch tier { case .valid, .none: .oval; case .caution: .cut; case .soon: .lozenge; case .expired: .shield }
    }
    static func fill(_ tier: SignetExpiryTier, solid: Color) -> Color {
        switch tier { case .valid, .none, .expired: solid; case .caution: Palette.butterDeep; case .soon: Palette.peachDeep }
    }
    static func sign(_ tier: SignetExpiryTier, onSolid: Color) -> Color {
        switch tier { case .valid, .none, .expired: onSolid; case .caution: Color(hex: 0x2A1F00); case .soon: Color(hex: 0x2E0F00) }
    }

    static func draw(_ context: GraphicsContext, size: CGSize, pins: [Pin], ink: Ink) {
        let mark = pinSize(pins), scale = Scale(pins, width: size.width, inset: mark / 2 + 2)
        let base = size.height - labels, today = scale.x(0)
        line(context, from: CGPoint(x: 0, y: base), to: CGPoint(x: today, y: base), ink.line.opacity(0.5), 1.5)
        line(context, from: CGPoint(x: today, y: base), to: CGPoint(x: size.width, y: base), ink.line, 1.5)

        var taken: [ClosedRange<CGFloat>] = []
        for tick in ticks(scale) {
            let x = scale.x(tick.days), half = CGFloat(tick.text.count) * 3.1 + 2.5
            let at = min(max(x, half - 2.5), size.width - half + 2.5), space = (at - half)...(at + half)
            let now = tick.days == 0, crowded = taken.contains { $0.overlaps(space) }
            // The two reminder distances keep their tick even when there is no room for the words.
            guard !crowded || tick.days == 3 || tick.days == 14 else { continue }
            line(context, from: CGPoint(x: x, y: base - (now ? 9 : 0)), to: CGPoint(x: x, y: base + 6), now ? ink.solid : ink.line, now ? 2.5 : 1.5)
            guard !crowded else { continue }
            taken.append(space)
            context.draw(Text(tick.text).font(.system(size: 11, weight: now ? .semibold : .regular)).foregroundStyle(now ? ink.solid : ink.label),
                         at: CGPoint(x: at, y: base + 15), anchor: .center)
        }

        let levels = levels(pins, size: mark)
        for (pin, level) in zip(pins, levels) {
            let x = scale.x(pin.days), y = base - 14 - mark / 2 - CGFloat(level) * (mark + 3)
            line(context, from: CGPoint(x: x, y: y), to: CGPoint(x: x, y: base), ink.line, level == 0 ? 1.5 : 1)
        }
        for (pin, level) in zip(pins, levels) {
            let x = scale.x(pin.days), y = base - 14 - mark / 2 - CGFloat(level) * (mark + 3)
            let box = CGRect(x: x - mark / 2, y: y - mark / 2, width: mark, height: mark)
            context.fill(shape(pin.tier).path(in: box), with: .color(fill(pin.tier, solid: ink.solid)))
            if let number = pin.number {
                context.draw(Text("\(number)").font(.system(size: number > 9 ? 10 : 12, weight: .bold)).foregroundStyle(sign(pin.tier, onSolid: ink.onSolid)),
                             at: CGPoint(x: x, y: y), anchor: .center)
            }
        }
    }

    // MARK: Placing things

    private struct Scale {
        let low: Double, high: Double, width: CGFloat, inset: CGFloat
        init(_ pins: [Pin], width: CGFloat, inset: CGFloat) {
            let days = pins.map(\.days)
            low = Self.bend(min(days.min() ?? 0, 0)); high = Self.bend(max(days.max() ?? 0, 14))
            self.width = width; self.inset = inset
        }
        static func bend(_ days: Double) -> Double { days < 0 ? -(-days).squareRoot() : days.squareRoot() }
        func x(_ days: Double) -> CGFloat {
            inset + CGFloat((Self.bend(days) - low) / (high - low)) * (width - inset * 2)
        }
        func holds(_ days: Double) -> Bool { let b = Self.bend(days); return b >= low && b <= high }
    }

    /// Today first, then the two reminder distances: a label that would collide with an earlier one is left out.
    private static func ticks(_ scale: Scale) -> [(days: Double, text: String)] {
        let all: [(days: Double, text: String)] = [(0, "Today"), (14, "14 days"), (3, "3 days"), (365, "1 year"), (90, "90 days"), (180, "180 days"),
                                                   (-365, "1 year ago"), (-30, "30 days ago"), (-90, "90 days ago")]
        return all.filter { scale.holds($0.days) }
    }

    /// Marks that would touch are stacked. Worked out for a narrow card, so a wider one always has room.
    private static func levels(_ pins: [Pin], size: CGFloat) -> [Int] {
        let scale = Scale(pins, width: 240, inset: size / 2 + 2)
        var rows: [[CGFloat]] = []
        return pins.map { pin in
            let x = scale.x(pin.days)
            let level = rows.firstIndex { row in row.allSatisfy { abs($0 - x) >= size + 2 } } ?? rows.count
            if level == rows.count { rows.append([]) }
            rows[level].append(x)
            return level
        }
    }

    private static func line(_ context: GraphicsContext, from a: CGPoint, to b: CGPoint, _ colour: Color, _ width: CGFloat) {
        var path = Path()
        path.move(to: a); path.addLine(to: b)
        context.stroke(path, with: .color(colour), style: StrokeStyle(lineWidth: width, lineCap: .round))
    }
}
