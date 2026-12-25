import SwiftUI

// What each theme is made of. Light and Dark are flat paper with one offset sheet behind the featured card.
// Millennium, Pinstripe and Wallpaper bring their own materials instead, so they never take that sheet.

extension Theme {
    var sectionInk: Color { id == .millennium ? Color(hex: 0x1F52B0) : ink }
    /// Red is kept for removing something. Dark enough to read as text.
    var dangerInk: Color { isDark ? Color(hex: 0xFF8A80) : Color(hex: 0xB3261E) }
    var pill: AnyShape { pillRadius > 100 ? AnyShape(Capsule(style: .continuous)) : AnyShape(RoundedRectangle(cornerRadius: pillRadius, style: .continuous)) }

    /// Colour behind a module's heading, where the theme has one.
    func field(_ hue: ModuleHue) -> Color? {
        guard !isHomage, palette == nil else { return nil }
        return isDark ? hue.darkTile : hue.tile
    }
    var quietFill: AnyShapeStyle {
        switch id {
        case .millennium: AnyShapeStyle(LinearGradient(colors: [.white, Color(hex: 0xECEADF)], startPoint: .top, endPoint: .bottom))
        case .pinstripe: AnyShapeStyle(LinearGradient(colors: [.white, Color(hex: 0xDDE1E6)], startPoint: .top, endPoint: .bottom))
        case .wallpaper: AnyShapeStyle(Color.white.opacity(0.18))
        default: AnyShapeStyle(ink.opacity(isDark ? 0.13 : 0.08))
        }
    }
    var quietEdge: Color {
        switch id {
        case .millennium: Color(hex: 0x1C5180)
        case .pinstripe: clear ? cardBorder : Color(hex: 0x9AA0A9)
        default: clear ? cardBorder : .clear
        }
    }
}

struct ThemedBackground: View {
    @Environment(\.theme) private var t
    var body: some View {
        if t.id == .pinstripe {
            Image(uiImage: PinstripeTile.image).resizable(resizingMode: .tile).ignoresSafeArea()
        } else {
            t.bg.ignoresSafeArea()
        }
    }
}

/// 7 pt tile (5 pt base + 2 pt stripe), rendered once at device scale and tiled. Cheap and sharp.
enum PinstripeTile {
    static let image: UIImage = {
        let size = CGSize(width: 7, height: 7)
        return UIGraphicsImageRenderer(size: size, format: { let f = UIGraphicsImageRendererFormat(); f.scale = UIScreen.main.scale; f.opaque = true; return f }()).image { ctx in
            UIColor(red: 0xC5/255, green: 0xCC/255, blue: 0xD4/255, alpha: 1).setFill(); ctx.fill(CGRect(origin: .zero, size: size))
            UIColor(red: 0xCB/255, green: 0xD2/255, blue: 0xD8/255, alpha: 1).setFill(); ctx.fill(CGRect(x: 5, y: 0, width: 2, height: 7))
        }
    }()
}

private struct FeatureSurface: ViewModifier {
    @Environment(\.theme) private var t
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var seated = false
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: t.cardRadius, style: .continuous)
        let out = seated || still
        content
            .background { shape.fill(t.hero) }
            .clipShape(shape)
            .overlay { shape.strokeBorder(t.heroEdge, lineWidth: 1).allowsHitTesting(false) }
            .background { if let plane = t.plane { shape.fill(plane).offset(x: out ? 5 : 0, y: out ? 6 : 0) } }
            .padding(.trailing, t.plane == nil ? 0 : 5).padding(.bottom, t.plane == nil ? 0 : 6)
            .onAppear { withAnimation(.smooth(duration: 0.45).delay(0.12)) { seated = true } }
    }
}

/// Something the person is making: its own picture, cut to a corner, lying on the crisp offset sheet.
private struct WorkSurface: ViewModifier {
    @Environment(\.theme) private var t
    let radius: CGFloat
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: t.isHomage ? min(radius, t.cardRadius) : radius, style: .continuous)
        content
            .accessibilityIgnoresInvertColors()
            .clipShape(shape)
            .overlay { shape.strokeBorder(t.edge(0.14), lineWidth: 1).allowsHitTesting(false) }
            .background { if let plane = t.plane { shape.fill(plane).offset(x: 5, y: 6) } }
            .padding(.trailing, t.plane == nil ? 0 : 5).padding(.bottom, t.plane == nil ? 0 : 6)
    }
}

private struct TileSurface: ViewModifier {
    @Environment(\.theme) private var t
    let hue: ModuleHue
    let radius: CGFloat?
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius ?? t.tileRadius, style: .continuous)
        let plain = t.isHomage || t.palette != nil
        content
            .background { shape.fill(t.tile(hue)) }
            .clipShape(shape)
            .overlay { shape.strokeBorder(plain ? t.cardBorder : t.edge(0.07), lineWidth: 1).allowsHitTesting(false) }
            .contentShape(shape)
    }
}

private struct AccentSurface: ViewModifier {
    @Environment(\.theme) private var t
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: t.listCorner, style: .continuous)
        content
            .background { shape.fill(t.accent) }
            .overlay { shape.strokeBorder(t.accentEdge, lineWidth: 1).allowsHitTesting(false) }
            .contentShape(shape)
    }
}

private struct SlabSurface: ViewModifier {
    @Environment(\.theme) private var t
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: t.listCorner, style: .continuous)
        content
            .background { t.card }
            .clipShape(shape)
            .overlay { shape.strokeBorder(t.cardBorder, lineWidth: 1).allowsHitTesting(false) }
            .background { if t.id == .pinstripe { shape.fill(.white.opacity(0.8)).offset(y: 1) } }
    }
}

extension View {
    /// The one featured surface on a page: ink with an offset sheet, or the theme's own hero material.
    func featureSurface() -> some View { modifier(FeatureSurface()) }
    /// Artwork in the making, with the featured card's offset sheet under it.
    func workSurface(radius: CGFloat = 18) -> some View { modifier(WorkSurface(radius: radius)) }
    /// A module's own colour.
    func tileSurface(_ hue: ModuleHue, radius: CGFloat? = nil) -> some View { modifier(TileSurface(hue: hue, radius: radius)) }
    /// Butter, or the theme's equivalent: things in progress or waiting to be carried on.
    func accentSurface() -> some View { modifier(AccentSurface()) }
    /// Plain paper for a group of rows.
    func slabSurface() -> some View { modifier(SlabSurface()) }
}

// MARK: - Tab bar

/// The homage themes paint the tab bar. The others keep the one iOS draws.
/// It lies behind a tab's pages, not around them: a new look must not build them again, or whatever is open on them would be lost.
struct TabBarPaint: View {
    @Environment(\.theme) private var t
    var body: some View {
        if let paint {
            Color.clear.toolbarBackground(paint, for: .tabBar).toolbarBackground(.visible, for: .tabBar)
        }
    }
    /// From iOS 26 the bar is glass and takes its colour from the page.
    private var paint: Color? {
        if #available(iOS 26, *) { return nil }
        switch t.id {
        case .millennium: return Color(hex: 0xE3EACE)
        case .pinstripe: return Color(hex: 0xDCE2EC)
        default: return nil
        }
    }
}
