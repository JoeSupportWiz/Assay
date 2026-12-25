import SwiftUI

enum Metrics {
    static let margin: CGFloat = 20
    static let gap: CGFloat = 12
    static let section: CGFloat = 28
    /// Row padding inside a slab. A one-line row comes out at 52 pt.
    static let rowH: CGFloat = 16, rowV: CGFloat = 11, rowMin: CGFloat = 30
    /// Where row text starts when the row has a glyph.
    static let glyphInset: CGFloat = 54
}

// MARK: - Page

/// The frame every screen shares: themed ground, 20 pt margins and one two-line heading.
/// The first line names the screen. The second line is a fact about it, never a slogan.
struct Page<Content: View>: View {
    @Environment(\.theme) private var t
    private let title: String
    private let second: String?
    private let hue: ModuleHue?
    private let art: ToolArt.Subject?
    private let root: Bool
    private let heading: Bool
    private let desk: CGFloat
    private let content: Content
    @State private var under = Under.heading

    /// What has reached the navigation bar.
    private enum Under { case heading, field, page }

    /// - Parameters:
    ///   - hue: gives the page the module's own colour behind its heading.
    ///   - art: the tool's drawing, standing beside its heading.
    ///   - root: a tab's first page. It has no navigation bar.
    ///   - heading: pass false when the content brings its own.
    ///   - desk: how far the module's colour runs down behind the first thing on the page, for tools whose work lies on it.
    init(_ title: String, second: String? = nil, hue: ModuleHue? = nil, art: ToolArt.Subject? = nil, root: Bool = false, heading: Bool = true,
         desk: CGFloat = 0, @ViewBuilder content: () -> Content) {
        self.title = title; self.second = second; self.hue = hue; self.art = art; self.root = root; self.heading = heading; self.desk = desk; self.content = content()
    }

    /// Themes without a colour field have no desk to lie on.
    private var reach: CGFloat { hue.flatMap { t.field($0) } == nil ? 0 : desk }
    /// What the navigation bar stands on: the module's colour for as long as it reaches up that far, then the page's own.
    private var ground: Color { (under == .page ? nil : hue.flatMap { t.field($0) }) ?? t.bg }

    var body: some View {
        let named = under != .heading || t.isHomage || !heading
        ScrollViewReader { proxy in
            ScrollView {
                // The homage themes tint what sits in the bar differently from what sits on the page.
                page.tint(t.accentColor)
                    .overlay(alignment: .top) { TabGround() }
                    .overlay(alignment: .top) { BarGround(color: ground, root: root) }
                    .onOutcome { spot in withAnimation(Motion.settle) { proxy.show(spot) } }
                    .previewScroll(proxy)
            }
            .scrollDismissesKeyboard(.interactively)
            .plainEdges()
        }
        .pageControls()
        .background(ThemedBackground())
        .modifier(PageTop(title: title, root: root))
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(root ? .hidden : .automatic, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .principal) {
                BarTitle(title).opacity(named ? 1 : 0).accessibilityHidden(!named).accessibilityAddTraits(.isHeader)
            }
        }
    }

    private var page: some View {
        VStack(alignment: .leading, spacing: Metrics.section) {
            if heading {
                head.onGeometryChange(for: Under.self) { [reach] in
                    let end = $0.frame(in: .scrollView).maxY
                    return end - reach >= 12 ? .heading : end >= -16 ? .field : .page
                } action: { now in withAnimation(.easeOut(duration: 0.18)) { under = now } }
            }
            // Built the same way with and without a desk, so a new look keeps what is unfolded, scrolled or typed.
            VStack(alignment: .leading, spacing: Metrics.section) { content }.padding(.top, reach > 0 ? -(reach + Metrics.section) : 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Metrics.margin)
        .padding(.top, t.isHomage ? 16 : root ? 10 : 2)
        .padding(.bottom, Metrics.section)
    }

    @ViewBuilder private var head: some View {
        if hue != nil || art != nil {
            ToolHeading(title: title, second: second, hue: hue ?? .lilac, art: art, desk: reach).padding(.horizontal, -Metrics.margin)
        } else if t.isHomage {
            // The title bar already carries the name.
            if let second { PageHeading(second, role: .section) }
        } else {
            PageHeading(title, second: second)
        }
    }
}

extension View {
    /// Control styles shared by pages and sheets.
    func pageControls() -> some View {
        toggleStyle(AssayToggleStyle()).disclosureGroupStyle(RowDisclosureStyle())
    }

