import SwiftUI

/// One Home Screen page on paper: type the apps on one side, watch them land on the other. Reading a scene never activates it.
@MainActor struct SceneLayoutPlannerView: View {
    @Environment(\.theme) private var t
    @Environment(\.dynamicTypeSize) private var typeSize
    /// Leaving the page keeps the draft until Assay closes.
    private static var kept = LayoutRecipe()
    private let library = SceneLibraryStore.shared
    @State private var draft = SceneLayoutPlannerView.kept
    @State private var awaitingStarter: LayoutStarter?
    @State private var confirmStarter = false
    @State private var history: [LayoutSnapshot] = []
    @State private var storageIssue: String?
    @State private var lastSave: LayoutSnapshot?
    @State private var saveProblem: String?

    private var sceneMissing: Bool { draft.sceneID != nil && library.state.scene(draft.sceneID) == nil }

    var body: some View {
        Page("Layout planner", second: "A sketch, not a copy of your Home Screen.") {
            VStack(alignment: .leading, spacing: 16) {
                ChipRow { ForEach(LayoutStarter.allCases) { starter in Button(starter.rawValue) { start(starter) }.buttonStyle(ChipStyle(selected: draft == starter.recipe)) } }
                sketch
            }
            UnplacedNote(recipe: draft)
            Slab("Leave room", note: "Two rows stay clear for the wallpaper’s subject. A widget takes the first free pair of rows.") {
                FieldRow("Keep clear") {
                    Picker("Keep clear", selection: $draft.focus) { ForEach(LayoutRecipe.Focus.allCases, id: \.self) { Text($0.rawValue.capitalized).tag($0) } }.pickerStyle(.segmented).padding(.top, 4)
                }
                FieldRow("Widget") {
                    Picker("Widget", selection: $draft.widget) {
                        Text("None").tag(LayoutRecipe.Widget.none)
                        Text("Small").tag(LayoutRecipe.Widget.small)
                        Text("Medium").tag(LayoutRecipe.Widget.medium)
                    }
                    .pickerStyle(.segmented).padding(.top, 4)
                }
            }
            Slab("About this page", note: library.readable ? nil : "The scene library is unavailable. You can still save a named layout without a scene.") {
                FieldRow("Name") { TextField("Page name", text: $draft.page, prompt: Text("Work").foregroundStyle(t.ink2)) }
                FieldRow("Purpose, optional") { TextField("Purpose", text: $draft.purpose, prompt: Text("What this page is for").foregroundStyle(t.ink2), axis: .vertical) }
                PickerRow("Scene", selection: $draft.sceneID) {
                    Text("No scene").tag(nil as UUID?)
                    if let id = draft.sceneID, sceneMissing { Text("Unavailable scene").tag(Optional(id)) }
                    ForEach(library.state.scenes) { Text(verbatim: $0.name).tag(Optional($0.id)) }
                }
            }
            saved
        }
        .animation(Motion.settle, value: draft)
        .modifier(PlannerBar(saved: lastSave?.recipe == draft ? lastSave : nil, blank: draft == LayoutRecipe(),
                             reason: draft.title.isEmpty ? "Name the page to save it." : sceneMissing ? "The linked scene is unavailable. Choose another, or No scene." : nil, problem: saveProblem, save: save))
        .confirmationDialog("Replace this unsaved draft?", isPresented: $confirmStarter, titleVisibility: .visible) {
            Button("Use recipe") { if let starter = awaitingStarter { draft = starter.recipe; lastSave = nil }; awaitingStarter = nil }
            Button("Cancel", role: .cancel) { awaitingStarter = nil }
        } message: { Text("Saved layouts stay unchanged.") }
        .onChange(of: draft) { _, draft in Self.kept = draft; saveProblem = nil }
        .previewPage("layout-guide") { if let snapshot = history.first { PlacementWalkthrough(snapshot: snapshot) } }
        .previewPage("layout-review") { if let snapshot = history.first { LayoutSnapshotReview(snapshot: snapshot) { } } }
        .onAppear {
            reload()
            if AssayPreviewArguments.values.contains("-layoutSample"), draft == LayoutRecipe() { draft = LayoutStarter.onePage.recipe }
            if AssayPreviewArguments.state("layout-saved"), history.isEmpty { for starter in [LayoutStarter.travel, .work, .onePage] { draft = starter.recipe; save() } }
        }
    }

    // MARK: Sketch

