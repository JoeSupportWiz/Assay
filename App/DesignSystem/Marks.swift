import SwiftUI

// MARK: - Evidence

/// How Assay knows something: solid for observed, half for inferred, dashed for unknown. Always printed with its word.
struct EvidenceMark: View {
    enum Kind: Hashable { case observed, inferred, unknown }
    let kind: Kind
    var base: CGFloat = 10
    @ScaledMetric(relativeTo: .footnote) private var scale: CGFloat = 1

    init(kind: Kind, base: CGFloat = 10) { self.kind = kind; self.base = base }
    init(_ evidence: Evidence, base: CGFloat = 10) {
        switch evidence {
        case .observed: kind = .observed
        case .inferred: kind = .inferred
        case .unknown: kind = .unknown
        }
        self.base = base
    }

    var body: some View {
        let size = base * scale
        ZStack {
            switch kind {
            case .observed:
                Circle()
            case .inferred:
                Circle().strokeBorder(lineWidth: size * 0.14)
                Circle().trim(from: 0.25, to: 0.75)
            case .unknown:
                Circle().strokeBorder(style: StrokeStyle(lineWidth: size * 0.14, dash: [size * 0.21, size * 0.155]))
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

extension Evidence {
    var word: String {
        switch self { case .observed: "Observed"; case .inferred(let sure): "Inferred, \(sure)%"; case .unknown: "Unknown" }
    }
}

/// Names the marks used in the list above it. Only the kinds that appear are listed.
struct EvidenceKey: View {
    @Environment(\.theme) private var t
    let facts: [Fact]
    var body: some View {
        let kinds: [(EvidenceMark.Kind, String)] = [(.observed, "Observed"), (.inferred, "Inferred"), (.unknown, "Unknown")].filter { kind, _ in
            facts.contains { switch $0.evidence { case .observed: kind == .observed; case .inferred: kind == .inferred; case .unknown: kind == .unknown } }
        }
        HStack(spacing: 16) {
            ForEach(kinds, id: \.1) { kind, word in
                HStack(spacing: 5) { EvidenceMark(kind: kind); Text(word).typeStyle(.note) }
            }
        }
        .foregroundStyle(t.ink2).accessibilityHidden(true)
    }
}

// MARK: - Tags (evidence, risk and state; always a word, never colour alone)

enum TagStyle: Equatable {
    case reversible, caution, experimental, observed, inferred(Int?), unknown, neutral
}

/// A mark and its word. Risk levels keep one outline each, so they can be told apart without colour.
struct Tag: View {
    @Environment(\.theme) private var t
    let style: TagStyle
    var text: String? = nil
    var colour: Color? = nil

    private var label: String {
        if let text { return text }
        switch style {
        case .reversible: return "Reversible"
        case .caution: return "Caution"
        case .experimental: return "Experimental"
        case .observed: return "Observed"
        case .inferred(let p): return p.map { "Inferred \($0)%" } ?? "Inferred"
        case .unknown: return "Unknown"
        case .neutral: return ""
        }
    }

    var body: some View {
        if !label.isEmpty {
            HStack(spacing: 5) {
                mark
                Text(label).typeStyle(.note).fontWeight(.medium)
            }
            .foregroundStyle(colour ?? t.ink)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine)
        }
    }

    @ViewBuilder private var mark: some View {
        switch style {
        case .observed: EvidenceMark(kind: .observed)
        case .inferred: EvidenceMark(kind: .inferred)
        case .unknown: EvidenceMark(kind: .unknown)
        case .reversible: RiskMark(.reversible)
        case .caution: RiskMark(.caution)
        case .experimental: RiskMark(.experimental)
        case .neutral: EmptyView()
        }
    }
}

/// One outline for each level of risk, always beside its word.
struct RiskMark: View {
    let tier: Tier, base: CGFloat
    @ScaledMetric(relativeTo: .footnote) private var scale: CGFloat = 1
    init(_ tier: Tier, base: CGFloat = 11) { self.tier = tier; self.base = base }
    var body: some View {
        Group {
            switch tier {
            case .reversible: StampShape.oval.fill(Palette.mintDeep)
            case .caution: StampShape.cut.fill(Palette.butterDeep)
            case .experimental: StampShape.lozenge.fill(Palette.peachDeep)
            }
        }
        .frame(width: base * scale, height: base * scale).accessibilityHidden(true)
    }
}

/// Marks anything that comes from the sample device. One per card is enough.
struct DemoStamp: View {
    @Environment(\.theme) private var t
    var text = "Demo"
    var onDark = false
    var body: some View {
        Text(text).typeStyle(.caption).fontWeight(.semibold)
            .foregroundStyle(onDark ? t.heroInk : t.ink2)
            .padding(.horizontal, 7).padding(.vertical, 2.5)
            .overlay { RoundedRectangle(cornerRadius: 5, style: .continuous).strokeBorder((onDark ? t.heroInk : t.ink2).opacity(0.55), style: StrokeStyle(lineWidth: 1, dash: [3, 2])) }
            .fixedSize()
    }
}

// MARK: - Hallmarks

/// Outlines struck into a receipt. The outline carries the meaning, so a mark still reads without its colour.
struct StampShape: Shape {
    enum Outline { case shield, oval, cut, arch, lozenge }
    let outline: Outline
    static let shield = StampShape(outline: .shield), oval = StampShape(outline: .oval), cut = StampShape(outline: .cut)
    static let arch = StampShape(outline: .arch), lozenge = StampShape(outline: .lozenge)

    func path(in rect: CGRect) -> Path {
        let k = min(rect.width, rect.height) / 38
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.midX + (x - 19) * k, y: rect.midY + (y - 19) * k) }
        var path = Path()
        switch outline {
        case .shield:
            path.move(to: p(4, 4)); path.addQuadCurve(to: p(34, 4), control: p(19, 1)); path.addLine(to: p(34, 20))
            path.addQuadCurve(to: p(19, 36), control: p(34, 31)); path.addQuadCurve(to: p(4, 20), control: p(4, 31))
        case .oval:
            path.addEllipse(in: CGRect(origin: p(3, 3), size: CGSize(width: 32 * k, height: 32 * k)))
        case .cut:
            path.addLines([p(10, 3), p(28, 3), p(35, 10), p(35, 28), p(28, 35), p(10, 35), p(3, 28), p(3, 10)])
        case .arch:
            path.move(to: p(4, 35)); path.addLine(to: p(4, 14)); path.addQuadCurve(to: p(19, 3), control: p(4, 3))
            path.addQuadCurve(to: p(34, 14), control: p(34, 3)); path.addLine(to: p(34, 35))
        case .lozenge:
            path.addLines([p(19, 1), p(37, 19), p(19, 37), p(1, 19)])
        }
        path.closeSubpath()
        return path
    }
}

/// Struck marks side by side, or as a list once the text is too large for them to share a line.
struct HallmarkRow<Content: View>: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    private let content: Content
    init(@ViewBuilder content: () -> Content) { self.content = content() }
    var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12)) : AnyLayout(HStackLayout(alignment: .top, spacing: 6))
        layout { content }
    }
}

