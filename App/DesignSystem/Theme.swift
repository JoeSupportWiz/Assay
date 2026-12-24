import SwiftUI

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

// MARK: - Themes (§3.4)

enum ThemeID: String, CaseIterable, Identifiable, Codable {
    case auto, light, dark, millennium, pinstripe, wallpaper
    var id: String { rawValue }
    var title: String {
        switch self {
        case .auto: "Auto"; case .light: "Light"; case .dark: "Dark"
        case .millennium: "Millennium"; case .pinstripe: "Pinstripe"; case .wallpaper: "Wallpaper match"
        }
    }
    var subtitle: String {
        switch self {
        case .auto: "Follows iOS"; case .light: "Paper and pastels"; case .dark: "Near-black, raised cards"
        case .millennium: "Blue title bars, 2001"; case .pinstripe: "Gloss and stripes, 2007"
        case .wallpaper: "Five colours from a picture"
        }
    }
}

struct Theme {
    var id: ThemeID
    // Page and paper.
    var bg: Color, card: Color, cardBorder: Color
    var ink: Color, ink2: Color, ink3: Color, soft: Color, line: Color
    // The one main action.
    var primary: AnyShapeStyle, onPrimary: Color
    // The one featured card.
    var hero: AnyShapeStyle, heroInk: Color, heroInk2: Color, heroEdge: Color = .clear
    /// The offset sheet behind the featured card. Homage themes bring their own depth instead.
    var plane: Color? = nil
    // Things in progress, or waiting to be carried on.
    var accent: AnyShapeStyle, accentInk: Color, accentEdge: Color
    /// The coloured bar across the top of every page in the homage themes.
    var titleBar: AnyShapeStyle? = nil, titleEdge: Color = .clear
    var cardRadius: CGFloat = 28, tileRadius: CGFloat = 20, listCorner: CGFloat = 22, pillRadius: CGFloat = 999
    /// Faces for the homage themes. `nil` means San Francisco. All of these ship with iOS.
    var fontName: String? = nil, boldFontName: String? = nil, displayFontName: String? = nil
    var isDark = false
    var palette: WallpaperPalette? = nil

    /// Millennium and Pinstripe: their own faces, controls and title bar.
    var isHomage: Bool { titleBar != nil }

    /// A module's own colour. The homage and wallpaper themes keep every tile on plain paper and let the drawing carry the colour.
    func tile(_ hue: ModuleHue) -> Color { isHomage || palette != nil ? card : isDark ? hue.darkTile : hue.tile }
    var tileInk: Color { isHomage || palette != nil ? ink : isDark ? Palette.paper : Palette.ink }
    var tileInk2: Color { isHomage || palette != nil ? ink2 : isDark ? Color(hex: 0xBDBDC4) : Color(hex: 0x4B4B52) }
}

private func S(_ c: Color) -> AnyShapeStyle { AnyShapeStyle(c) }
private func G(_ stops: [(UInt32, CGFloat)]) -> AnyShapeStyle {
    AnyShapeStyle(LinearGradient(stops: stops.map { .init(color: Color(hex: $0.0), location: $0.1) }, startPoint: .top, endPoint: .bottom))
}
/// Hard-stop gloss: two gradients meeting halfway.
private func gloss(_ a: UInt32, _ b: UInt32, _ c: UInt32, _ d: UInt32) -> AnyShapeStyle { G([(a, 0), (b, 0.5), (c, 0.5), (d, 1)]) }

extension Theme {
    static let light = Theme(id: .light, bg: Color(hex: 0xF3F2EE), card: .white, cardBorder: Palette.ink.opacity(0.07),
        ink: Palette.ink, ink2: Color(hex: 0x66666D), ink3: Color(hex: 0x8A8A91), soft: Color(hex: 0xE9E8E3), line: Palette.ink.opacity(0.10),
        primary: S(Palette.ink), onPrimary: .white,
        hero: S(Palette.ink), heroInk: Palette.paper, heroInk2: Color(hex: 0xA9A9B1), plane: Palette.lilac,
        accent: S(Palette.butter), accentInk: Palette.ink, accentEdge: Palette.ink.opacity(0.07))

    static let dark = Theme(id: .dark, bg: Color(hex: 0x0B0B0D), card: Color(hex: 0x19191C), cardBorder: Color(hex: 0x26262A),
        ink: Palette.paper, ink2: Color(hex: 0xA3A3AB), ink3: Color(hex: 0x7C7C85), soft: Color(hex: 0x26262B), line: .white.opacity(0.11),
        primary: S(Palette.paper), onPrimary: Palette.ink,
        hero: S(Color(hex: 0x1D1D21)), heroInk: Palette.paper, heroInk2: Color(hex: 0xA9A9B1), heroEdge: Color(hex: 0x2C2C32), plane: Color(hex: 0x3F3280),
        accent: S(Palette.butter), accentInk: Palette.ink, accentEdge: .clear, isDark: true)