    /// iOS 26 washes out whatever is under a bar, colour included. `BarGround` and `TabGround` do that job here.
    @ViewBuilder fileprivate func plainEdges() -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26, *) { scrollEdgeEffectHidden(true, for: .vertical) } else { self }
        #else
        self
        #endif
    }
}

private extension ScrollViewProxy {
    /// Moves the page only as far as the result needs. Before iOS 18 the result goes to the middle, well clear of the pinned button.
    func show(_ spot: UUID) {
        if #available(iOS 18, *) { scrollTo(spot) } else { scrollTo(spot, anchor: .center) }
    }
}

/// Every sheet: its own navigation bar on the theme's ground.
struct SheetPage<Content: View>: View {
    @Environment(\.theme) private var t
    private let content: Content
    init(@ViewBuilder content: () -> Content) { self.content = content() }
    var body: some View {
        NavigationStack { content }
            .tint(t.barTint)
            .environment(\.statusBarHeight, 0)
            .environment(\.pageEnd, .screen)
            .presentationDragIndicator(.visible)
    }
}

/// Two lines, ink then grey. The signature heading.
struct PageHeading: View {
    @Environment(\.theme) private var t
    let title: String
    let second: String?
    var role: TypeRole = .display
    init(_ title: String, second: String? = nil, role: TypeRole = .display) { self.title = title; self.second = second; self.role = role }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).foregroundStyle(t.ink)
            if let second { Text(second).foregroundStyle(t.ink2).contentTransition(.opacity) }
        }
        .typeStyle(role)
        .engraved(t)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

extension View {
    /// Pinstripe headings sit in the metal with a one-point highlight below them.
    @ViewBuilder func engraved(_ t: Theme) -> some View {
        if t.id == .pinstripe { shadow(color: .white.opacity(0.75), radius: 0, x: 0, y: 1) } else { self }
    }
}

/// A module's own colour and object, carried from its Studio tile to the top of its screen.
private struct ToolHeading: View {
    @Environment(\.theme) private var t
    @Environment(\.dynamicTypeSize) private var typeSize
    let title: String, second: String?, hue: ModuleHue, art: ToolArt.Subject?, desk: CGFloat

    var body: some View {
        let field = t.field(hue)
        HStack(alignment: .bottom, spacing: 8) {
            VStack(alignment: .leading, spacing: 4) {
                if t.isHomage {
                    if let second { Text(second).typeStyle(.section).foregroundStyle(t.ink).engraved(t) }
                } else {
                    Text(title).typeStyle(.display).foregroundStyle(t.isDark ? Palette.paper : t.ink)
                    if let second { Text(second).typeStyle(.sub).foregroundStyle(field == nil ? t.ink2 : t.tileInk2).contentTransition(.opacity) }
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            if let art, !typeSize.isAccessibilitySize {
                ToolArt(art, on: field == nil ? nil : hue).frame(width: 138, height: 118).padding(.trailing, -4)
            }
        }
        .padding(.horizontal, Metrics.margin).padding(.top, field == nil ? 0 : 6).padding(.bottom, field == nil ? 0 : 18 + desk)
        .frame(maxWidth: .infinity, minHeight: field == nil || desk > 0 ? 0 : 128, alignment: .bottomLeading)
        .background(alignment: .bottom) {
            // Runs up past the navigation bar and stays put when the page is pulled down.
            if let field { Rectangle().fill(field).frame(height: 1400) }
        }
    }
}

// MARK: - Top of the page

private struct StatusBarHeight: EnvironmentKey { static let defaultValue: CGFloat = 0 }
private struct PageWidth: EnvironmentKey { static let defaultValue: CGFloat = 375 }
private struct PageEndKey: EnvironmentKey { static let defaultValue = PageEnd.screen }
extension EnvironmentValues {
    /// Width of the window, for drawings that grow with the phone.
    var pageWidth: CGFloat { get { self[PageWidth.self] } set { self[PageWidth.self] = newValue } }
    /// Height of the system status bar. Zero inside a sheet.
    var statusBarHeight: CGFloat { get { self[StatusBarHeight.self] } set { self[StatusBarHeight.self] = newValue } }
    var pageEnd: PageEnd { get { self[PageEndKey.self] } set { self[PageEndKey.self] = newValue } }
}

/// The title in a navigation bar, white and engraved on the homage themes' own bars.
struct BarTitle: View {
    @Environment(\.theme) private var t
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text).typeStyle(.headline).lineLimit(1).foregroundStyle(t.isHomage ? .white : t.ink)
            .shadow(color: t.isHomage ? .black.opacity(0.45) : .clear, radius: 0, x: t.id == .millennium ? 1 : 0, y: t.id == .pinstripe ? -1 : 1)
    }
}

