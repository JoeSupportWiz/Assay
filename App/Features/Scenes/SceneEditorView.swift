import SwiftUI

enum ScenePalettes {
    static let options: [(name: String, value: WallpaperPalette)] = [
        ("Dusk", .dusk),
        ("Tide", WallpaperPalette(hex: [0xDCFAF5, 0x94DCD3, 0x59ADAE, 0x256777, 0x103448])),
        ("Plum", WallpaperPalette(hex: [0xFFE4EF, 0xEFB9D3, 0xC181AB, 0x794879, 0x38213E]))
    ]
    static func name(for palette: WallpaperPalette) -> String {
        options.first { $0.value == palette }?.name ?? "Custom"
    }
    static func codes(_ palette: WallpaperPalette) -> String {
        palette.hex.map { String(format: "#%06X", $0) }.joined(separator: " ")
    }
}

/// A scene being made. The deck at the top wears every choice as it is made; Assay itself doesn't change.
@MainActor struct SceneEditorView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var t
    @Environment(\.dynamicTypeSize) private var typeSize
    let initial: SavedScene
    let creating: Bool
    @State private var draft: SavedScene
    @State private var problem = ""
    @State private var leaving = false
    @FocusState private var naming: Bool

    init(initial: SavedScene, creating: Bool) {
        self.initial = initial
        self.creating = creating
        _draft = State(initialValue: initial)
    }

    private var unnamed: Bool { draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    private var palettes: [(name: String, value: WallpaperPalette)] {
        var options = ScenePalettes.options
        for (name, value) in [("In Assay now", model.wallpaperPalette), ("Saved here", initial.appearance.palette), ("This draft", draft.appearance.palette)]
        where !options.contains(where: { $0.value == value }) { options.append((name, value)) }
        return options
    }

    var body: some View {
        SheetPage {
            Page(creating ? "New scene" : "Edit scene", heading: false) {
                label
                themes
                colours
                notes
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { if draft == initial { dismiss() } else { leaving = true } } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        do { try SceneLibraryStore.shared.save(draft, creating: creating); dismiss() }
                        catch { problem = error.localizedDescription }
                    }
                    .disabled(unnamed)
                }
            }
            .confirmationDialog(creating ? "Discard this scene?" : "Discard your changes?", isPresented: $leaving, titleVisibility: .visible) {
                Button("Discard", role: .destructive) { dismiss() }
                Button("Keep editing", role: .cancel) { }
            }
            .sceneProblem($problem)
        }
        .interactiveDismissDisabled(draft != initial)
        .task { if AssayPreviewArguments.state("scene-draft") { draft.name = "Harbour"; draft.appearance = SceneAppearance(theme: .wallpaper, palette: ScenePalettes.options[1].value) } }
    }

    // MARK: The scene so far

    private var label: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 16)) : AnyLayout(HStackLayout(alignment: .center, spacing: 18))
        return layout {
            ZStack {
                SceneDeckView(draft.appearance, width: 96, gap: 9).id("\(draft.appearance.theme.rawValue) \(ScenePalettes.codes(draft.appearance.palette))").transition(.opacity)
            }
            VStack(alignment: .leading, spacing: 8) {
                TextField("Scene name", text: $draft.name, prompt: Text("Name").foregroundStyle(t.ink2), axis: .vertical)
                    .typeStyle(.title).foregroundStyle(t.ink).focused($naming).submitLabel(.done)
                    .onChange(of: draft.name) { _, name in
                        // A vertical field would take Return as a new line. Here it means done.
                        if name.contains("\n") { draft.name = name.replacingOccurrences(of: "\n", with: ""); naming = false }
                    }
                Rectangle().fill(naming ? t.ink : t.ink3).frame(height: naming ? 2 : 1).accessibilityHidden(true)
                Text(draft.name.count > 80 ? "Use 80 characters or fewer." : unnamed ? "Name the scene to save it." : "\(draft.appearance.theme.title), \(draft.appearance.palette.name)")
                    .typeStyle(.sub).foregroundStyle(t.ink2).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func choose(_ change: () -> Void) { Haptics.selection(); withAnimation(Motion.settle, change) }

    private var themes: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle("Theme")
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 14) {
                    ForEach(ThemeID.allCases) { id in
                        ThemeChoice(id, palette: draft.appearance.palette, selected: draft.appearance.theme == id) { choose { draft.appearance.theme = id } }.frame(width: 88)
                    }
                }
                .padding(.horizontal, Metrics.margin)
            }
            .scrollIndicators(.hidden).padding(.horizontal, -Metrics.margin)
        }
    }

    private var colours: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle("Colours")
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14, alignment: .top), count: typeSize.isAccessibilitySize ? 1 : 3), alignment: .leading, spacing: 14) {
                ForEach(palettes, id: \.value.hex) { swatch($0.name, $0.value) }
            }
            Slab(note: "Wallpaper match displays these colours inside Assay. Other themes keep the palette for later.") {
                RowPush("Take colours from a picture", glyph: .symbol("eyedropper")) { ScenePaletteLabView(current: draft.appearance.palette) { palette in choose { draft.appearance.palette = palette } } }
            }
        }
    }
    private func swatch(_ name: String, _ palette: WallpaperPalette) -> some View {
        let selected = draft.appearance.palette == palette
        return Button { choose { draft.appearance.palette = palette } } label: {
            VStack(alignment: .leading, spacing: 7) {
                SwatchCard(palette, height: 52).padding(4)
                    .overlay { RoundedRectangle(cornerRadius: min(t.tileRadius, 52 * 0.3) + 4, style: .continuous).strokeBorder(selected ? t.ink : .clear, lineWidth: 2) }
                HStack(spacing: 4) {
                    if selected { Image(systemName: "checkmark").font(.footnote.weight(.bold)) }
                    Text(name).typeStyle(.sub).fontWeight(selected ? .semibold : nil)
                }
                .foregroundStyle(t.ink).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true).padding(.leading, 4)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(CardButtonStyle())
        .accessibilityElement(children: .ignore).accessibilityLabel("\(name) palette")
        .accessibilityValue(palette.name == "Custom" ? ScenePalettes.codes(palette) : "")
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }

    // MARK: Notes

    private var notes: some View {
        Slab("Placement notes", note: "These are reminders, not system changes. Saving a scene does not activate it.") {
            note("Wallpaper", "Which picture, and where it is", $draft.wallpaperNote)
            note("Icons", "Which icons go where", $draft.iconNote)
            note("Widgets", "Which widgets, and their sizes", $draft.widgetNote)
        }
    }
    private func note(_ title: String, _ prompt: String, _ text: Binding<String>) -> some View {
        FieldRow(title, hint: text.wrappedValue.count > 2000 ? "Use 2,000 characters or fewer." : nil) {
            TextField(title, text: text, prompt: Text(prompt).foregroundStyle(t.ink2), axis: .vertical).lineLimit(1...6)
        }
    }
}
