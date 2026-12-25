import SwiftUI

// The views that put Assay's drawings on a page. VoiceOver skips the drawings: the words beside them say the same thing.

extension Theme {
    /// Colours for a drawing standing on the page or on plain paper.
    var art: ArtInk {
        switch id {
        case .millennium: .millennium
        case .pinstripe: .pinstripe
        case .wallpaper: .match(palette?.colors ?? [])
        default: isDark ? .dark : .light
        }
    }
    /// Colours for a drawing on the featured card.
    var heroArt: ArtInk {
        switch id {
        case .millennium: .millenniumHero
        case .pinstripe: .pinstripeHero
        case .wallpaper: art
        default: .onInk
        }
    }
    /// Colours for a drawing on a module's own tile, kept clear of the tile's colour.
    func art(on hue: ModuleHue) -> ArtInk {
        guard !isHomage, palette == nil else { return art }
        var ink = isDark ? ArtInk.dark : .light
        ink.ground = tile(hue)
        if !isDark, hue == .lilac { ink.sheet = hue.mid; ink.sheetEdge = Color(hex: 0x8B6FF0) }
        if !isDark, hue == .sky { ink.known = .white; ink.knownEdge = hue.mid; ink.knownRest = Color(hex: 0xD9EEFF) }
        return ink
    }
    func picture(_ tier: Tier) -> PictureInk {
        switch id {
        case .millennium: .millennium(tier)
        case .pinstripe: .pinstripe(tier)
        default: isDark ? .dark(tier) : .light(tier)
        }
    }
    /// This theme on a miniature of Assay.
    var mini: MiniInk {
        var m = MiniInk(ground: bg, stripe: nil, ink: ink, ink2: ink2, hero: [Palette.ink, Palette.ink], heroInk: heroInk, plane: plane,
                        accent: Palette.butter, accentInk: accentInk, tileA: tile(.sky), tileB: tile(.lilac), edge: cardBorder,
                        bar: .white, barOn: soft, button: Palette.paper, buttonInk: Palette.ink, art: heroArt, pageArt: art)
        switch id {
        case .millennium:
            m.hero = [Color(hex: 0x3B82F0), Color(hex: 0x0B55DB), Color(hex: 0x0844C7)]
            m.title = [Color(hex: 0x0A5BE8), Color(hex: 0x2D7BF0), Color(hex: 0x0844C7)]
            m.accent = Color(hex: 0xFFF6C9); m.bar = Color(hex: 0xF4F2E8); m.barOn = .white
            m.button = Color(hex: 0x2C7F20); m.buttonInk = .white; m.corner = 0.35
        case .pinstripe:
            m.hero = [Color(hex: 0x4A4A4E), Color(hex: 0x1B1B1D), .black]
            m.title = [Color(hex: 0xB0BCCD), Color(hex: 0x6D84A2)]; m.stripe = Color(hex: 0xCFD6DC)
            m.accent = Color(hex: 0xFBE25C); m.bar = Color(hex: 0xDCE2EC); m.barOn = .white
            m.button = Color(hex: 0x3F75D8); m.buttonInk = .white; m.corner = 0.75
        case .wallpaper:
            let light = palette?.lightest ?? .white
            m.hero = [.black.opacity(0.42), .black.opacity(0.42)]
            m.accent = light; m.bar = .white.opacity(0.16); m.barOn = .white.opacity(0.24); m.button = light; m.buttonInk = bg
        default:
            guard isDark else { break }
            m.hero = [Color(hex: 0x1D1D21), Color(hex: 0x1D1D21)]; m.bar = Color(hex: 0x26262A); m.barOn = Color(hex: 0x45454A)
        }
        return m
    }
}