/// Draws the homage themes' title bars. The other themes leave the bar to iOS.
/// The page is built the same way in every look, so it stays scrolled and filled in when the look changes.
private struct PageTop: ViewModifier {
    @Environment(\.theme) private var t
    let title: String
    let root: Bool

    func body(content: Content) -> some View {
        let painted = t.isHomage && !root
        content
            .safeAreaInset(edge: .top, spacing: 0) { if t.isHomage, root { bar } }
            .overlay(alignment: .top) { if painted { SystemBarCover() } }
            // iOS 17 and 18 lay their own pale bar over the painted one once the page scrolls.
            .toolbarBackground(painted ? .hidden : .automatic, for: .navigationBar)
    }

    private var bar: some View {
        HStack(spacing: 8) {
            if t.id == .millennium { FoldMark().fill(.white).frame(width: 13, height: 19).accessibilityHidden(true) }
            BarTitle(title)
        }
        .frame(maxWidth: .infinity, alignment: t.id == .millennium ? .leading : .center)
        .padding(.horizontal, 14).frame(height: 46)
        .background { TitleBar() }
        .background { StatusFill().ignoresSafeArea(edges: .top) }
        .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
    }
}

/// The page's own ground at the top of the screen. Rows fade out beneath it, as they do above the main action.
/// iOS only blurs them, which leaves a dark title on a dark card.
/// It lies on the page and holds still while the page moves. iOS picks the clock's colour from the page alone, so a ground laid over the page would not count.
private struct BarGround: View {
    @Environment(\.theme) private var t
    @Environment(\.statusBarHeight) private var statusBar
    let color: Color
    let root: Bool
    var body: some View {
        // The fade reaches up into the bar, or down into the space above a first page's heading.
        // The clock on a phone with a Home button sits close to the edge, so there it starts lower.
        let up = t.isHomage ? 0 : root ? min(8, statusBar * 0.2) : 16, down: CGFloat = root && !t.isHomage ? 10 : 0
        VStack(spacing: 0) {
            color.frame(height: 240)
            LinearGradient(colors: [color, color.opacity(0)], startPoint: .top, endPoint: .bottom).frame(height: up + down)
        }
        .frame(height: 0, alignment: .bottom)
        .offset(y: down)
        .visualEffect { ground, place in ground.offset(y: -place.frame(in: .scrollView).minY) }
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}

/// What lies below a page: nothing, the tab bar, or its main action with the tab bar beneath.
enum PageEnd { case screen, tabBar, action }

/// The page's own ground under the tab bar. Rows fade out beneath it, as they do above the main action.
/// From iOS 26 the bar is glass and turns dark over a dark card, in a light theme too. The name of the tab you are on is dark there, and would be gone.
/// It lies on the page and holds still for the same reason as `BarGround`: iOS looks at the page, not at what is laid over it.
private struct TabGround: View {
    @Environment(\.pageEnd) private var end
    var body: some View {
        if #available(iOS 26, *), end != .screen {
            // Under a main action, that bar's own ground has taken over by 10 pt down.
            let bare = end == .tabBar, fade: CGFloat = bare ? 22 : 0, start: CGFloat = bare ? -22 : 10
            let screen = UIScreen.main.bounds.height
            ThemedBackground().frame(height: 262)
                .mask {
                    VStack(spacing: 0) {
                        LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: fade)
                        Color.black
                    }
                }
                .frame(height: 0, alignment: .top)
                .visualEffect { ground, place in
                    let end = (place.bounds(of: .scrollView)?.height ?? 0) - place.frame(in: .scrollView).minY
                    // While someone types, the page ends at the keyboard and there is no tab bar to stand under.
                    let typing = bare && place.frame(in: .global).minY + end < screen - 160
                    return ground.offset(y: end + (typing ? screen : start))
                }
                .allowsHitTesting(false).accessibilityHidden(true)
        }
    }
}

