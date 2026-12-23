import SwiftUI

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

struct Wordmark: View {
    @Environment(\.theme) private var t
    var size: CGFloat = 22
    var body: some View {
        HStack(spacing: size * 0.34) {
            FoldMark().fill(t.ink).frame(width: size * 0.98, height: size * 1.4)
            Text("Assay").font(.system(size: size, weight: .heavy)).tracking(-size * 0.05).foregroundStyle(t.ink)
        }
        .accessibilityElement(children: .ignore).accessibilityLabel("Assay")
    }
}

// MARK: - Small pieces

/// Flat tinted tile for a module or setting. No gradient, no shadow.
struct IconTile: View {
    @Environment(\.theme) private var t
    let symbol: String
    var hue: ModuleHue = .lilac
    var size: CGFloat = 30
    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.5, weight: .semibold))
            .foregroundStyle(hue.deep)
            .frame(width: size, height: size)
            .background(hue.deep.opacity(t.isDark ? 0.22 : 0.15), in: RoundedRectangle(cornerRadius: size * 0.28, style: .continuous))
            .accessibilityHidden(true)
    }
}

extension View {
    /// Native grouped list on the theme's background and card colour.
    func themedList() -> some View { modifier(ThemedListStyle()) }
    /// Applies the theme's native bar styling (tab bar and navigation bar).
    func themedBars() -> some View { modifier(ThemedBars()) }
    func rowCard() -> some View { modifier(RowCard()) }
}

private struct ThemedListStyle: ViewModifier {
    func body(content: Content) -> some View {
        content.scrollContentBackground(.hidden).background(ThemedBackground())
    }
}

private struct RowCard: ViewModifier {
    @Environment(\.theme) private var t
    func body(content: Content) -> some View {
        content.listRowBackground(t.card)
    }
}

private struct ThemedBars: ViewModifier {
    @Environment(\.theme) private var t
    func body(content: Content) -> some View {
        switch t.id {
        case .millennium:
            content
                .toolbarBackground(Color(hex: 0xE3EACE), for: .tabBar)
                .toolbarBackground(.visible, for: .tabBar)
                .toolbarColorScheme(.light, for: .tabBar)
        case .pinstripe:
            content
                .toolbarBackground(Color(hex: 0xDCE2EC), for: .tabBar)
                .toolbarBackground(.visible, for: .tabBar)
                .toolbarColorScheme(.light, for: .tabBar)
        default:
            content
        }
    }
}

struct FactRow: View {
    @Environment(\.theme) private var t
    let fact: Fact
    var body: some View {
        HStack(spacing: 10) {
            Text(fact.label).foregroundStyle(t.ink)
            Spacer(minLength: 8)
            Text(fact.value).foregroundStyle(t.ink2).multilineTextAlignment(.trailing)
            switch fact.evidence {
            case .observed: Tag(style: .observed)
            case .inferred(let p): Tag(style: .inferred(p))
            case .unknown: Tag(style: .unknown)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

struct FindingRow: View {
    @Environment(\.theme) private var t
    let finding: Finding
    private var evidenceTag: TagStyle {
        if let p = finding.confidence { return .inferred(p) }
        if finding.evidence.isEmpty || finding.evidence.contains(where: { $0.evidence == .unknown }) { return .unknown }
        if finding.evidence.contains(where: { if case .inferred = $0.evidence { return true }; return false }) { return .inferred(nil) }
        return .observed
    }
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            IconTile(symbol: finding.severity == .info ? "info.circle" : "exclamationmark.triangle", hue: finding.severity == .info ? .sky : .peach)
            VStack(alignment: .leading, spacing: 3) {
                Text(finding.title).font(.headline).foregroundStyle(t.ink)
                Text(finding.reason).font(.subheadline).foregroundStyle(t.ink2).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 6) {
                    Tag(style: evidenceTag)

                }.padding(.top, 2)
            }
            Spacer(minLength: 0)
            if finding.fix != nil { Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(t.ink3).padding(.top, 4) }
        }
        .contentShape(Rectangle())
    }
}