/// Fits a drawing made in its own units into whatever space it is given.
private struct Drawing: View {
    let size: CGSize
    var alignment = Alignment.center
    let draw: (GraphicsContext) -> Void
    var body: some View {
        Canvas { context, area in
            let k = min(area.width / size.width, area.height / size.height)
            var g = context
            g.translateBy(x: (area.width - size.width * k) / 2, y: (area.height - size.height * k) / 2)
            g.scaleBy(x: k, y: k)
            draw(g)
        }
        .aspectRatio(size.width / size.height, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

/// The object a tool works on.
struct ToolArt: View {
    typealias Subject = ToolDrawing.Subject
    @Environment(\.theme) private var t
    let subject: Subject, hue: ModuleHue?
    init(_ subject: Subject, on hue: ModuleHue? = nil) { self.subject = subject; self.hue = hue }
    var body: some View {
        let ink = hue.map { t.art(on: $0) } ?? t.art
        Drawing(size: ToolDrawing.size(subject)) { ToolDrawing.draw(subject, $0, ink: ink) }
    }
}

/// A tool, shown by the thing it works on. The whole tile is one button.
struct ArtTile: View {
    enum Shape { case standard, tall, wide }
    @Environment(\.theme) private var t
    let title: String, detail: String, subject: ToolArt.Subject, hue: ModuleHue, shape: Shape
    init(_ title: String, detail: String, art: ToolArt.Subject, hue: ModuleHue, shape: Shape = .standard) {
        self.title = title; self.detail = detail; subject = art; self.hue = hue; self.shape = shape
    }

    var body: some View {
        let art = ToolArt(subject, on: t.field(hue) == nil ? nil : hue)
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
        .tileSurface(hue)
        .accessibilityElement(children: .combine)
    }

    private var names: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title).typeStyle(.headline).foregroundStyle(t.tileInk)
            Text(detail).typeStyle(.note).foregroundStyle(t.tileInk2)
        }
        .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
    }
}

/// A small picture of what a setting changes. Always beside its name, 76 by 56 pt unless scaled.
struct SettingPicture: View {
    @Environment(\.theme) private var t
    let id: String, on: Bool, tier: Tier
    var number: Int?, read = true
    /// Nil fills the width it is given.
    var scale: CGFloat? = 1

    init(_ id: String, on: Bool, tier: Tier, number: Int? = nil, scale: CGFloat? = 1) {
        self.id = id; self.on = on; self.tier = tier; self.number = number; self.scale = scale
    }
    /// - Parameter read: false when nobody could read this setting. The picture then shows what it does, inside a dashed outline, and never claims a state.
    init(_ tweak: Tweak, on: Bool, value: PlistValue? = nil, read: Bool = true, scale: CGFloat? = 1) {
        self.init(tweak.id, on: on || !read, tier: tweak.tier, number: { if case .int(let n) = value { n } else { nil } }(), scale: scale)
        self.read = read
    }
    var body: some View {
        let ink = t.picture(tier), size = TweakPicture.size
        Drawing(size: size) { TweakPicture.draw($0, id: id, on: on, number: number, ink: ink) }
            .frame(width: scale.map { size.width * $0 }, height: scale.map { size.height * $0 })
            .overlay {
                if !read {
                    GeometryReader { proxy in
                        RoundedRectangle(cornerRadius: 11 * proxy.size.width / size.width * ink.corner + 3, style: .continuous)
                            .strokeBorder(t.ink2, style: StrokeStyle(lineWidth: 1.3, dash: [4, 3])).padding(-3)
                    }
                }
            }
    }
}

// MARK: - The part of the phone a plan changes

/// Lifted out of the phone while it is being looked at, and lowered back once the change is made.
struct ChangeFigure: View {
    @Environment(\.theme) private var t
    @Environment(\.accessibilityReduceMotion) private var still
    let items: [ChangeDrawing.Item]
    var top = DeviceReading.Top.island
    var lifted = true
    @State private var shown = false
    var body: some View {
        ChangeCanvas(items: items, ink: t.art, theme: t, top: top, lift: lifted && (shown || still) ? 1 : 0)
            .animation(still ? nil : Motion.open, value: lifted)
            .onAppear { withAnimation(Motion.open.delay(0.15)) { shown = true } }
    }
}

private struct ChangeCanvas: View, Animatable {
    let items: [ChangeDrawing.Item], ink: ArtInk, theme: Theme, top: DeviceReading.Top
    var lift: CGFloat
    var animatableData: CGFloat { get { lift } set { lift = newValue } }
    var body: some View {
        Drawing(size: ChangeDrawing.size) { ChangeDrawing.draw($0, ink: ink, picture: theme.picture, items: items, top: top, lift: lift) }
    }
}