/// Sits under the system's navigation bar, whatever height iOS gives it.
private struct SystemBarCover: View {
    @Environment(\.statusBarHeight) private var statusBar
    var body: some View {
        GeometryReader { proxy in
            let top = proxy.safeAreaInsets.top, status = min(statusBar, top)
            StatusFill().frame(height: status + 10).offset(y: -top)
            TitleBar().frame(height: top - status).offset(y: status - top)
        }
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}

private struct TitleBar: View {
    @Environment(\.theme) private var t
    var body: some View {
        let corner: CGFloat = t.id == .millennium ? 8 : 0
        UnevenRoundedRectangle(topLeadingRadius: corner, topTrailingRadius: corner)
            .fill(t.titleBar ?? AnyShapeStyle(t.card))
            .overlay(alignment: .top) { if t.id == .pinstripe { Rectangle().fill(.white.opacity(0.35)).frame(height: 1) } }
            .overlay(alignment: .bottom) { Rectangle().fill(t.titleEdge).frame(height: 1) }
    }
}

/// Behind the clock: brushed silver in Pinstripe, the page itself in Millennium. Both keep iOS's dark status text readable.
private struct StatusFill: View {
    @Environment(\.theme) private var t
    var body: some View {
        if t.id == .pinstripe {
            LinearGradient(colors: [Color(hex: 0xF4F6F8), Color(hex: 0xC3CAD2)], startPoint: .top, endPoint: .bottom)
        } else {
            t.bg
        }
    }
}

// MARK: - Slab: a grouped sheet of rows

/// A titled group. Rows inside get equal padding, a full-width tap area and a hairline between them.
struct Slab<Content: View>: View {
    private let title: String?
    private let note: String?
    private let demo: Bool
    private let content: Content

    init(_ title: String? = nil, note: String? = nil, demo: Bool = false, @ViewBuilder content: () -> Content) {
        self.title = title; self.note = note; self.demo = demo; self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let title {
                HStack(spacing: 8) { SectionTitle(title); if demo { DemoStamp() } }.padding(.bottom, 10)
            }
            SlabRows { content }.slabSurface()
            if let note { NoteText(note).padding(.top, 9) }
        }
    }
}

struct SectionTitle: View {
    @Environment(\.theme) private var t
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text).typeStyle(.section).foregroundStyle(t.sectionInk).engraved(t)
            .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
    }
}

/// The honest small print. Ink 2, never lighter: it carries the promises.
struct NoteText: View {
    @Environment(\.theme) private var t
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text).typeStyle(.note).foregroundStyle(t.ink2).lineSpacing(1.5)
            .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct HairlineInset: _ViewTraitKey { static var defaultValue: CGFloat { Metrics.rowH } }
private struct FlushRow: _ViewTraitKey { static var defaultValue: Bool { false } }

extension View {
    /// Where the hairline under this row starts.
    func hairline(from inset: CGFloat) -> some View { _trait(HairlineInset.self, inset) }
    /// Removes the row's own padding, for artwork that runs to the edge of the slab.
    func flushRow() -> some View { _trait(FlushRow.self, true) }
}

/// Lays out rows without a surface. Use `Slab` unless the surface is custom.
struct SlabRows<Content: View>: View {
    private let content: Content
    init(@ViewBuilder content: () -> Content) { self.content = content() }
    var body: some View {
        _VariadicView.Tree(SlabLayout()) { content }.buttonStyle(RowButtonStyle())
    }
}

private struct SlabLayout: _VariadicView_UnaryViewRoot {
    @ViewBuilder func body(children: _VariadicView.Children) -> some View {
        let last = children.last?.id
        VStack(alignment: .leading, spacing: 0) {
            ForEach(children) { child in
                let flush = child[FlushRow.self]
                child
                    .frame(maxWidth: .infinity, minHeight: flush ? 0 : Metrics.rowMin, alignment: .leading)
                    .padding(.horizontal, flush ? 0 : Metrics.rowH)
                    .padding(.vertical, flush ? 0 : Metrics.rowV)
                if child.id != last { Hairline().padding(.leading, child[HairlineInset.self]) }
            }
        }
    }
}

struct Hairline: View {
    @Environment(\.theme) private var t
    @Environment(\.displayScale) private var scale
    var body: some View { Rectangle().fill(t.line).frame(height: 1 / max(scale, 1)).accessibilityHidden(true) }
}

// MARK: - Rows