/// One struck mark with its caption. `open` marks are dashed: that thing was not checked or not done.
struct Hallmark: View {
    enum Sign { case symbol(String), text(String) }
    enum Finish { case ink, verified, caution, warning, open }
    @Environment(\.theme) private var t
    @Environment(\.dynamicTypeSize) private var typeSize
    let shape: StampShape
    let sign: Sign
    let caption: String
    var finish: Finish = .ink
    @ScaledMetric(relativeTo: .caption) private var size: CGFloat = 38

    private var fill: Color {
        switch finish {
        case .ink: t.isDark ? t.ink : Palette.ink
        case .verified: Palette.mintDeep
        case .caution: Palette.butterDeep
        case .warning: Palette.peachDeep
        case .open: .clear
        }
    }
    private var signInk: Color {
        switch finish {
        case .ink: t.isDark ? Palette.ink : .white
        case .verified: Color(hex: 0x06281A)
        case .caution: Color(hex: 0x2A1F00)
        case .warning: Color(hex: 0x2E0F00)
        case .open: t.ink2
        }
    }

    var body: some View {
        let large = typeSize.isAccessibilitySize
        let layout = large ? AnyLayout(HStackLayout(spacing: 14)) : AnyLayout(VStackLayout(spacing: 6))
        layout {
            ZStack {
                shape.fill(fill)
                if case .open = finish { shape.stroke(t.ink2, style: StrokeStyle(lineWidth: 1.5, dash: [3, 2.6])) }
                switch sign {
                case .symbol(let name): Image(systemName: name).font(.system(size: size * 0.42, weight: .bold))
                case .text(let text): Text(text).font(.system(size: size * 0.45, weight: .bold)).monospacedDigit()
                }
            }
            .foregroundStyle(signInk)
            .frame(width: size, height: size)
            Text(caption).typeStyle(.caption).fontWeight(.medium).foregroundStyle(t.ink2)
                .multilineTextAlignment(large ? .leading : .center).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: large ? .leading : .center)
        .accessibilityElement(children: .ignore).accessibilityLabel(caption)
    }
}
