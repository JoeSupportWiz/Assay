import SwiftUI

/// Every size in the app. Each role follows a Dynamic Type style, so all text scales; homage themes swap the face, not the hierarchy.
enum TypeRole {
    case display, title, section, headline, body, sub, note, caption, mono, monoSmall
}

extension Theme {
    func font(_ role: TypeRole) -> Font {
        switch role {
        case .mono: return .system(.subheadline, design: .monospaced)
        case .monoSmall: return .system(.caption, design: .monospaced)
        default: break
        }
        guard let regular = fontName, let bold = boldFontName, let display = displayFontName else {
            switch role {
            case .display: return .largeTitle.weight(.bold)
            case .title: return .title.weight(.bold)
            case .section: return .title2.weight(.bold)
            case .headline: return .headline
            case .body: return .body
            case .sub: return .subheadline
            case .note: return .footnote
            default: return .caption
            }
        }
        // Verdana is about a tenth wider than San Francisco, so it is set smaller.
        let k: CGFloat = id == .millennium ? 0.88 : 1
        switch role {
        case .display: return .custom(display, size: 31 * k, relativeTo: .largeTitle)
        case .title: return .custom(display, size: 27 * k, relativeTo: .title)
        case .section: return .custom(display, size: 21 * k, relativeTo: .title2)
        case .headline: return .custom(bold, size: 17 * k, relativeTo: .headline)
        case .body: return .custom(regular, size: 17 * k, relativeTo: .body)
        case .sub: return .custom(regular, size: 15 * k, relativeTo: .subheadline)
        case .note: return .custom(regular, size: 13 * k, relativeTo: .footnote)
        default: return .custom(regular, size: 12 * k, relativeTo: .caption)
        }
    }

    /// Large type is set tight. Small type is left alone.
    func tracking(_ role: TypeRole) -> CGFloat {
        guard fontName == nil else { return role == .display && id == .pinstripe ? -0.6 : 0 }
        switch role {
        case .display: return -1.2
        case .title: return -0.9
        case .section: return -0.6
        case .headline: return -0.3
        case .body: return -0.2
        default: return 0
        }
    }
}

private struct TypeStyle: ViewModifier {
    @Environment(\.theme) private var t
    let role: TypeRole
    func body(content: Content) -> some View {
        content.font(t.font(role)).tracking(t.tracking(role))
    }
}

/// The one large number on a card. Tabular, so it never jitters when it changes.
private struct FigureStyle: ViewModifier {
    @Environment(\.theme) private var t
    @ScaledMetric(relativeTo: .largeTitle) private var scale: CGFloat = 1
    let size: CGFloat
    func body(content: Content) -> some View {
        let s = size * min(scale, 1.5)
        content
            .font(t.displayFontName.map { Font.custom($0, fixedSize: s * 0.92) } ?? .system(size: s, weight: .bold))
            .tracking(t.displayFontName == nil ? -s * 0.045 : 0)
            .monospacedDigit()
    }
}

extension View {
    func typeStyle(_ role: TypeRole) -> some View { modifier(TypeStyle(role: role)) }
    func figureStyle(_ size: CGFloat) -> some View { modifier(FigureStyle(size: size)) }
}