// MARK: - Scenes and themes

/// A theme shown on a miniature of Assay's own Home.
extension Theme {
    /// Five colours this theme puts on screen, light to dark, for standing behind its miniature.
    var deck: [Color] {
        switch id {
        case .millennium: [0xF4F2E8, 0xFFF6C9, 0x5CC84A, 0x7F9DB9, 0x0844C7].map { Color(hex: $0) }
        case .pinstripe: [0xF4F6F8, 0xFBE25C, 0x868B94, 0x3F75D8, 0x1B1B1D].map { Color(hex: $0) }
        case .wallpaper: palette?.colors ?? []
        default: isDark ? [.butter, .mint, .sky, .lilac, .peach].map { (hue: ModuleHue) in hue.darkTile } : [Palette.peach, Palette.butter, Palette.mint, Palette.sky, Palette.lilac]
        }
    }
}
struct ThemeMiniature: View {
    let theme: Theme, reading: DeviceReading, greeting: String
    var body: some View {
        Drawing(size: MiniAssay.size) { MiniAssay.draw($0, ink: theme.mini, reading: reading, greeting: greeting) }
    }
}

/// A scene: the look it gives Assay, standing in front of its own five colours.
struct SceneFigure: View {
    let theme: Theme, sheets: [Color], reading: DeviceReading, greeting: String
    var width: CGFloat = 106, gap: CGFloat = 10
    var body: some View {
        Drawing(size: SceneDeck.size(width: width, gap: gap)) {
            SceneDeck.draw($0, palette: sheets, mini: theme.mini, reading: reading, greeting: greeting, width: width, gap: gap)
        }
        .frame(width: SceneDeck.size(width: width, gap: gap).width, height: SceneDeck.size(width: width, gap: gap).height)
    }
}
/// Where the next scene will stand.
struct NewSceneFigure: View {
    @Environment(\.theme) private var t
    var width: CGFloat = 64, gap: CGFloat = 6
    var body: some View {
        let size = SceneDeck.size(width: width, gap: gap), ink = t.art
        Drawing(size: size) { SceneDeck.blank($0, ink: ink, width: width, gap: gap) }.frame(width: size.width, height: size.height)
    }
}

// MARK: - The opened phone

/// The last device check as an opened phone, with each reading named beside it.
/// It folds shut while a check runs and opens again with what came back.
struct DeviceFigure: View {
    @Environment(\.theme) private var t
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var still
    @Environment(\.pageWidth) private var pageWidth
    let facts: [Fact]
    let open: Bool
    /// The names need about 125 pt beside the phone. What a wider screen has to spare goes to the drawing.
    private var scale: CGFloat { min(1.1, 0.92 + max(0, pageWidth - 375) * 0.0028) }

    var body: some View {
        let notes = Note.all(facts), reading = DeviceReading(facts), amount: CGFloat = open ? 1 : 0
        Group {
            if typeSize >= .xxLarge {
                VStack(alignment: .leading, spacing: 14) {
                    phone(reading, amount).frame(maxWidth: .infinity)
                    ForEach(notes) { label($0) }
                }
            } else {
                HStack(alignment: .top, spacing: 14) {
                    phone(reading, amount)
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(notes) { note in
                            label(note).frame(maxHeight: .infinity, alignment: .topLeading)
                                .anchorPreference(key: NoteEnds.self, value: .topLeading) { [note.part: $0] }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 10)
                }
                .frame(height: OpenedPhone.size.height * scale)
                .overlayPreferenceValue(NoteEnds.self) { ends in
                    GeometryReader { proxy in
                        LeaderLines(notes: notes, ends: ends.mapValues { proxy[$0] }, ink: t.heroArt, scale: scale, open: amount)
                    }
                    .accessibilityHidden(true)
                }
            }
        }
        .animation(still ? nil : Motion.open, value: open)
    }

    private func phone(_ reading: DeviceReading, _ amount: CGFloat) -> some View {
        PhoneCanvas(reading: reading, ink: t.heroArt, open: amount)
            .frame(width: OpenedPhone.size.width * scale, height: OpenedPhone.size.height * scale)
    }

