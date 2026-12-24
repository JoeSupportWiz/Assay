import SwiftUI
import UniformTypeIdentifiers

/// Two jobs: send one scene as a file, or bring one in. Nothing leaves or arrives without its review sheet.
@MainActor struct SceneTransferView: View {
    @Environment(\.theme) private var t
    private let library = SceneLibraryStore.shared
    @State private var selected: UUID?
    @State private var includeNotes = false
    @State private var picking = false
    @State private var reading = false
    @State private var review: TransferReview?
    @State private var sent: Outcome?
    @State private var received: Outcome?

    private struct Outcome { let kind: Notice.Kind, title: String; var detail: String? }

    var body: some View {
        Page("Share scenes", second: "One scene, one file.") {
            outgoing
            incoming
        }
        .disabled(reading)
        .modifier(ReviewExportBar(ready: library.state.scene(selected) != nil) {
            guard let scene = library.state.scene(selected) else { return }
            do {
                review = try TransferReview(ScenePacket(scene: scene, includeNotes: includeNotes), importing: false)
                includeNotes = false
            } catch { sent = Outcome(kind: .problem, title: "Not ready to export", detail: error.localizedDescription) }
        })
        .animation(Motion.settle, value: selected)
        .onChange(of: selected) { _, _ in includeNotes = false; sent = nil }
        .fileImporter(isPresented: $picking, allowedContentTypes: [.json], onCompletion: read)
        .sheet(item: $review) { item in
            TransferReviewSheet(item: item) {
                if item.importing {
                    received = Outcome(kind: .success, title: "\(item.packet.name) is saved", detail: "It is a new scene. Your current appearance is unchanged.")
                } else {
                    sent = Outcome(kind: .success, title: "Scene exported", detail: "\(item.packet.name) is where you saved it.")
                }
                review = nil
            }
            .environment(\.theme, t)
        }
        .task {
            guard AssayPreviewArguments.state("scene-import"), review == nil else { return }
            let sample = SavedScene(name: "Harbour", appearance: SceneAppearance(theme: .wallpaper, palette: ScenePalettes.options[1].value), wallpaperNote: "The pier at low tide", widgetNote: "Weather, small, top left")
            review = try? TransferReview(ScenePacket(scene: sample, includeNotes: true), importing: true)
        }
    }

    // MARK: Export

    @ViewBuilder private var outgoing: some View {
        if !library.readable {
            Slab("Export") { Notice(.problem, "Saved scenes are unavailable", detail: SceneLibraryError.unavailable.localizedDescription) }
        } else if library.state.scenes.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle("Export")
                EmptyPlate("No scenes to share.", detail: "Save one in Scenes first. You can still import one below.")
            }
        } else {
            VStack(alignment: .leading, spacing: 14) {
                SectionTitle("Export")
                ScrollView(.horizontal) {
                    HStack(alignment: .top, spacing: 16) { ForEach(library.state.scenes) { choice($0) } }.padding(.horizontal, Metrics.margin)
                }
                .scrollIndicators(.hidden).padding(.horizontal, -Metrics.margin)
                Slab(note: "Name, theme and palette are shared. Notes are off by default; check them for private information before sharing.") {
                    Toggle("Include placement notes", isOn: $includeNotes).disabled(library.state.scene(selected) == nil)
                    if let sent { Notice(sent.kind, sent.title, detail: sent.detail) }
                }
            }
        }
    }

    private func choice(_ scene: SavedScene) -> some View {
        let on = scene.id == selected
        return Button { selected = on ? nil : scene.id; Haptics.selection() } label: {
            VStack(alignment: .leading, spacing: 10) {
                SceneDeckView(scene.appearance, width: 64, gap: 6)
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    if on { Image(systemName: "checkmark").font(.footnote.weight(.bold)) }
                    Text(verbatim: scene.name).typeStyle(.sub).fontWeight(on ? .bold : .semibold).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(t.ink)
            }
            .frame(width: 88, alignment: .leading).padding(8)
            .overlay { RoundedRectangle(cornerRadius: t.tileRadius, style: .continuous).strokeBorder(on ? t.ink : .clear, lineWidth: 2) }
            .padding(-8).contentShape(Rectangle())
        }
        .buttonStyle(CardButtonStyle()).padding(8).padding(.horizontal, -8)
        .accessibilityElement(children: .combine).accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
    }

    // MARK: Import

    private var incoming: some View {
        Slab("Import", note: "Review the fields before saving a new scene. Import never changes your appearance or replaces a saved scene.") {
            if reading { WorkingRow("Reading the scene") } else {
                RowAction("Scene file", detail: "A JSON file exported from Assay, up to 64 KiB", glyph: .symbol("square.and.arrow.down"), verb: "Choose") { received = nil; picking = true }
                    .disabled(!library.readable)
            }
            if let received { Notice(received.kind, received.title, detail: received.detail) }
        }
    }

    private func read(_ result: Result<URL, Error>) {
        switch result {
        case .failure(let error):
            if !Self.cancelled(error) { received = Outcome(kind: .problem, title: "Not imported", detail: "Could not open that file.") }
        case .success(let url):
            reading = true
            Task {
                defer { reading = false }
                do {
                    let packet = try await Task.detached(priority: .userInitiated) { try SceneJSONFile.read(url) }.value
                    review = try TransferReview(packet, importing: true)
                } catch {
                    received = Outcome(kind: .problem, title: "Not imported", detail: (error as? ScenePacket.Fault)?.localizedDescription ?? "Could not read that file.")
                }
            }
        }
    }

    fileprivate static func cancelled(_ error: Error) -> Bool {
        (error as NSError).domain == NSCocoaErrorDomain && (error as NSError).code == NSUserCancelledError
    }
}

