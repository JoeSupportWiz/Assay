import SwiftUI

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