    private func label(_ note: Note) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(note.title).typeStyle(.sub).fontWeight(.semibold).foregroundStyle(t.heroInk)
            Text(note.detail).typeStyle(.note).foregroundStyle(t.heroInk2)
        }
        .fixedSize(horizontal: false, vertical: true)
        .monospacedDigit().opacity(open ? 1 : 0.35)
        .accessibilityElement(children: .combine)
    }

    struct Note: Identifiable, Equatable {
        let part: OpenedPhone.Part, title: String, detail: String, evidence: Evidence
        var id: OpenedPhone.Part { part }

        static func all(_ facts: [Fact]) -> [Note] {
            func fact(_ label: String) -> Fact? { facts.first { $0.label == label } }
            var notes: [Note] = []
            if let f = fact("Model") {
                let simulator = f.value.hasSuffix(" (Simulator)")
                let id = f.value.replacingOccurrences(of: " (Simulator)", with: ""), name = PhoneName.of(id)
                notes.append(.init(part: .model, title: name ?? id, detail: simulator ? "Simulator" : name == nil ? "Model" : id, evidence: f.evidence))
            }
            if let f = fact("Status bar override") {
                let how: String = if case .inferred(let sure) = f.evidence { "Inferred, \(sure)%" } else { f.value }
                notes.append(.init(part: .override, title: "Clock override", detail: how, evidence: f.evidence))
            }
            if let f = fact("iOS") {
                let parts = f.value.split(separator: " "), build = parts.dropFirst().first?.trimmingCharacters(in: CharacterSet(charactersIn: "()"))
                let up = fact("Uptime").map { "Up " + $0.value.split(separator: " ").prefix(2).joined(separator: " ") }
                notes.append(.init(part: .system, title: "iOS \(parts.first.map(String.init) ?? f.value)", detail: up ?? build.map { "Build " + $0 } ?? "System", evidence: f.evidence))
            }
            if let f = fact("Free storage") { notes.append(.init(part: .storage, title: f.value + " free", detail: "Storage", evidence: f.evidence)) }
            if let f = fact("Battery") {
                // The level and the plug are two separate answers, and one can come without the other.
                let known = f.evidence != .unknown, plug = fact("Charging state")
                let detail = !known ? f.value : plug.map { $0.evidence == .unknown ? "Charging unknown" : $0.value } ?? "Level"
                notes.append(.init(part: .battery, title: known ? "Battery \(f.value)" : "Battery", detail: detail, evidence: f.evidence))
            }
            if let f = fact("Wallpaper") { notes.append(.init(part: .wallpaper, title: "Wallpaper", detail: "Not shared", evidence: f.evidence)) }
            return notes
        }
    }
}

/// The phone on its own, without names beside it. Shut, it shows nothing that was read.
struct PhoneFigure: View {
    @Environment(\.theme) private var t
    @Environment(\.accessibilityReduceMotion) private var still
    var facts: [Fact] = [], open = false, scale: CGFloat = 1
    var body: some View {
        // Shut, the phone takes up the left of its drawing only, so the empty part is trimmed.
        let size = OpenedPhone.size, width = open ? size.width : 100, height = open ? size.height : 240
        PhoneCanvas(reading: DeviceReading(facts), ink: t.art, open: open ? 1 : 0)
            .frame(width: size.width * scale, height: size.height * scale)
            .frame(width: width * scale, height: height * scale, alignment: .topLeading).clipped()
            .animation(still ? nil : Motion.open, value: open)
    }
}

private struct PhoneCanvas: View, Animatable {
    let reading: DeviceReading, ink: ArtInk
    var open: CGFloat
    var animatableData: CGFloat { get { open } set { open = newValue } }
    var body: some View { Drawing(size: OpenedPhone.size) { OpenedPhone.draw($0, ink: ink, reading: reading, open: open) } }
}

private struct NoteEnds: PreferenceKey {
    static var defaultValue: [OpenedPhone.Part: Anchor<CGPoint>] { [:] }
    static func reduce(value: inout [OpenedPhone.Part: Anchor<CGPoint>], nextValue: () -> [OpenedPhone.Part: Anchor<CGPoint>]) {
        value.merge(nextValue()) { $1 }
    }
}