/// Press feedback that fills the whole row, not just its text.
struct RowButtonStyle: ButtonStyle {
    @Environment(\.theme) private var t
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .typeStyle(.body)
            .foregroundStyle(!enabled ? t.ink2 : configuration.role == .destructive ? t.dangerInk : t.ink)
            .frame(maxWidth: .infinity, minHeight: Metrics.rowMin, alignment: .leading)
            .padding(.horizontal, Metrics.rowH).padding(.vertical, Metrics.rowV)
            .background(t.ink.opacity(configuration.isPressed ? 0.07 : 0))
            .contentShape(Rectangle())
            .padding(.horizontal, -Metrics.rowH).padding(.vertical, -Metrics.rowV)
    }
}

enum Glyph: Equatable {
    /// A Fold glyph, for Assay's own places and tools.
    case fold(String)
    /// An SF Symbol, for ordinary system actions.
    case symbol(String)
}

struct GlyphView: View {
    let glyph: Glyph
    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 24
    init(_ glyph: Glyph) { self.glyph = glyph }
    var body: some View {
        Group {
            switch glyph {
            case .fold(let name): Image("fold-" + name).renderingMode(.template).resizable().scaledToFit().frame(width: size, height: size)
            case .symbol(let name): Image(systemName: name).font(.system(size: size * 0.78, weight: .regular))
            }
        }
        .frame(width: size + 2, height: size + 2).accessibilityHidden(true)
    }
}

/// Standard row content: glyph, title, one line of detail, and a value on the right.
struct RowLabel: View {
    enum Accessory { case none, chevron, external }
    @Environment(\.theme) private var t
    @Environment(\.dynamicTypeSize) private var typeSize
    let title: String
    var detail: String? = nil
    var glyph: Glyph? = nil
    var value: String? = nil
    var accessory: Accessory = .none

    init(_ title: String, detail: String? = nil, glyph: Glyph? = nil, value: String? = nil, accessory: Accessory = .none) {
        self.title = title; self.detail = detail; self.glyph = glyph; self.value = value; self.accessory = accessory
    }

    var body: some View {
        HStack(spacing: Metrics.gap) {
            if let glyph { GlyphView(glyph) }
            VStack(alignment: .leading, spacing: 2) {
                Text(title).typeStyle(.body)
                if let detail { Text(detail).typeStyle(.sub).foregroundStyle(t.ink2) }
                if typeSize.isAccessibilitySize { figure }
            }
            .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            if !typeSize.isAccessibilitySize { figure.multilineTextAlignment(.trailing) }
            switch accessory {
            case .none: EmptyView()
            case .chevron: Chevron()
            case .external: Chevron(symbol: "arrow.up.forward")
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// On the right, or below the words once the text is too large for both side by side.
    @ViewBuilder private var figure: some View {
        if let value { Text(value).typeStyle(.body).foregroundStyle(t.ink2).monospacedDigit() }
    }
}

/// A picture beside its words, or above them once the text is too large to share the line.
struct PictureLine<Content: View>: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let spacing: CGFloat, content: Content
    init(spacing: CGFloat = Metrics.gap, @ViewBuilder content: () -> Content) { self.spacing = spacing; self.content = content() }
    var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10)) : AnyLayout(HStackLayout(spacing: spacing))
        layout { content }
    }
}

struct Chevron: View {
    @Environment(\.theme) private var t
    var symbol = "chevron.right"
    var body: some View { Image(systemName: symbol).font(.footnote.weight(.semibold)).foregroundStyle(t.ink3).accessibilityHidden(true) }
}

/// A row that opens a screen registered with `navigationDestination(for:)`.
struct RowLink<Value: Hashable>: View {
    let value: Value, label: RowLabel, inset: CGFloat
    init(_ title: String, detail: String? = nil, glyph: Glyph? = nil, trailing: String? = nil, to value: Value) {
        self.value = value
        label = RowLabel(title, detail: detail, glyph: glyph, value: trailing, accessory: .chevron)
        inset = glyph == nil ? Metrics.rowH : Metrics.glyphInset
    }
    var body: some View { NavigationLink(value: value) { label }.hairline(from: inset) }
}

/// A row that opens a screen given right here.
struct RowPush<Destination: View>: View {
    let label: RowLabel, inset: CGFloat, destination: Destination
    init(_ title: String, detail: String? = nil, glyph: Glyph? = nil, trailing: String? = nil, @ViewBuilder destination: () -> Destination) {
        label = RowLabel(title, detail: detail, glyph: glyph, value: trailing, accessory: .chevron)
        inset = glyph == nil ? Metrics.rowH : Metrics.glyphInset
        self.destination = destination()
    }
    var body: some View { NavigationLink { destination } label: { label }.hairline(from: inset) }
}

