import SwiftUI

// MARK: - Buttons

/// The main action. One per screen.
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.theme) private var t
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .typeStyle(.headline)
            .foregroundStyle(enabled ? t.onPrimary : t.ink2)
            .shadow(color: enabled && t.fontName != nil ? .black.opacity(0.4) : .clear, radius: 0, x: 0, y: t.id == .pinstripe ? -1 : 1)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16).padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background { if enabled { t.pill.fill(t.primary) } else { t.pill.fill(t.soft) } }
            .overlay { t.pill.stroke(edge, lineWidth: 1).allowsHitTesting(false) }
            .contentShape(t.pill)
            .pressed(configuration.isPressed)
    }
    private var edge: Color {
        guard enabled else { return t.edge(0.12) }
        switch t.id {
        case .millennium: return Color(hex: 0x175C10)
        case .pinstripe: return Color(hex: 0x16357A)
        default: return .clear
        }
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    @Environment(\.theme) private var t
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .typeStyle(.headline)
            .foregroundStyle(!enabled ? t.ink2 : configuration.role == .destructive ? t.dangerInk : t.ink)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16).padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background { t.pill.fill(t.quietFill) }
            .overlay { t.pill.stroke(t.quietEdge, lineWidth: 1).allowsHitTesting(false) }
            .contentShape(t.pill)
            .pressed(configuration.isPressed)
    }
}

/// A small capsule for an action inside a card or beside a heading. Its tap area is at least 44 pt tall.
struct SmallButtonStyle: ButtonStyle {
    enum Tone { case quiet, strong, onHero }
    @Environment(\.theme) private var t
    @Environment(\.isEnabled) private var enabled
    var tone: Tone = .quiet
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .typeStyle(.sub).fontWeight(.semibold)
            .foregroundStyle(ink(configuration.role))
            .padding(.horizontal, 15).frame(minHeight: 36)
            .background { t.pill.fill(fill) }
            .overlay { t.pill.stroke(edge, lineWidth: 1).allowsHitTesting(false) }
            .padding(.vertical, 4).contentShape(Rectangle()).padding(.vertical, -4)
            .pressed(configuration.isPressed)
    }
    private func ink(_ role: ButtonRole?) -> Color {
        guard enabled else { return tone == .onHero ? t.heroInk.opacity(0.7) : t.ink2 }
        switch tone {
        case .quiet: return role == .destructive ? t.dangerInk : t.ink
        case .strong: return t.onPrimary
        case .onHero: return Palette.ink
        }
    }
    /// A solid button needs no edge of its own, unless it is off and Increase Contrast is on.
    private var edge: Color {
        if tone == .quiet { return t.quietEdge }
        return enabled || !t.clear ? .clear : tone == .onHero ? t.heroLine : t.cardBorder
    }
    private var fill: AnyShapeStyle {
        switch tone {
        case .quiet: return t.quietFill
        case .strong: return enabled ? t.primary : AnyShapeStyle(t.soft)
        case .onHero: return AnyShapeStyle(enabled ? Palette.paper : Color.white.opacity(0.16))
        }
    }
}

private struct Pressed: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var still
    let down: Bool
    func body(content: Content) -> some View {
        content.opacity(down ? 0.82 : 1).scaleEffect(down && !still ? 0.98 : 1).animation(Motion.press, value: down)
    }
}

extension View {
    func pressed(_ down: Bool) -> some View { modifier(Pressed(down: down)) }
}

/// Whole cards and tiles that are buttons: they dip when touched and keep their own look.
struct CardButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { configuration.label.pressed(configuration.isPressed) }
}

