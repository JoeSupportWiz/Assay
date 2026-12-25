import SwiftUI

struct MoreView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var t
    @Environment(\.dynamicTypeSize) private var typeSize
    @ObservedObject private var lock = AssayPrivacyLock.shared
    @ObservedObject private var supporter = AssaySupporterStore.shared

    private func info(_ key: String) -> String { Bundle.main.object(forInfoDictionaryKey: key) as? String ?? "—" }

    var body: some View {
        @Bindable var model = model
        Page("More", second: "Looks, engine and privacy.", root: true) {
            let columns = Array(repeating: GridItem(.flexible(), spacing: Metrics.gap, alignment: .top), count: typeSize >= .xxLarge ? 1 : 2)
            LazyVGrid(columns: columns, spacing: Metrics.gap) {
                NavigationLink(value: MoreRoute.appearance) { tile("Appearance", model.themeID.title, hue: .sky) { appearanceArt } }
                NavigationLink(value: MoreRoute.engine) { tile("Engine", model.engineMode?.title ?? "Not set", hue: .peach) { EngineArt(mode: model.engine.mode, hue: .peach) } }
            }
            .buttonStyle(CardButtonStyle())
            Slab {
                RowLink("AI settings", glyph: .symbol("bubble.left.and.text.bubble.right"), to: MoreRoute.providers)
                RowLink("Privacy lock", glyph: .symbol("lock"), trailing: lock.enabled ? "On" : "Off", to: MoreRoute.lock)
                RowLink("Support Assay", glyph: .symbol("star"), trailing: supporter.isSupporter ? "Supporter" : nil, to: MoreRoute.supporter)
                Button { model.selectedTab = .studio; model.studioPath = [.module(.signet), .buildLibrary] } label: {
                    RowLabel("Browse Assay builds", detail: "Opens in Studio", glyph: .symbol("shippingbox"), accessory: .external)
                }
            }
            Slab(note: "Shows the domain and key behind each setting in Gild.") {
                Toggle("Expert mode", isOn: $model.expertMode)
            }
            Slab("About", note: "Assay is independent and is not affiliated with Apple.") {
                ValueRow("Version", "\(info("CFBundleShortVersionString")) (\(info("CFBundleVersion")))")
                ValueRow("Build", "Developer preview")
            }
        }
    }

    private func tile<Art: View>(_ title: String, _ detail: String, hue: ModuleHue, @ViewBuilder art: () -> Art) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            art().frame(maxWidth: .infinity).frame(height: 112)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).typeStyle(.headline).foregroundStyle(t.tileInk)
                Text(detail).typeStyle(.note).foregroundStyle(t.tileInk2)
            }
            .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 16)
        }
        .padding(.vertical, 16).frame(maxWidth: .infinity, alignment: .leading)
        .tileSurface(hue).accessibilityElement(children: .combine)
    }

    /// The current theme, as it looks on Home.
    private var appearanceArt: some View {
        SceneFigure(theme: t, sheets: t.deck, reading: DeviceReading(model.snapshot?.facts ?? []), greeting: model.greeting, width: 43, gap: 4)
    }
}

extension AppModel {
    /// The first line on Home.
    var greeting: String {
        let name = userName.trimmingCharacters(in: .whitespaces)
        return name.isEmpty ? "Your workbench." : "Hey \(name),"
    }
}

/// What each engine works with: this phone, a Mac beside it, or a sample that isn't there.
struct EngineArt: View {
    @Environment(\.theme) private var t
    let mode: EngineMode
    var hue: ModuleHue?
    var body: some View { ToolArt(mode == .mac ? .mac : mode == .demo ? .sample : .phone, on: t.field(hue ?? .peach) == nil ? nil : hue) }
}

// MARK: - Appearance

struct AppearanceView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var t
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        @Bindable var model = model
        return Page("Appearance", second: model.themeID.subtitle + ".") {
            let columns = Array(repeating: GridItem(.flexible(), spacing: 16, alignment: .top), count: typeSize.isAccessibilitySize ? 2 : 3)
            VStack(alignment: .leading, spacing: 14) {
                LazyVGrid(columns: columns, spacing: 20) { ForEach(ThemeID.allCases) { choice($0) } }
                NoteText("Wallpaper match uses your scene’s palette, not the system wallpaper.")
            }
            FoldIconPicker()
            Slab("Greeting") {
                FieldRow("Your name, only to greet you on Home") {
                    TextField("Your name", text: $model.userName, prompt: Text("Optional").foregroundStyle(t.ink2))
                        .textContentType(.givenName).autocorrectionDisabled().submitLabel(.done)
                        .accessibilityHint("Only used to greet you on Home.")
                }
            }
        }
    }

    private func choice(_ id: ThemeID) -> some View {
        ThemeChoice(id, palette: model.wallpaperPalette, selected: model.themeID == id) {
            guard model.themeID != id else { return }
            Haptics.selection()
            Motion.crossOver { model.themeID = id }
        }
    }
}