    static let millennium = Theme(id: .millennium, bg: Color(hex: 0xECE9D8), card: .white, cardBorder: Color(hex: 0x7F9DB9),
        ink: .black, ink2: Color(hex: 0x4D4D4D), ink3: Color(hex: 0x6B6B62), soft: Color(hex: 0xF1EFE2), line: Color(hex: 0xD9D5C1),
        primary: G([(0x3FA032, 0), (0x2C7F20, 0.42), (0x1F6F17, 1)]), onPrimary: .white,
        hero: G([(0x2466D8, 0), (0x0F56D4, 0.10), (0x0B4FCB, 0.55), (0x0842B8, 1)]), heroInk: .white, heroInk2: Color(hex: 0xDCE7FC), heroEdge: Color(hex: 0x0831A9),
        accent: S(Color(hex: 0xFFF6C9)), accentInk: .black, accentEdge: Color(hex: 0xD9C46A),
        titleBar: G([(0x0A56DE, 0), (0x2E7BEE, 0.14), (0x0F58DC, 0.45), (0x0A4ED0, 0.86), (0x0740B4, 1)]), titleEdge: Color(hex: 0x0831A9),
        cardRadius: 8, tileRadius: 6, listCorner: 6, pillRadius: 4,
        fontName: "Verdana", boldFontName: "Verdana-Bold", displayFontName: "TrebuchetMS-Bold")

    static let pinstripe = Theme(id: .pinstripe, bg: Color(hex: 0xC5CCD4), card: .white, cardBorder: Color(hex: 0xA7ABB2),
        ink: Color(hex: 0x0E1420), ink2: Color(hex: 0x434D61), ink3: Color(hex: 0x6A7386), soft: Color(hex: 0xE3E6EA), line: Color(hex: 0xC9CDD3),
        primary: gloss(0x6E97E2, 0x3A6FD2, 0x1F57C4, 0x2A62CC), onPrimary: .white,
        hero: gloss(0x4A4A4E, 0x2A2A2D, 0x161618, 0x0A0A0B), heroInk: .white, heroInk2: Color(hex: 0xC5CCD4), heroEdge: .black,
        accent: gloss(0xFFF3A8, 0xFBE25C, 0xF5D338, 0xF2C925), accentInk: Color(hex: 0x2E2200), accentEdge: Color(hex: 0xB9961A),
        titleBar: gloss(0x7F92AD, 0x667C9A, 0x5A7190, 0x50678A), titleEdge: Color(hex: 0x33435A),
        cardRadius: 11, tileRadius: 13, listCorner: 10, pillRadius: 9,
        fontName: "HelveticaNeue", boldFontName: "HelveticaNeue-Bold", displayFontName: "HelveticaNeue-Bold")

    /// Built only from the palette's own five colours. Its darkest is the page, its lightest the main action.
    static func wallpaper(_ palette: WallpaperPalette) -> Theme {
        let ground = Color(hex: palette.ground)
        return Theme(id: .wallpaper, bg: ground, card: .white.opacity(0.11), cardBorder: .white.opacity(0.16),
              ink: .white, ink2: .white.opacity(0.76), ink3: .white.opacity(0.6), soft: .white.opacity(0.14), line: .white.opacity(0.16),
              primary: S(palette.lightest), onPrimary: ground,
              hero: S(.black.opacity(0.42)), heroInk: .white, heroInk2: .white.opacity(0.74), heroEdge: .white.opacity(0.16),
              accent: S(palette.lightest), accentInk: ground, accentEdge: .clear, isDark: true, palette: palette)
    }
}

extension ThemeID {
    func theme(in scheme: ColorScheme, palette: WallpaperPalette) -> Theme {
        switch self {
        case .auto: scheme == .dark ? .dark : .light
        case .light: .light
        case .dark: .dark
        case .millennium: .millennium
        case .pinstripe: .pinstripe
        case .wallpaper: .wallpaper(palette)
        }
    }
}

/// Five swatches sorted light → dark. Default: "Dusk".
struct WallpaperPalette: Codable, Equatable {
    var hex: [UInt32]
    static let dusk = WallpaperPalette(hex: [0xFFE58A, 0xFF9E6B, 0xC9783F, 0x7A58FF, 0x2A1660])
    var colors: [Color] { hex.map { Color(hex: $0) } }
    var lightest: Color { Color(hex: Self.lifted(hex.first ?? 0xFFFFFF)) }
    var darkest: Color { Color(hex: hex.last ?? 0x000000) }

    // A photo can be any colour, so the page and the main action are nudged until text on them is readable.

    /// The darkest colour, deep enough for white text at every size.
    var ground: UInt32 { Self.step(hex.last ?? 0, toward: 0x000000) { PaletteLabCore.contrast($0, 0xFFFFFF) >= 11 } }
    private static func lifted(_ rgb: UInt32) -> UInt32 { step(rgb, toward: 0xFFFFFF) { PaletteLabCore.luminance($0) >= 0.42 } }

    static func mix(_ a: UInt32, _ b: UInt32, _ share: Double) -> UInt32 {
        var out: UInt32 = 0
        for shift in [UInt32(16), 8, 0] {
            let x = Double((a >> shift) & 0xFF), y = Double((b >> shift) & 0xFF)
            out |= UInt32((x + (y - x) * share).rounded()) << shift
        }
        return out
    }
    private static func step(_ rgb: UInt32, toward end: UInt32, until enough: (UInt32) -> Bool) -> UInt32 {
        for i in 0...20 { let c = mix(rgb, end, Double(i) / 20); if enough(c) { return c } }
        return end
    }
}

// MARK: - Environment

private struct ThemeKey: EnvironmentKey { static let defaultValue = Theme.light }
extension EnvironmentValues {
    var theme: Theme { get { self[ThemeKey.self] } set { self[ThemeKey.self] = newValue } }
}
