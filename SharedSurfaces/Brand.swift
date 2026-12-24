import SwiftUI

// What the app and its widgets have in common: the ink, the pastels and the Fold mark.

// MARK: - Colour helpers

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: alpha)
    }
}

// MARK: - Palette (design spec §3)

enum Palette {
    static let lilac = Color(hex: 0xDCD1FF), lilacDeep = Color(hex: 0x7C5CFF)
    static let sky = Color(hex: 0xC4E6FF), skyDeep = Color(hex: 0x2E9BFF)
    static let mint = Color(hex: 0xBDF3D7), mintDeep = Color(hex: 0x38C98A)
    static let butter = Color(hex: 0xFFE58A), butterDeep = Color(hex: 0xE9C24A)
    static let peach = Color(hex: 0xFFD6BF), peachDeep = Color(hex: 0xFF7A3D)
    static let ink = Color(hex: 0x111113)
    static let paper = Color(hex: 0xF5F4F0)
    static let destructive = Color(hex: 0xFF453A)
    /// Switch track. Darker than mintDeep so the white knob stays visible (3.4:1).
    static let on = Color(hex: 0x1E9E68)
}

enum ModuleHue: CaseIterable { case lilac, sky, mint, butter, peach
    var tile: Color { switch self { case .lilac: Palette.lilac; case .sky: Palette.sky; case .mint: Palette.mint; case .butter: Palette.butter; case .peach: Palette.peach } }
    var darkTile: Color { switch self { case .lilac: Color(hex: 0x241D45); case .sky: Color(hex: 0x10283D); case .mint: Color(hex: 0x0F3123); case .butter: Color(hex: 0x33290B); case .peach: Color(hex: 0x3A2216) } }
    var deep: Color { switch self { case .lilac: Palette.lilacDeep; case .sky: Palette.skyDeep; case .mint: Palette.mintDeep; case .butter: Palette.butterDeep; case .peach: Palette.peachDeep } }
    /// Between tile and deep: the middle sheet in the drawn artwork.
    var mid: Color { switch self { case .lilac: Color(hex: 0xB7A2FF); case .sky: Color(hex: 0x8CCBFF); case .mint: Color(hex: 0x7FE0B1); case .butter: Color(hex: 0xF6CF52); case .peach: Color(hex: 0xFFB088) } }
    /// The darkest step, for small marks drawn on the tile.
    var shade: Color { switch self { case .lilac: Color(hex: 0x2B1B73); case .sky: Color(hex: 0x0B3A66); case .mint: Color(hex: 0x0C4A2E); case .butter: Color(hex: 0x5A3F00); case .peach: Color(hex: 0x6E2A08) } }
}

// MARK: - Fold mark (drawn from brand/svg/symbol.svg; vector, so always sharp)

struct FoldMark: Shape {
    func path(in r: CGRect) -> Path {
        let scale = min(r.width / 50, r.height / 71.7)
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: r.midX + (x - 42) * scale, y: r.midY + (y - 41.35) * scale) }
        var path = Path()
        path.move(to: p(17, 25.5)); path.addQuadCurve(to: p(19.4, 21.4), control: p(17, 22.8))
        path.addLine(to: p(42.5, 8.1)); path.addQuadCurve(to: p(47, 10.8), control: p(47, 5.5))
        path.addLine(to: p(47, 24.2)); path.addLine(to: p(28.2, 35.1)); path.addQuadCurve(to: p(25.5, 39.7), control: p(25.5, 36.7))
        path.addLine(to: p(25.5, 51.8)); path.addQuadCurve(to: p(23.1, 56), control: p(25.5, 54.6))
        path.addLine(to: p(17, 59.5)); path.closeSubpath()
        path.move(to: p(34, 34.8)); path.addQuadCurve(to: p(36.4, 30.7), control: p(34, 32.1))
        path.addLine(to: p(62.6, 15.6)); path.addQuadCurve(to: p(67, 18.3), control: p(67, 13.1))
        path.addLine(to: p(67, 44.4)); path.addQuadCurve(to: p(64.6, 48.5), control: p(67, 47.1))
        path.addLine(to: p(38.4, 63.6)); path.addQuadCurve(to: p(34, 60.9), control: p(34, 66.1)); path.closeSubpath()
        path.move(to: p(34, 57.4)); path.addLine(to: p(54.8, 45.4)); path.addQuadCurve(to: p(59.8, 45.7), control: p(57.4, 43.9))
        path.addLine(to: p(67, 51)); path.addLine(to: p(67, 60.2)); path.addLine(to: p(41.8, 74.7))
        path.addQuadCurve(to: p(37.4, 72), control: p(37.4, 77.2)); path.addLine(to: p(37.4, 61.8))
        path.addQuadCurve(to: p(34, 57.4), control: p(37.4, 59.2)); path.closeSubpath()
        return path
    }
}
