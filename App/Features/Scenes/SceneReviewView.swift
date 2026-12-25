import SwiftUI

/// One saved scene: what it would change, and what you wrote down to arrange yourself.
@MainActor struct SceneReviewView: View {
    let sceneID: UUID
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var t
    @Environment(\.dynamicTypeSize) private var typeSize
    private let library = SceneLibraryStore.shared
    @State private var editing: SavedScene?
    @State private var problem = ""
    @State private var linked: LayoutSnapshot?
    @State private var planIssue = false
    @State private var showLinked = false
    @State private var offerLinked = false
    /// Stays on screen while the page closes after a delete.
    @State private var removed: SavedScene?
    @State private var finished = false

    var body: some View { page.leaves(when: finished) }

    @ViewBuilder private var page: some View {
        if let scene = library.state.scene(sceneID) ?? removed {
            let before = SceneAppearance(model: model)
            let active = library.state.selectedID == scene.id && before == scene.appearance
            Page(scene.name, second: active ? "In use in Assay." : "Saved, not in use.") {
                if active { wearing(scene.appearance) } else { compare(before, scene.appearance) }
                placement(scene)
                SceneWallpaperOutput(palette: scene.appearance.palette)
                Slab {
                    ShareLink(item: scene.shareText) { RowLabel("Share notes and colours", glyph: .symbol("square.and.arrow.up")) }.hairline(from: Metrics.glyphInset)
                    RowRemove("Delete scene", glyph: .symbol("trash"),
                              asking: RowQuestion(title: "Delete \(scene.name)?", message: "This removes the saved scene and its notes. Your current appearance won’t change.", verb: "Delete scene")) {
                        removed = scene
                        do { try library.delete(sceneID); finished = true } catch { removed = nil; problem = error.localizedDescription }
                    }
                }
            }
            .toolbar { ToolbarItem(placement: .primaryAction) { Button("Edit") { editing = scene } } }
            .pinned(when: !active) {
                Button("Activate scene") { wear(scene, instead: before) }.buttonStyle(PrimaryButtonStyle())
            }
            .sheet(item: $editing) { SceneEditorView(initial: $0, creating: false).environment(\.theme, t) }
            .task(id: sceneID) {
                do { linked = try LayoutArchive.local().load().first { $0.recipe.sceneID == sceneID }; planIssue = false } catch { planIssue = true }
                if AssayPreviewArguments.state("scene-wear"), !active { try? await Task.sleep(for: .seconds(4)); wear(scene, instead: before) }
            }
            // An alert, because the button that led here is gone once the scene is in use.
            .alert("Review this scene’s Home Screen plan?", isPresented: $offerLinked) {
                Button("Review placement guide") { showLinked = true }
                Button("Not now", role: .cancel) { }
            } message: { Text("The Assay appearance changed. Your icons and widgets have not moved.") }
            .background {
                // A second sheet needs a view of its own.
                Color.clear.sheet(isPresented: $showLinked) {
                    if let linked {
                        SheetPage { PlacementWalkthrough(snapshot: linked).toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { showLinked = false } } } }.environment(\.theme, t)
                    }
                }
            }
            .sceneProblem($problem)
        } else {
            Page("Scene", heading: false) {
                EmptyPlate("This scene is gone.", detail: "It was deleted from the library. Your current appearance hasn’t changed.") {
                    Button("Back to Scenes") { finished = true }.buttonStyle(SmallButtonStyle())
                }
            }
        }
    }

    /// The new look arrives first. Then the page goes, or asks.
    private func wear(_ scene: SavedScene, instead before: SceneAppearance) {
        do { try Motion.crossOver { try library.activate(scene, reviewedFrom: before, on: model) } } catch { problem = error.localizedDescription; return }
        Task {
            try? await Task.sleep(for: .seconds(0.4))
            if linked != nil { offerLinked = true } else { finished = true }
        }
    }

    // MARK: What it changes

    private func wearing(_ appearance: SceneAppearance) -> some View {
        HStack(alignment: .center, spacing: 18) {
            SceneDeckView(appearance, width: 108, gap: 10)
            described(appearance, caption: nil)
        }
    }

    private func compare(_ before: SceneAppearance, _ after: SceneAppearance) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 0) {
                VStack(alignment: .leading, spacing: 12) { SceneDeckView(before, width: 88, gap: 8); described(before, caption: "Now") }
                Spacer(minLength: 8)
                Image(systemName: "arrow.right").font(.title3.weight(.semibold)).foregroundStyle(t.ink2).padding(.top, 118).accessibilityLabel("becomes")
                Spacer(minLength: 8)
                VStack(alignment: .leading, spacing: 12) { SceneDeckView(after, width: 88, gap: 8); described(after, caption: "With this scene") }
            }
            .frame(maxWidth: 330)
            VStack(alignment: .leading, spacing: 6) {
                Text(change(before, after)).typeStyle(.body).foregroundStyle(t.ink).fixedSize(horizontal: false, vertical: true)
                NoteText("Activation changes only Assay’s theme and stored palette. Undo the latest activation in Scenes.")
            }
        }
    }

    private func described(_ appearance: SceneAppearance, caption: String?) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            if let caption { Text(caption).typeStyle(.note).foregroundStyle(t.ink2) }
            Text(appearance.theme.title).typeStyle(.headline).foregroundStyle(t.ink)
            SwatchCard(appearance.palette, height: 20).frame(width: 104)
            Text("\(appearance.palette.name) palette").typeStyle(.note).foregroundStyle(t.ink2)
            if appearance.palette.name == "Custom" { Text(ScenePalettes.codes(appearance.palette)).typeStyle(.monoSmall).foregroundStyle(t.ink2) }
        }
        .fixedSize(horizontal: false, vertical: true).frame(maxWidth: typeSize.isAccessibilitySize ? nil : 128, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    /// The difference, in one sentence.
    private func change(_ before: SceneAppearance, _ after: SceneAppearance) -> String {
        let palette = after.palette.name == "Custom" ? "its own five colours" : "the \(after.palette.name) palette"
        switch (before.theme == after.theme, before.palette == after.palette) {
        case (true, true): return "Looks the same as Assay does now."
        case (false, true): return "Switches Assay to \(after.theme.title). The palette stays the same."
        case (true, false): return after.theme == .wallpaper ? "Keeps Wallpaper match and gives it \(palette)." : "Keeps \(after.theme.title). Only the stored palette changes, to \(palette)."
        case (false, false): return after.theme == .wallpaper ? "Switches Assay to Wallpaper match, in \(palette)." : "Switches Assay to \(after.theme.title) and stores \(palette)."
        }
    }

    // MARK: Placement

    private func placement(_ scene: SavedScene) -> some View {
        Slab("Yours to arrange", note: "Nothing here is applied to your wallpaper, icons or widgets.") {
            if scene.notes.isEmpty { Text("No placement notes.").typeStyle(.body).foregroundStyle(t.ink2) }
            ForEach(scene.notes, id: \.title) { note in
                VStack(alignment: .leading, spacing: 3) {
                    Text(note.title).typeStyle(.note).foregroundStyle(t.ink2)
                    Text(verbatim: note.text).typeStyle(.body).foregroundStyle(t.ink)
                }
                .fixedSize(horizontal: false, vertical: true).accessibilityElement(children: .combine)
            }
            if let linked {
                NavigationLink { PlacementWalkthrough(snapshot: linked) } label: {
                    HStack(spacing: 14) {
                        PageFigure(linked.recipe, width: 52)
                        RowLabel(linked.recipe.title, detail: "Home Screen plan", accessory: .chevron)
                    }
                }
            }
            if planIssue { Notice(.problem, "The linked plan can’t be read", detail: "Saved layout history could not be read.") }
        }
    }
}

private extension SavedScene {
    var notes: [(title: String, text: String)] {
        [("Wallpaper", wallpaperNote), ("Icons", iconNote), ("Widgets", widgetNote)]
            .filter { !$0.1.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    var shareText: String {
        (["Assay scene: \(name)", "Theme: \(appearance.theme.title)", "Palette: \(ScenePalettes.codes(appearance.palette))", "Manual placement notes (not applied):"]
            + notes.map { "\($0.title): \($0.text)" }).joined(separator: "\n")
    }
}