/// One choice in a row of filters.
struct ChipStyle: ButtonStyle {
    @Environment(\.theme) private var t
    let selected: Bool
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .typeStyle(.sub).fontWeight(.semibold).lineLimit(1)
            .foregroundStyle(selected ? t.onPrimary : t.ink)
            .padding(.horizontal, 15).frame(minHeight: 38)
            .background {
                if selected { t.pill.fill(t.primary) } else { t.pill.fill(t.card) }
            }
            .overlay { t.pill.stroke(selected ? .clear : t.cardBorder, lineWidth: 1).allowsHitTesting(false) }
            .padding(.vertical, 3).contentShape(Rectangle())
            .pressed(configuration.isPressed)
            .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Filters that run off the right edge of the page, so it is clear there are more.
struct ChipRow<Content: View>: View {
    private let content: Content
    init(@ViewBuilder content: () -> Content) { self.content = content() }
    var body: some View {
        ScrollView(.horizontal) { HStack(spacing: 8) { content }.padding(.horizontal, Metrics.margin) }
            .scrollIndicators(.hidden).padding(.horizontal, -Metrics.margin).padding(.vertical, -3)
    }
}

// MARK: - Switches

private struct BareSwitchKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues { fileprivate var bareSwitch: Bool { get { self[BareSwitchKey.self] } set { self[BareSwitchKey.self] = newValue } } }
extension View {
    /// Shows only the switch. Its label is still read by VoiceOver.
    func bareSwitch() -> some View { environment(\.bareSwitch, true) }
}

/// A system switch with a readable track. Millennium gets a tick box and Pinstripe an ON/OFF slider.
struct AssayToggleStyle: ToggleStyle {
    @Environment(\.theme) private var t
    @Environment(\.bareSwitch) private var bare
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        switch t.id {
        case .millennium:
            retro(configuration) { TickBox(on: configuration.isOn) }
        case .pinstripe:
            retro(configuration) { OnOffSlider(on: configuration.isOn) }
        default:
            HStack(spacing: 12) {
                if !bare {
                    configuration.label.typeStyle(.body).foregroundStyle(t.ink).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 8)
                }
                Toggle(isOn: configuration.$isOn) { EmptyView() }
                    .toggleStyle(SwitchToggleStyle(tint: Palette.on)).labelsHidden().fixedSize()
            }
            .accessibilityRepresentation { Toggle(configuration).toggleStyle(.switch) }
        }
    }

    private func retro<Control: View>(_ configuration: Configuration, @ViewBuilder control: () -> Control) -> some View {
        let control = control()
        return Button { configuration.isOn.toggle() } label: {
            HStack(spacing: 12) {
                if !bare { configuration.label.typeStyle(.body).foregroundStyle(t.ink).multilineTextAlignment(.leading); Spacer(minLength: 8) }
                control.opacity(enabled ? 1 : 0.45)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation { Toggle(configuration).toggleStyle(.switch) }
    }
}

private struct TickBox: View {
    let on: Bool
    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 23
    var body: some View {
        RoundedRectangle(cornerRadius: 2)
            .fill(LinearGradient(colors: [Color(hex: 0xDCDCD7), .white], startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay { RoundedRectangle(cornerRadius: 2).strokeBorder(Color(hex: 0x1C5180), lineWidth: 1.5) }
            .overlay { if on { Image(systemName: "checkmark").font(.system(size: size * 0.66, weight: .black)).foregroundStyle(Color(hex: 0x21801B)) } }
            .frame(width: size, height: size)
            .padding(10).contentShape(Rectangle()).padding(-10)
    }
}

private struct OnOffSlider: View {
    @Environment(\.accessibilityReduceMotion) private var still
    let on: Bool
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 6, style: .continuous)
        ZStack(alignment: on ? .trailing : .leading) {
            shape.fill(on ? LinearGradient(colors: [Color(hex: 0x1F57C4), Color(hex: 0x4C82E0)], startPoint: .top, endPoint: .bottom)
                          : LinearGradient(colors: [Color(hex: 0xD5D7DB), .white], startPoint: .top, endPoint: .bottom))
            Text(on ? "ON" : "OFF").font(.custom("HelveticaNeue-Bold", fixedSize: 14))
                .foregroundStyle(on ? .white : Color(hex: 0x6A7280)).frame(width: 42).frame(maxWidth: .infinity, alignment: on ? .leading : .trailing)
            shape.fill(LinearGradient(colors: [Color(hex: 0xE8EAED), .white], startPoint: .top, endPoint: .bottom))
                .overlay { shape.strokeBorder(Color(hex: 0x8E949E), lineWidth: 1) }.frame(width: 38)
        }
        .frame(width: 82, height: 29)
        .overlay { shape.strokeBorder(Color(hex: 0x7B828D), lineWidth: 1) }
        .animation(still ? nil : Motion.press, value: on)
        .padding(.vertical, 8).contentShape(Rectangle()).padding(.vertical, -8)
    }
}

// MARK: - Search

struct SearchField: View {
    @Environment(\.theme) private var t
    let prompt: String
    @Binding var text: String
    @FocusState private var focused: Bool
    init(_ prompt: String, text: Binding<String>) { self.prompt = prompt; _text = text }
    var body: some View {
        HStack(spacing: 9) {
            Image(systemName: "magnifyingglass").font(.body.weight(.medium)).foregroundStyle(t.ink2).accessibilityHidden(true)
            TextField(prompt, text: $text, prompt: Text(prompt).foregroundStyle(t.ink2))
                .typeStyle(.body).foregroundStyle(t.ink).focused($focused)
                .textInputAutocapitalization(.never).autocorrectionDisabled().submitLabel(.search)
            if !text.isEmpty {
                Button { text = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(t.ink2).frame(width: 36, height: 44).contentShape(Rectangle()) }
                    .buttonStyle(.plain).padding(.trailing, -10).accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 15).frame(minHeight: 48)
        .background { t.pill.fill(t.card) }
        .overlay { t.pill.stroke(focused ? t.focusEdge : t.cardBorder, lineWidth: 1).allowsHitTesting(false) }
        .contentShape(Rectangle()).onTapGesture { focused = true }
    }
}

// MARK: - Notices and empty states

/// One look for every outcome message, so a failure can't be mistaken for a success.
struct Notice: View {
    enum Kind { case info, success, caution, problem }
    @Environment(\.theme) private var t
    let kind: Kind, title: String, detail: String?
    init(_ kind: Kind, _ title: String, detail: String? = nil) { self.kind = kind; self.title = title; self.detail = detail }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            NoticeMark(kind: kind)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).typeStyle(.headline).foregroundStyle(t.ink)
                if let detail { Text(detail).typeStyle(.sub).foregroundStyle(t.ink2) }
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}

extension Notice {
    /// For the result of something the person just did. VoiceOver is still on the button that caused it, and the notice may be further
    /// down the page, so it is read out and brought into view. Standing facts don't need this.
    func outcome() -> some View { modifier(Outcome(words: [title, detail].compactMap { $0 }.joined(separator: ". "))) }
}

private struct Outcome: ViewModifier {
    @Environment(\.bringIntoView) private var bringIntoView
    let words: String
    @State private var spot = UUID()
    @State private var said: String?

    func body(content: Content) -> some View {
        // In a stack of its own: iOS 17 can't scroll to an id that sits directly on a slab's row.
        VStack(alignment: .leading, spacing: 0) { content.id(spot) }.task(id: words) {
            // Coming back to the page is not news.
            guard said != words else { return }
            // It has its place on the page a moment after it appears.
            try? await Task.sleep(for: .milliseconds(80))
            guard !Task.isCancelled else { return }
            said = words
            Voice.say(words)
            bringIntoView?(spot)
        }
    }
}

private struct BringIntoView: EnvironmentKey { static let defaultValue: ((UUID) -> Void)? = nil }
extension EnvironmentValues {
    /// Scrolls the page to an outcome. Nil in a pinned bar, which is always in view.
    var bringIntoView: ((UUID) -> Void)? { get { self[BringIntoView.self] } set { self[BringIntoView.self] = newValue } }
}
extension View {
    /// Set once, by `Page`.
    func onOutcome(_ show: @escaping (UUID) -> Void) -> some View { environment(\.bringIntoView, show) }
}

struct NoticeMark: View {
    @Environment(\.theme) private var t
    let kind: Notice.Kind
    @ScaledMetric(relativeTo: .headline) private var size: CGFloat = 26
    var body: some View {
        ZStack {
            switch kind {
            case .info: StampShape.oval.stroke(t.ink2, lineWidth: 1.5); sign("info", t.ink)
            case .success: StampShape.cut.fill(Palette.mintDeep); sign("checkmark", Color(hex: 0x06281A))
            case .caution: StampShape.cut.fill(Palette.butterDeep); sign("exclamationmark", Color(hex: 0x2A1F00))
            case .problem: StampShape.lozenge.fill(Palette.peachDeep); sign("xmark", Color(hex: 0x2E0F00))
            }
        }
        .frame(width: size, height: size).accessibilityHidden(true)
    }
    private func sign(_ name: String, _ colour: Color) -> some View {
        Image(systemName: name).font(.system(size: size * 0.44, weight: .bold)).foregroundStyle(colour)
    }
}

/// An empty place, drawn as an outline that hasn't been filled in yet.
struct EmptyPlate<Actions: View>: View {
    @Environment(\.theme) private var t
    let title: String, second: String?, detail: String?, actions: Actions
    init(_ title: String, second: String? = nil, detail: String? = nil, @ViewBuilder actions: () -> Actions) {
        self.title = title; self.second = second; self.detail = detail; self.actions = actions()
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            PageHeading(title, second: second, role: .section)
            if let detail { Text(detail).typeStyle(.sub).foregroundStyle(t.ink2).fixedSize(horizontal: false, vertical: true) }
            actions
        }
        .padding(20).frame(maxWidth: .infinity, alignment: .leading)
        .overlay { RoundedRectangle(cornerRadius: t.listCorner, style: .continuous).strokeBorder(t.ink2.opacity(0.55), style: StrokeStyle(lineWidth: 1.2, dash: [5, 4])).allowsHitTesting(false) }
    }
}
extension EmptyPlate where Actions == EmptyView {
    init(_ title: String, second: String? = nil, detail: String? = nil) { self.init(title, second: second, detail: detail) { EmptyView() } }
}

/// Work in progress, always with the name of the step.
struct WorkingRow: View {
    @Environment(\.theme) private var t
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        HStack(spacing: 12) { ProgressView().tint(t.ink); Text(text).typeStyle(.body).foregroundStyle(t.ink).contentTransition(.opacity) }
            .accessibilityElement(children: .combine)
    }
}