/// A row that does something, with its verb in a small capsule on the right so it can't be mistaken for text.
/// At the largest text sizes the capsule stands below the words, so neither has to break.
struct RowAction: View {
    @Environment(\.theme) private var t
    @Environment(\.isEnabled) private var enabled
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var isAsking = false
    let title: String, detail: String?, glyph: Glyph?, verb: String
    var role: ButtonRole? = nil
    let question: RowQuestion?, action: () -> Void
    init(_ title: String, detail: String? = nil, glyph: Glyph? = nil, verb: String, role: ButtonRole? = nil, asking question: RowQuestion? = nil, action: @escaping () -> Void) {
        self.title = title; self.detail = detail; self.glyph = glyph; self.verb = verb; self.role = role; self.question = question; self.action = action
    }
    var body: some View {
        let large = typeSize.isAccessibilitySize
        let layout = large ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10)) : AnyLayout(HStackLayout(spacing: Metrics.gap))
        // The role colours the verb alone. The words beside it say how things are, and that is no warning.
        Button { if question == nil { action() } else { isAsking = true } } label: {
            layout {
                RowLabel(title, detail: detail, glyph: glyph)
                Text(verb).typeStyle(.sub).fontWeight(.semibold)
                    .foregroundStyle(role == .destructive ? t.dangerInk : enabled ? t.ink : t.ink2)
                    .padding(.horizontal, 14).padding(.vertical, 7)
                    .background(t.ink.opacity(enabled ? 0.08 : 0.04), in: t.pill)
                    .overlay { t.pill.stroke(t.edge(0), lineWidth: 1) }
                    .fixedSize(horizontal: !large, vertical: true)
                    .asking(question, isPresented: $isAsking, action: action)
            }
        }
        .hairline(from: glyph == nil ? Metrics.rowH : Metrics.glyphInset)
        .accessibilityLabel(detail.map { "\(verb), \(title), \($0)" } ?? "\(verb), \(title)")
        .previewAsk($isAsking, when: question != nil)
    }
}

/// A row that removes something: red words and no capsule. It always asks first.
struct RowRemove: View {
    @State private var isAsking = false
    let title: String, glyph: Glyph?, question: RowQuestion, action: () -> Void
    init(_ title: String, glyph: Glyph? = nil, asking question: RowQuestion, action: @escaping () -> Void) {
        self.title = title; self.glyph = glyph; self.question = question; self.action = action
    }
    var body: some View {
        Button(role: .destructive) { isAsking = true } label: {
            HStack(spacing: Metrics.gap) {
                if let glyph { GlyphView(glyph) }
                Text(title).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    .asking(question, isPresented: $isAsking, action: action)
                Spacer(minLength: 0)
            }
        }
        .hairline(from: glyph == nil ? Metrics.rowH : Metrics.glyphInset)
        .previewAsk($isAsking)
    }
}

/// What a row asks before it acts. `verb` is the answer that goes ahead.
struct RowQuestion {
    let title: String, message: String, verb: String
    var role: ButtonRole? = .destructive
}

private extension View {
    /// Goes on the words that were tapped and not on their row, because that is where iOS 26 opens the question from.
    func asking(_ question: RowQuestion?, isPresented: Binding<Bool>, action: @escaping () -> Void) -> some View {
        confirmationDialog(question?.title ?? "", isPresented: isPresented, titleVisibility: .visible) {
            Button(question?.verb ?? "", role: question?.role, action: action)
            Button("Cancel", role: .cancel) { }
        } message: { Text(question?.message ?? "") }
    }
}

/// One option out of several. The chosen one is marked by shape as well as by weight.
struct ChoiceRow: View {
    let title: String, detail: String?, glyph: Glyph?, selected: Bool, action: () -> Void
    init(_ title: String, detail: String? = nil, glyph: Glyph? = nil, selected: Bool, action: @escaping () -> Void) {
        self.title = title; self.detail = detail; self.glyph = glyph; self.selected = selected; self.action = action
    }
    var body: some View {
        Button(action: action) {
            HStack(spacing: Metrics.gap) {
                RowLabel(title, detail: detail, glyph: glyph)
                ChoiceMark(selected: selected)
            }
        }
        .hairline(from: glyph == nil ? Metrics.rowH : Metrics.glyphInset)
        .accessibilityElement(children: .combine).accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }
}

