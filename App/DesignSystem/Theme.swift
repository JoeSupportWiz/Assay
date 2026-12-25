import SwiftUI

// MARK: - Themes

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
    /// Increase Contrast is on in iOS.
    var clear = false

    /// Millennium and Pinstripe: their own faces, controls and title bar.
    var isHomage: Bool { titleBar != nil }

    /// A module's own colour. The homage and wallpaper themes keep every tile on plain paper and let the drawing carry the colour.
    func tile(_ hue: ModuleHue) -> Color { isHomage || palette != nil ? card : isDark ? hue.darkTile : hue.tile }
    var tileInk: Color { isHomage || palette != nil ? ink : isDark ? Palette.paper : Palette.ink }
    var tileInk2: Color { isHomage || palette != nil ? ink2 : clear ? tileInk : isDark ? Color(hex: 0xBDBDC4) : Color(hex: 0x4B4B52) }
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

extension Theme {
    /// For Increase Contrast in iOS: grey text close to the main ink, and an edge you can see on every card, row and quiet button.
    var clearer: Theme {
        var c = self
        c.clear = true
        switch id {
        case .millennium: c.set(0x2A2A2A, 0x47473F, edge: 0x3A5C7E, line: 0x858167)
        case .pinstripe: c.set(0x1F2838, 0x3B4456, edge: 0x5A616B, line: 0x838A94)
        case .wallpaper:
            c.ink2 = .white.opacity(0.92); c.ink3 = .white.opacity(0.82); c.cardBorder = .white.opacity(0.58); c.line = .white.opacity(0.46)
        default:
            if isDark { c.set(0xD0D0D6, 0xA8A8B0, edge: 0x7E7E87, line: 0x717179) } else { c.set(0x45454B, 0x5C5C63, edge: 0x7C7C83, line: 0x8E8E95) }
        }
        c.heroInk2 = heroInk.opacity(0.9)
        if isDark { c.heroEdge = c.cardBorder }
        if palette == nil { c.accentEdge = accentInk.opacity(0.6) }
        return c
    }
    private mutating func set(_ second: UInt32, _ third: UInt32, edge: UInt32, line rule: UInt32) {
        ink2 = Color(hex: second); ink3 = Color(hex: third); cardBorder = Color(hex: edge); line = Color(hex: rule)
    }
    /// A hairline around something that isn't a card, such as a picture. With 0 it is there only for Increase Contrast.
    func edge(_ strength: Double) -> Color { clear ? cardBorder : ink.opacity(strength) }
    /// Around the field being typed in.
    var focusEdge: Color { clear ? ink : ink.opacity(0.5) }
    /// A hairline on the featured card.
    var heroLine: Color { heroInk.opacity(clear ? 0.5 : 0.14) }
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