/// A thin line from each reading to its name. The end shows how it is known: filled, half filled or dashed.
private struct LeaderLines: View, Animatable {
    let notes: [DeviceFigure.Note], ends: [OpenedPhone.Part: CGPoint], ink: ArtInk, scale: CGFloat
    var open: CGFloat
    var animatableData: CGFloat { get { open } set { open = newValue } }

    var body: some View {
        Canvas { context, _ in
            var g = context
            g.opacity = Double(max(0, (open - 0.6) / 0.4))
            let sample = notes.contains { $0.part == .override }
            for note in notes {
                guard let end = ends[note.part] else { continue }
                let a = OpenedPhone.anchor(note.part, open: open, sample: sample), start = CGPoint(x: a.x * scale, y: a.y * scale)
                let stop = CGPoint(x: end.x - 7, y: end.y + 10), turn = CGPoint(x: stop.x - 7, y: stop.y)
                let run = min(abs(turn.y - start.y) / Fold.slope, max(turn.x - start.x, 0))
                g.stroke(.polyline([start, CGPoint(x: turn.x - run, y: start.y), turn, stop]), with: .color(ink.leader), lineWidth: 1)
                switch note.evidence {
                case .observed: g.fill(.ring(start.x, start.y, 2.7), ink.ink)
                case .inferred:
                    g.fill(.ring(start.x, start.y, 3.6), ink.ground)
                    var half = g
                    half.clip(to: Path(CGRect(x: start.x - 4, y: start.y - 4, width: 4, height: 8)))
                    half.fill(.ring(start.x, start.y, 3.6), ink.ink)
                    g.stroke(.ring(start.x, start.y, 3.4), with: .color(ink.ink), lineWidth: 1.2)
                case .unknown:
                    g.fill(.ring(start.x, start.y, 3.7), ink.ground)
                    g.stroke(.ring(start.x, start.y, 3.7), with: .color(ink.unknown), style: StrokeStyle(lineWidth: 1.5, dash: [2.3, 1.57]))
                }
            }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Findings and problems

extension Symptom {
    /// The setting behind this problem, if there is one, or the problem itself.
    var pictureID: String { culprit.flatMap { key in TweakCatalog.all.first { $0.target == key }?.id } ?? id }
}

struct SymptomPicture: View {
    let symptom: Symptom, scale: CGFloat?
    /// Nil fills the width it is given.
    init(_ symptom: Symptom, scale: CGFloat? = 1) { self.symptom = symptom; self.scale = scale }
    var body: some View { SettingPicture(symptom.pictureID, on: true, tier: symptom.tier, scale: scale) }
}

/// The picture for a finding, or a plain symbol on the same paper when no setting is involved.
struct FindingPicture: View {
    @Environment(\.theme) private var t
    let finding: Finding
    init(_ finding: Finding) { self.finding = finding }
    var body: some View {
        if let symptom = Knowledge.symptoms.first(where: { $0.id == finding.symptomID }) {
            SymptomPicture(symptom)
        } else {
            let ink = t.picture(.reversible)
            Image(systemName: symbol).font(.system(size: 23, weight: .medium)).foregroundStyle(ink.ink)
                .frame(width: TweakPicture.size.width, height: TweakPicture.size.height)
                .background(ink.ground, in: RoundedRectangle(cornerRadius: 11 * ink.corner, style: .continuous))
                .accessibilityHidden(true)
        }
    }
    private var symbol: String {
        switch finding.id {
        case "thermal": "thermometer.high"
        case "lowpower": "battery.25percent"
        case "prefs-unreadable": "eye.slash"
        default: finding.severity == .info ? "info.circle" : "exclamationmark.triangle"
        }
    }
}

extension Finding {
    /// How this was established, in the weakest form that is true of all its evidence.
    var evidenceTag: TagStyle {
        if let sure = confidence { return .inferred(sure) }
        if evidence.isEmpty || evidence.contains(where: { $0.evidence == .unknown }) { return .unknown }
        if evidence.contains(where: { if case .inferred = $0.evidence { true } else { false } }) { return .inferred(nil) }
        return .observed
    }
}