/// A theme, shown as Assay wearing it.
struct ThemeChoice: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var t
    @Environment(\.dynamicTypeSize) private var typeSize
    let id: ThemeID, palette: WallpaperPalette, selected: Bool, action: () -> Void
    init(_ id: ThemeID, palette: WallpaperPalette, selected: Bool, action: @escaping () -> Void) { self.id = id; self.palette = palette; self.selected = selected; self.action = action }

    var body: some View {
        // One line, so a long name doesn't leave a gap under the others. It may reach a little past its picture, and then gets smaller.
        let single = typeSize <= .xLarge
        Button(action: action) {
            VStack(spacing: 9) {
                preview
                    .accessibilityIgnoresInvertColors()
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay { RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(t.edge(0.16), lineWidth: 1) }
                    .padding(4)
                    .overlay { RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(selected ? t.ink : .clear, lineWidth: 2) }
                HStack(spacing: 4) {
                    if selected { Image(systemName: "checkmark").font(.footnote.weight(.bold)) }
                    Text(id.title).typeStyle(.sub).fontWeight(selected ? .semibold : .regular)
                }
                .lineLimit(single ? 1 : nil).minimumScaleFactor(single ? 0.75 : 1).padding(.horizontal, single ? -8 : 0)
                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).foregroundStyle(t.ink)
            }
        }
        .buttonStyle(CardButtonStyle())
        .accessibilityElement(children: .ignore).accessibilityLabel("\(id.title). \(id.subtitle)")
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }

    @ViewBuilder private var preview: some View {
        if id == .auto {
            // Light on the left, dark on the right: whichever iOS is using.
            miniature(.light).overlay { miniature(.dark).mask(alignment: .trailing) { GeometryReader { Rectangle().frame(width: $0.size.width / 2).offset(x: $0.size.width / 2) } } }
        } else {
            miniature(id.theme(in: .light, palette: palette))
        }
    }
    private func miniature(_ theme: Theme) -> ThemeMiniature {
        ThemeMiniature(theme: theme, reading: DeviceReading(model.snapshot?.facts ?? []), greeting: model.greeting)
    }
}

// MARK: - Engine

struct EngineView: View {
    @Environment(AppModel.self) private var model
    @State private var availability: EngineAvailability?

    var body: some View {
        Page("Engine", second: "Only Demo can change settings.") {
            Slab(note: "Use iPhone only for real device checks. Choose Demo to practise reviewing and undoing changes without changing your phone. Switching clears staged changes and the last check.") {
                ForEach(EngineMode.allCases) { mode in
                    ChoiceRow(mode.title, detail: blurb(mode), glyph: .symbol(mode.symbol), selected: model.engineMode == mode) {
                        guard model.engineMode != mode else { return }
                        model.engineMode = mode; Haptics.selection(); availability = nil
                        Task { availability = await model.engine.availability() }
                    }
                }
            }
            Slab("Access to iOS settings") {
                switch availability {
                case .ready: Notice(.success, "Ready", detail: "On the sample device")
                case .needsSetup(let step): Notice(.caution, "Needs setting up", detail: step)
                case .unavailable(let reason): Notice(.info, "Not available", detail: reason)
                case nil: WorkingRow("Checking access")
                }
            }
            if model.engine.mode != .demo {
                Slab("Works on this iPhone") {
                    lab("Clock & Lock Screen", "clock", .displayCheck)
                    lab("Edit a display preset copy", "doc.on.doc", .displayPreset)
                    lab("USB backup with a Mac", "externaldrive", .usbHandoff)
                }
            }
        }
        .task { availability = await model.engine.availability() }
    }

    private func lab(_ title: String, _ symbol: String, _ route: LabRoute) -> some View {
        Button { model.selectedTab = .lab; model.labPath = [route] } label: { RowLabel(title, glyph: .symbol(symbol), accessory: .external) }
            .hairline(from: Metrics.glyphInset).accessibilityHint("Opens in Lab")
    }

    private func blurb(_ m: EngineMode) -> String {
        switch m {
        case .mac: "USB backup via file handoff"
        case .iphone: "Local checks and editable file copies"
        case .demo: "Sample device to explore the app"
        }
    }
}