struct ChoiceMark: View {
    @Environment(\.theme) private var t
    let selected: Bool
    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 24
    var body: some View {
        ZStack {
            if selected {
                Circle().fill(t.primary)
                Image(systemName: "checkmark").font(.system(size: size * 0.46, weight: .bold)).foregroundStyle(t.onPrimary)
            } else {
                Circle().strokeBorder(t.ink3, lineWidth: 1.5)
            }
        }
        .frame(width: size, height: size).accessibilityHidden(true)
    }
}

/// One stage of something that happens in order. A passed step only says it was reached: how it went is said in words, or on the receipt.
struct StepRow: View {
    /// `current` is waiting for the person, `working` for the app.
    enum Stage { case waiting, current, working, passed }
    @Environment(\.theme) private var t
    let title: String, detail: String?, stage: Stage
    init(_ title: String, detail: String? = nil, _ stage: Stage) { self.title = title; self.detail = detail; self.stage = stage }

    var body: some View {
        HStack(spacing: 14) {
            Group {
                switch stage {
                case .waiting: Circle().strokeBorder(t.ink3, lineWidth: 1.5).frame(width: 13, height: 13)
                case .current: Circle().strokeBorder(t.ink, lineWidth: 4).frame(width: 15, height: 15)
                case .working: ProgressView().tint(t.ink)
                case .passed: Circle().fill(t.ink).frame(width: 13, height: 13)
                }
            }
            .frame(width: 24, height: 24).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).typeStyle(.body).fontWeight(stage == .current ? .semibold : nil).foregroundStyle(stage == .waiting ? t.ink2 : t.ink)
                if let detail { Text(detail).typeStyle(.sub).foregroundStyle(t.ink2) }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue(stage == .waiting ? "Waiting" : stage == .passed ? "Done" : stage == .working ? "In progress" : "Next")
        .hairline(from: Metrics.glyphInset)
    }
}

/// Name on the left, value on the right. When the two don't fit on one line the value moves below, in full.
struct ValueRow: View {
    @Environment(\.theme) private var t
    let label: String, value: String
    var evidence: Evidence? = nil
    var mono = false

    init(_ label: String, _ value: String, evidence: Evidence? = nil, mono: Bool = false) {
        self.label = label; self.value = value; self.evidence = evidence; self.mono = mono
    }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: 12) { name.lineLimit(1); Spacer(minLength: 8); amount(.mono).lineLimit(1) }
            // In one piece for as long as it can be, if need be smaller: iOS breaks a long key with a hyphen that isn't part of it.
            if mono { below(.mono, lines: 1) }
            if mono { below(.monoSmall, lines: 1) }
            below(.mono, lines: nil)
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue(evidence?.word ?? "")
    }

    private var name: some View {
        HStack(spacing: 7) {
            if let evidence { EvidenceMark(evidence).foregroundStyle(t.ink) }
            Text(label).typeStyle(.body).foregroundStyle(evidence == nil ? t.ink : t.ink2)
        }
    }
    private func below(_ style: TypeRole, lines: Int?) -> some View {
        VStack(alignment: .leading, spacing: 3) { name; amount(style).lineLimit(lines) }.frame(maxWidth: .infinity, alignment: .leading)
    }
    private func amount(_ style: TypeRole) -> some View {
        Text(value).typeStyle(mono ? style : .body).foregroundStyle(evidence == nil ? t.ink2 : t.ink).monospacedDigit().textSelection(.enabled)
    }
}

/// Keeps a field's name visible after it is filled in.
struct FieldRow<Field: View>: View {
    @Environment(\.theme) private var t
    let label: String, hint: String?, field: Field
    init(_ label: String, hint: String? = nil, @ViewBuilder field: () -> Field) { self.label = label; self.hint = hint; self.field = field() }
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label).typeStyle(.note).foregroundStyle(t.ink2).accessibilityHidden(true)
            field.typeStyle(.body).foregroundStyle(t.ink)
            if let hint { Text(hint).typeStyle(.note).foregroundStyle(t.ink2).fixedSize(horizontal: false, vertical: true) }
        }
        .padding(.vertical, 1)
    }
}