private struct ReviewExportBar: ViewModifier {
    let ready: Bool, review: () -> Void
    init(ready: Bool, review: @escaping () -> Void) { self.ready = ready; self.review = review }
    func body(content: Content) -> some View {
        if ready { content.pinned { Button("Review export", action: review).buttonStyle(PrimaryButtonStyle()) } } else { content }
    }
}

private struct TransferReview: Identifiable {
    let id = UUID()
    let packet: ScenePacket
    let data: Data
    let importing: Bool
    init(_ packet: ScenePacket, importing: Bool) throws {
        self.data = try packet.encoded()
        self.packet = packet
        self.importing = importing
    }
}

/// What the file says, first as the scene it makes, then byte for byte.
@MainActor private struct TransferReviewSheet: View {
    @Environment(\.theme) private var t
    @Environment(\.dismiss) private var dismiss
    let item: TransferReview
    let finish: () -> Void
    @State private var exporting = false
    @State private var committed = false
    @State private var problem = ""

    private var notes: [(title: String, text: String)] {
        [("Wallpaper", item.packet.wallpaperNote), ("Icons", item.packet.iconNote), ("Widgets", item.packet.widgetNote)].compactMap { title, text in text.map { (title, $0) } }
    }

    var body: some View {
        SheetPage {
            Page(item.importing ? "Review import" : "Review export", heading: false) {
                if let scene = try? item.packet.newLocalScene() {
                    HStack(alignment: .center, spacing: 18) {
                        SceneDeckView(scene.appearance, width: 92, gap: 9)
                        VStack(alignment: .leading, spacing: 6) {
                            Text(verbatim: item.packet.name).typeStyle(.title).foregroundStyle(t.ink)
                            Text(scene.appearance.theme.title).typeStyle(.sub).foregroundStyle(t.ink2)
                            SwatchCard(scene.appearance.palette, height: 26).frame(maxWidth: 132)
                        }
                        .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                Slab("Notes", note: item.importing ? "Notes are reminders, not actions." : nil) {
                    if notes.isEmpty { Text("No notes in this file.").typeStyle(.body).foregroundStyle(t.ink2) }
                    ForEach(notes, id: \.title) { note in
                        VStack(alignment: .leading, spacing: 3) {
                            Text(note.title).typeStyle(.note).foregroundStyle(t.ink2)
                            Text(verbatim: note.text).typeStyle(.body).foregroundStyle(t.ink)
                        }
                        .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Slab("The whole file", note: item.importing ? "These are the only fields that will be copied." : "These are the exact contents of the JSON file. Cancel if anything here should stay private.") {
                    // Verbatim, not Markdown or attributed text. No URL or action dispatch. Sideways scrolling keeps its lines whole.
                    ScrollView(.horizontal) {
                        Text(verbatim: String(decoding: item.data, as: UTF8.self)).typeStyle(.monoSmall).foregroundStyle(t.ink).textSelection(.enabled).fixedSize().padding(.horizontal, Metrics.rowH)
                    }
                    .padding(.horizontal, -Metrics.rowH)
                }
            }
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
            .pinned {
                if !problem.isEmpty { Notice(.problem, item.importing ? "Not saved" : "Not exported", detail: problem) }
                if item.importing {
                    Button("Save as new scene", action: save).buttonStyle(PrimaryButtonStyle()).disabled(committed)
                } else {
                    Button("Export to Files") { exporting = true }.buttonStyle(PrimaryButtonStyle())
                }
            }
            .fileExporter(isPresented: $exporting, document: SceneJSONFile(data: item.data), contentType: .json, defaultFilename: "Assay-scene-v1.json") { result in
                switch result {
                case .success: finish()
                case .failure(let error): if !SceneTransferView.cancelled(error) { problem = "Could not export the file. Try another folder." }
                }
            }
        }
    }

    private func save() {
        guard !committed else { return }
        do {
            try SceneLibraryStore.shared.save(item.packet.newLocalScene(), creating: true)
            committed = true
            finish()
        } catch { problem = error.localizedDescription }
    }
}