    private var sketch: some View {
        let layout = typeSize >= .xxLarge ? AnyLayout(VStackLayout(alignment: .leading, spacing: 20)) : AnyLayout(HStackLayout(alignment: .top, spacing: 18))
        return layout {
            PageFigure(draft, width: 176)
            VStack(alignment: .leading, spacing: 8) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Apps").typeStyle(.headline).foregroundStyle(t.ink)
                    Text("One per line, in order").typeStyle(.note).foregroundStyle(t.ink2)
                }
                .accessibilityHidden(true)
                Hairline()
                TextField("Apps, one per line, in order", text: $draft.appLines, prompt: Text("Calendar\nMail\nNotes").foregroundStyle(t.ink2), axis: .vertical)
                    .typeStyle(.body).foregroundStyle(t.ink).lineSpacing(5).lineLimit(3...24).autocorrectionDisabled()
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// A recipe nobody has touched isn't work anyone would miss.
    private func start(_ starter: LayoutStarter) {
        Haptics.selection()
        if draft == LayoutRecipe() || LayoutStarter.allCases.contains(where: { $0.recipe == draft }) || lastSave?.recipe == draft {
            draft = starter.recipe; lastSave = nil
        } else {
            awaitingStarter = starter; confirmStarter = true
        }
    }

    // MARK: Saved layouts

    @ViewBuilder private var saved: some View {
        if let storageIssue {
            Slab("Saved layouts") {
                Notice(.problem, "Not up to date", detail: storageIssue)
                RowAction("Saved layouts", verb: "Reload", action: reload)
            }
        }
        if !history.isEmpty {
            VStack(alignment: .leading, spacing: 14) {
                if storageIssue == nil { SectionTitle("Saved layouts") }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14, alignment: .topLeading), count: typeSize.isAccessibilitySize ? 2 : 3), alignment: .leading, spacing: 22) {
                    ForEach(history) { snapshot in
                        NavigationLink { LayoutSnapshotReview(snapshot: snapshot) { draft = snapshot.recipe; lastSave = nil } } label: {
                            VStack(alignment: .leading, spacing: 9) {
                                PageFigure(snapshot.recipe, width: 92).accessibilityHidden(true)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(verbatim: snapshot.recipe.title).typeStyle(.sub).fontWeight(.semibold).foregroundStyle(t.ink)
                                    Text(snapshot.savedAt.when).typeStyle(.note).foregroundStyle(t.ink2)
                                }
                                .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                            }
                            .frame(maxWidth: .infinity, alignment: .topLeading).contentShape(Rectangle()).accessibilityElement(children: .combine)
                        }
                    }
                }
                .buttonStyle(CardButtonStyle())
                NoteText("Each save keeps a new local copy without changing the scene or Home Screen.")
            }
        }
    }

    private func reload() {
        do { history = try LayoutArchive.local().load(); storageIssue = nil; saveProblem = nil }
        catch { storageIssue = "Saved layouts could not be read. \(error.localizedDescription)" }
    }

    private func save() {
        guard !draft.title.isEmpty, !sceneMissing else { return }
        let snapshot = LayoutSnapshot(recipe: draft, sceneNameAtSave: library.state.scene(draft.sceneID)?.name)
        saveProblem = nil
        do {
            history = try LayoutArchive.local().save(snapshot)
            lastSave = snapshot
            storageIssue = nil
        } catch {
            lastSave = nil
            saveProblem = error.localizedDescription
        }
    }
}

/// Save first, then place.
private struct PlannerBar: ViewModifier {
    @Environment(\.theme) private var t
    let saved: LayoutSnapshot?, blank: Bool, reason: String?, problem: String?, save: () -> Void
    func body(content: Content) -> some View {
        content.pinned(when: saved != nil || !blank) {
            if let saved {
                Text("Saved. Your Home Screen hasn’t changed.").typeStyle(.sub).foregroundStyle(t.ink2)
                NavigationLink("Place it on your iPhone") { PlacementWalkthrough(snapshot: saved) }.buttonStyle(PrimaryButtonStyle())
            } else {
                if let problem { Notice(.problem, "Layout not saved", detail: problem).outcome() }
                if let reason { Text(reason).typeStyle(.sub).foregroundStyle(t.ink2).multilineTextAlignment(.center) }
                Button("Save layout", action: save).buttonStyle(PrimaryButtonStyle()).disabled(reason != nil)
            }
        }
    }
}

@MainActor private struct LayoutSnapshotReview: View {
    let snapshot: LayoutSnapshot
    let restore: () -> Void
    @State private var confirming = false
    @State private var restored = false

    var body: some View {
        Page(snapshot.recipe.title, second: "Saved \(snapshot.savedAt.whenInline).") {
            PageFigure(snapshot.recipe, width: 232).frame(maxWidth: .infinity)
            UnplacedNote(recipe: snapshot.recipe)
            Slab(note: "Saved copies stay unchanged.") {
                if !snapshot.recipe.purpose.isEmpty { ValueRow("Purpose", snapshot.recipe.purpose) }
                ValueRow("Scene", sceneLabel)
                DisclosureGroup("App positions") {
                    VStack(alignment: .leading, spacing: 10) { ForEach(LayoutPlacement(snapshot.recipe).apps, id: \.cell) { ValueRow($0.name, LayoutPlacement.place($0.cell)) } }
                }
                RowAction("Restore as draft", detail: "Replaces what is in the planner", verb: "Restore") { confirming = true }
                    .confirmationDialog("Replace the current draft?", isPresented: $confirming, titleVisibility: .visible) {
                        Button("Replace draft") { restore(); restored = true }
                        Button("Cancel", role: .cancel) { }
                    } message: { Text("Saved copies stay unchanged.") }
            }
        }
        .pinned { NavigationLink("Place it on your iPhone") { PlacementWalkthrough(snapshot: snapshot) }.buttonStyle(PrimaryButtonStyle()) }
        .leaves(when: restored)
    }

    private var sceneLabel: String {
        guard let id = snapshot.recipe.sceneID else { return "No scene" }
        return SceneLibraryStore.shared.state.scene(id)?.name ?? "\(snapshot.sceneNameAtSave ?? "Scene") (unavailable)"
    }
}