/// A picker with its name on the left and its menu on the right, as in a system list.
struct PickerRow<Selection: Hashable, Options: View>: View {
    @Environment(\.theme) private var t
    let label: String
    @Binding var selection: Selection
    let options: Options
    init(_ label: String, selection: Binding<Selection>, @ViewBuilder options: () -> Options) {
        self.label = label; _selection = selection; self.options = options()
    }
    var body: some View {
        HStack(spacing: 8) {
            Text(label).typeStyle(.body).foregroundStyle(t.ink).fixedSize(horizontal: false, vertical: true).accessibilityHidden(true)
            Spacer(minLength: 4)
            Picker(label, selection: $selection) { options }.pickerStyle(.menu).labelsHidden().tint(t.ink2).padding(.trailing, -10).padding(.vertical, -4)
        }
    }
}

struct RowDisclosureStyle: DisclosureGroupStyle {
    @Environment(\.theme) private var t
    func makeBody(configuration: Configuration) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Button { withAnimation(Motion.settle) { configuration.isExpanded.toggle() } } label: {
                HStack {
                    configuration.label.multilineTextAlignment(.leading)
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.down").font(.footnote.weight(.semibold)).foregroundStyle(t.ink3)
                        .rotationEffect(.degrees(configuration.isExpanded ? 180 : 0)).accessibilityHidden(true)
                }
            }
            .accessibilityValue(configuration.isExpanded ? "Expanded" : "Collapsed")
            if configuration.isExpanded { configuration.content.padding(.top, 14).frame(maxWidth: .infinity, alignment: .leading) }
        }
    }
}

// MARK: - Pinned action

/// The main action, always within reach. Rows fade out beneath it instead of being cut by a bar.
struct PinnedBar<Content: View>: View {
    @Environment(\.theme) private var t
    /// A bar that asks something is a page of its own: a hairline ends the one above it.
    private let docked: Bool
    private let content: Content
    init(docked: Bool = false, @ViewBuilder content: () -> Content) { self.docked = docked; self.content = content() }
    var body: some View {
        VStack(spacing: 8) { content }
            // A bar can't scroll, so at the very largest sizes it stops growing and leaves the page its room.
            .dynamicTypeSize(...DynamicTypeSize.accessibility2)
            .tint(t.accentColor)
            .padding(.horizontal, Metrics.margin).padding(.top, docked ? 18 : 12).padding(.bottom, 10)
            .frame(maxWidth: .infinity)
            .background {
                if docked {
                    ThemedBackground().overlay(alignment: .top) { Hairline() }.allowsHitTesting(false)
                } else {
                    // The fade ends where the bar's own words begin, so nothing shows through them.
                    VStack(spacing: 0) {
                        ThemedBackground().frame(height: 30).mask { LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom) }
                        ThemedBackground()
                    }
                    .padding(.top, -20).allowsHitTesting(false)
                }
            }
    }
}

/// The line above the main action: what it needs, or what it did.
/// Too long for one line, it breaks where the sense does instead of leaving a word behind.
struct BarNote: View {
    @Environment(\.theme) private var t
    private let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        ViewThatFits(in: .horizontal) {
            Text(text)
            Text(parted)
        }
        .typeStyle(.sub).foregroundStyle(t.ink2).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
    }
    private var parted: String {
        guard let gap = text.range(of: ". ") ?? text.range(of: ", ") else { return text }
        return text.replacingCharacters(in: gap, with: "\(text[gap.lowerBound])\n")
    }
}

extension View {
    /// `when` takes the bar away without rebuilding the page behind it, so the page keeps its place and its keyboard.
    func pinned<Bar: View>(when shown: Bool = true, docked: Bool = false, @ViewBuilder _ bar: () -> Bar) -> some View {
        let content = PinnedBar(docked: docked, content: bar)
        return transformEnvironment(\.pageEnd) { if shown, $0 == .tabBar { $0 = .action } }
            .safeAreaInset(edge: .bottom, spacing: 0) { if shown { content } }
    }

    /// Goes back, or closes the sheet, once `done` turns true.
    /// A pushed page must not read `dismiss` itself. iOS renews that value whenever a link is built, so a page that also holds links rebuilds for ever and never appears.
    func leaves(when done: Bool) -> some View { background { Leaver(done: done) } }
}

private struct Leaver: View {
    @Environment(\.dismiss) private var dismiss
    let done: Bool
    var body: some View { Color.clear.onChange(of: done) { _, now in if now { dismiss() } }.accessibilityHidden(true) }
}
