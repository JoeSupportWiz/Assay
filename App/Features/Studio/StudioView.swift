import SwiftUI

enum StudioModule: String, CaseIterable, Identifiable, Hashable {
    case gild, canvas, cards, alchemy, signet
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
    var subtitle: String {
        switch self {
        case .gild: "Review presets"
        case .canvas: "Edit wallpaper layers"
        case .cards: "Design card art"
        case .alchemy: "Ask for AI advice"
        case .signet: "Inspect signed builds"
        }
    }
    var hue: ModuleHue {
        switch self {
        case .gild, .alchemy: .lilac
        case .canvas: .sky
        case .cards: .mint
        case .signet: .butter
        }
    }
    var art: ToolArt.Subject {
        switch self { case .gild: .gild; case .canvas: .canvas; case .cards: .cards; case .alchemy: .alchemy; case .signet: .signet }
    }
}

/// One tool, shown by the thing it works on.
struct StudioTile: View {
    enum Shape { case standard, tall, wide }
    @Environment(\.theme) private var t
    let module: StudioModule, shape: Shape
    init(_ module: StudioModule, shape: Shape = .standard) { self.module = module; self.shape = shape }

    var body: some View {
        let art = ToolArt(module.art, on: t.field(module.hue) == nil ? nil : module.hue)
        Group {
            if shape == .wide {
                HStack(spacing: 12) {
                    names
                    Spacer(minLength: 8)
                    art.frame(width: 104, height: 104)
                }
                .padding(.leading, 16).padding(.trailing, 20).padding(.vertical, 12)
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    art.frame(maxWidth: .infinity, minHeight: 92, maxHeight: shape == .tall ? .infinity : 92)
                    names
                }
                .padding(16)
                .frame(maxHeight: shape == .tall ? .infinity : nil)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .tileSurface(module.hue)
        .accessibilityElement(children: .combine)
    }

    private var names: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(module.title).typeStyle(.headline).foregroundStyle(t.tileInk)
            Text(module.subtitle).typeStyle(.note).foregroundStyle(t.tileInk2)
        }
        .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
    }
}

struct StudioView: View {
    @Environment(\.theme) private var t
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Page("Studio", second: "Art, presets and builds.", root: true) {
            VStack(spacing: Metrics.gap) {
                if typeSize >= .xxLarge {
                    ForEach([StudioModule.canvas, .gild, .cards, .signet]) { link($0) { StudioTile($0) } }
                } else {
                    HStack(spacing: Metrics.gap) {
                        link(.canvas) { StudioTile($0, shape: .tall) }
                        VStack(spacing: Metrics.gap) {
                            link(.gild) { StudioTile($0) }
                            link(.cards) { StudioTile($0) }
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    link(.signet) { StudioTile($0, shape: .wide) }
                }
                link(.alchemy) { _ in question }
                    .accessibilityElement(children: .ignore).accessibilityLabel("Open Alchemy, AI advice chat")
                    .accessibilityHint("Opens the chat without sending a question.").accessibilityAddTraits(.isButton)
            }
        }
    }

    private func link<Label: View>(_ module: StudioModule, @ViewBuilder label: (StudioModule) -> Label) -> some View {
        NavigationLink(value: StudioRoute.module(module)) { label(module) }.buttonStyle(CardButtonStyle())
    }

    /// An example, not a reply and not a sign that a provider is connected.
    private var question: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Text("Alchemy").typeStyle(.headline).foregroundStyle(t.heroInk)
                Text("AI advice").typeStyle(.sub).foregroundStyle(t.heroInk2)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(t.heroInk2)
            }
            VStack(alignment: .leading, spacing: 5) {
                Text("Example question").typeStyle(.note)
                Text("Why is my clock stuck at 9:41?").typeStyle(.title)
            }
            .foregroundStyle(t.inferredInk)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 16).padding(.vertical, 13)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(t.inferredPaper, in: UnevenRoundedRectangle(topLeadingRadius: bubble, bottomLeadingRadius: 4, bottomTrailingRadius: bubble, topTrailingRadius: bubble, style: .continuous))
        }
        .multilineTextAlignment(.leading).padding(16)
        .featureSurface()
    }
    private var bubble: CGFloat { min(t.tileRadius, 20) }
}

extension Theme {
    /// Lilac paper: Assay's own reasoning, and anything an AI wrote or is asked.
    var inferredPaper: Color { isHomage ? .white : palette.map { $0.lightest } ?? Palette.lilac }
    var inferredInk: Color { isHomage ? ink : palette.map { Color(hex: $0.ground) } ?? Palette.ink }
}
