import SwiftUI

/// The looks Assay can wear. The one in use stands in front, the saved ones wait below.
@MainActor struct SceneLibraryView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var t
    @Environment(\.dynamicTypeSize) private var typeSize
    private let library = SceneLibraryStore.shared
    @State private var draft: SavedScene?
    @State private var problem = ""

    private var scenes: [SavedScene] { library.state.scenes }

    var body: some View {
        let live = SceneAppearance(model: model)
        Page("Scenes", second: !library.readable ? "The library can’t be read." : scenes.isEmpty ? "None saved yet." : "\(scenes.count) saved.", root: true) {
            inUse(live)
            if !library.readable {
                Slab { Notice(.problem, "Saved scenes are unavailable", detail: SceneLibraryError.unavailable.localizedDescription) }
            } else if !scenes.isEmpty {
                VStack(alignment: .leading, spacing: 16) {
                    SectionTitle("My scenes")
                    let columns = Array(repeating: GridItem(.flexible(), spacing: 14, alignment: .topLeading), count: typeSize.isAccessibilitySize ? 2 : 3)
                    LazyVGrid(columns: columns, alignment: .leading, spacing: 24) {
                        Button { draft = SavedScene(appearance: live) } label: { cell("New scene", "From this look") { NewSceneFigure() } }
                        ForEach(scenes) { scene in
                            NavigationLink { SceneReviewView(sceneID: scene.id) } label: {
                                let active = scene.id == library.state.selectedID
                                cell(scene.name, active ? "In use" : scene.appearance.theme.title, active: active) { SceneDeckView(scene.appearance, width: 64, gap: 6) }
                            }
                        }
                    }
                    .buttonStyle(CardButtonStyle())
                }
            }
            Slab(note: "Scenes switch Assay’s appearance. Home Screen wallpaper, icons and widgets are yours to arrange.") {
                RowLink("Plan a Home Screen page", glyph: .symbol("square.grid.3x3"), to: PlannerRoute.layout)
                RowLink("Share or import a scene", glyph: .symbol("square.and.arrow.up.on.square"), to: PlannerRoute.transfer)
            }
        }
        .animation(Motion.settle, value: scenes.map(\.id))
        .onAppear { withoutAnimation { library.attach(to: model); preview() } }
        .previewPage("scene-review") { if let scene = scenes.last { SceneReviewView(sceneID: scene.id) } }
        .previewPage("palette-lab") { ScenePaletteLabView(current: live.palette) { _ in } }
        .sheet(item: $draft) { SceneEditorView(initial: $0, creating: true).environment(\.theme, t) }
        .sceneProblem($problem)
    }

    // MARK: In use

    private func inUse(_ live: SceneAppearance) -> some View {
        let scene = library.state.scene(library.state.selectedID)
        // Saving a look doesn't put it in use, so it can be both on screen and saved without being the chosen scene.
        let twin = scene == nil ? scenes.first { $0.appearance == live } : nil
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 18)) : AnyLayout(HStackLayout(alignment: .center, spacing: 18))
        return layout {
            // What is on screen now, in front of the colours it is made of. A scene looks the same here as on its own page.
            SceneFigure(theme: t, sheets: scene?.appearance.palette.colors ?? t.deck, reading: DeviceReading(model.snapshot?.facts ?? []), greeting: model.greeting, width: 108, gap: 10)
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("In use in Assay").typeStyle(.sub).foregroundStyle(t.ink2)
                    Text(scene?.name ?? live.theme.title).typeStyle(.title).foregroundStyle(t.ink)
                    Text(scene != nil ? live.theme.title : twin.map { "Saved as \($0.name)" } ?? "Not saved as a scene").typeStyle(.sub).foregroundStyle(t.ink2)
                }
                .fixedSize(horizontal: false, vertical: true).accessibilityElement(children: .combine)
                VStack(alignment: .leading, spacing: 6) {
                    SwatchCard(live.palette, height: 26).frame(maxWidth: 132)
                    Text(live.theme == .wallpaper ? "\(live.palette.name) palette" : "\(live.palette.name) palette, kept for Wallpaper match").typeStyle(.note).foregroundStyle(t.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
                if let undo = library.state.undo, undo.after == live {
                    Button("Undo activation") {
                        do { try Motion.crossOver { try library.undo(undo.id, on: model) } } catch { problem = error.localizedDescription }
                    }
                    .buttonStyle(SmallButtonStyle()).accessibilityHint("Restores the previous theme and palette.")
                }
                if scene == nil, twin == nil, library.readable {
                    Button("Save this look") { draft = SavedScene(appearance: live) }.buttonStyle(SmallButtonStyle(tone: .strong))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func cell<Figure: View>(_ title: String, _ detail: String, active: Bool = false, @ViewBuilder figure: () -> Figure) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            figure()
            VStack(alignment: .leading, spacing: 1) {
                Text(title).typeStyle(.sub).fontWeight(.semibold).foregroundStyle(t.ink)
                HStack(spacing: 4) {
                    if active { Image(systemName: "checkmark").font(.caption.weight(.bold)).accessibilityHidden(true) }
                    Text(detail).typeStyle(.note).fontWeight(active ? .semibold : nil)
                }
                .foregroundStyle(active ? t.ink : t.ink2)
            }
            .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .topLeading).contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    /// CI only: a library with something in it, or a scene half made.
    private func preview() {
        if AssayPreviewArguments.state("scene-draft"), draft == nil { draft = SavedScene(name: "Harbour", appearance: SceneAppearance(theme: .wallpaper, palette: ScenePalettes.options[1].value)) }
        guard AssayPreviewArguments.state("scenes-saved") else { return }
        // The library outlives a launch, so an earlier shot may have filled it.
        if scenes.isEmpty {
            let sample = [SavedScene(name: "Evening desk", appearance: SceneAppearance(theme: .wallpaper, palette: .dusk), wallpaperNote: "The orange dusk photo", widgetNote: "Calendar at the top"),
                          SavedScene(name: "Harbour", appearance: SceneAppearance(theme: .light, palette: ScenePalettes.options[1].value)),
                          SavedScene(name: "Studio night", appearance: SceneAppearance(theme: .dark, palette: ScenePalettes.options[2].value))]
            for scene in sample { try? library.save(scene, creating: true) }
        }
        if AssayPreviewArguments.state("scene-late"), !scenes.contains(where: { $0.name == "Morning" }) {
            Task { try? await Task.sleep(for: .seconds(4)); try? library.save(SavedScene(name: "Morning", appearance: SceneAppearance(model: model)), creating: true) }
        }
        if AssayPreviewArguments.state("scene-active"), library.state.selectedID == nil, let first = scenes.first {
            try? library.activate(first, reviewedFrom: SceneAppearance(model: model), on: model)
        }
    }
}

/// A saved appearance as a deck: Assay wearing it, in front of its own five colours.
struct SceneDeckView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var scheme
    let appearance: SceneAppearance, width: CGFloat, gap: CGFloat
    init(_ appearance: SceneAppearance, width: CGFloat, gap: CGFloat) { self.appearance = appearance; self.width = width; self.gap = gap }
    var body: some View {
        SceneFigure(theme: appearance.theme.theme(in: scheme, palette: appearance.palette), sheets: appearance.palette.colors,
                    reading: DeviceReading(model.snapshot?.facts ?? []), greeting: model.greeting, width: width, gap: gap)
    }
}

/// Five colours side by side, like the strip on a paint card.
struct SwatchCard: View {
    @Environment(\.theme) private var t
    let palette: WallpaperPalette, height: CGFloat
    init(_ palette: WallpaperPalette, height: CGFloat) { self.palette = palette; self.height = height }
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: min(t.tileRadius, height * 0.3), style: .continuous)
        HStack(spacing: 0) { ForEach(palette.hex.indices, id: \.self) { Color(hex: palette.hex[$0]) } }
            .accessibilityIgnoresInvertColors()
            .frame(height: height).clipShape(shape)
            .overlay { shape.strokeBorder(t.edge(0.18), lineWidth: 1) }
            .accessibilityHidden(true)
    }
}

extension WallpaperPalette {
    /// "Dusk", or the colours themselves when nobody named them.
    var name: String { ScenePalettes.name(for: self) }
}

extension View {
    func sceneProblem(_ message: Binding<String>) -> some View {
        alert("Scene not updated", isPresented: Binding(get: { !message.wrappedValue.isEmpty }, set: { if !$0 { message.wrappedValue = "" } })) {
            Button("OK", role: .cancel) { }
        } message: { Text(message.wrappedValue) }
    }
}
