import SwiftUI
import UniformTypeIdentifiers

/// Two jobs that meet in Gild: read a preset file into the staged changes, or write the staged changes to a file.
struct GildPresetFilesView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var t
    @State private var title = "My preset"
    @State private var pending: PortableEdits?
    @State private var pick = false
    @State private var save = false
    @State private var doc: StudioDataDocument?
    @State private var imported: Outcome?
    @State private var exported: Outcome?

    private struct Outcome { let kind: Notice.Kind, title: String; var detail: String? }
    private var ts: TweakState { model.tweaks }
    private var os: String { model.snapshot?.osVersion ?? UIDevice.current.systemVersion }
    private var edits: [(tweak: Tweak, value: PlistValue?)] {
        ts.staged.compactMap { id, value in TweakCatalog.tweak(id).map { ($0, value) } }.sorted { $0.tweak.title < $1.tweak.title }
    }

    var body: some View {
        Page("Preset files", second: pending == nil ? "Share a set of settings." : "Read it before you stage it.", hue: .lilac, art: .presets) {
            if let pending { review(pending) } else {
                bringIn
                writeOut
            }
        }
        .animation(Motion.settle, value: pending == nil)
        .modifier(PresetFileBar(pending: pending?.edits.count, staged: edits.count, nameIssue: nameIssue, stage: stage, discard: { pending = nil }, export: export))
        .fileImporter(isPresented: $pick, allowedContentTypes: [.json], onCompletion: read)
        .background {
            // A second file dialog needs a view of its own.
            Color.clear.fileExporter(isPresented: $save, document: doc, contentType: .json, defaultFilename: "Assay-preset.json") { result in
                doc = nil
                switch result {
                case .success: exported = Outcome(kind: .success, title: "Preset saved", detail: "It holds \(edits.count.of("setting")).")
                case .failure(let error) where (error as NSError).code != NSUserCancelledError: exported = Outcome(kind: .problem, title: "Could not save the preset.")
                default: break
                }
            }
        }
        .task {
            if !ts.loaded { await ts.load(engine: model.engine) }
            if AssayPreviewArguments.state("preset-import"), let mute = TweakCatalog.tweak("SBHideLowPowerAlerts"), let idle = TweakCatalog.tweak("SBMinimumLockscreenIdleTime"), let dots = TweakCatalog.tweak("BKDigitizerVisualizeTouches") {
                let sample: [String: PlistValue?] = [mute.id: nil, idle.id: .int(120), dots.id: .bool(true)]
                pending = try? PortableEdits.decode(PortableEdits.export(sample, name: "Workshop phone", os: os), os: os)
            }
        }
    }

    // MARK: Import

    private var bringIn: some View {
        Slab("Import", note: "Imports can only name known catalogue entries. An import never writes a device setting or triggers a shortcut.") {
            RowAction("Assay preset", detail: "A JSON file someone exported from Gild", glyph: .symbol("square.and.arrow.down"), verb: "Choose") { pick = true }
            if let imported { Notice(imported.kind, imported.title, detail: imported.detail).outcome() }
        }
    }

    private func read(_ result: Result<URL, Error>) {
        if let refusal = result.refusal { imported = Outcome(kind: .problem, title: "Not imported", detail: refusal) }
        guard case .success(let url) = result else { return }
        pending = nil; imported = nil; exported = nil
        do {
            let scope = url.startAccessingSecurityScopedResource()
            defer { if scope { url.stopAccessingSecurityScopedResource() } }
            let handle = try FileHandle(forReadingFrom: url)
            defer { try? handle.close() }
            pending = try PortableEdits.decode(handle.read(upToCount: 65537) ?? Data(), os: os)
        } catch {
            imported = Outcome(kind: .problem, title: "Not imported", detail: (error as? PortableEdits.Failure)?.localizedDescription ?? "Could not read the selected file.")
        }
    }

    private func review(_ preset: PortableEdits) -> some View {
        Slab(preset.title, note: "Where a setting is already staged, the imported value replaces yours. Your other staged changes stay as they are.", demo: model.engine.mode == .demo) {
            ForEach(preset.edits, id: \.id) { item in
                if let tweak = TweakCatalog.tweak(item.id) { line(tweak, value(item.value), now: true) }
            }
        }
    }

    private func stage() {
        guard let preset = pending else { return }
        do {
            let checked = try preset.checked(os: os)
            for (tweak, value) in checked { ts.stage(tweak, value: value) }
            pending = nil
            imported = Outcome(kind: .success, title: "\(preset.title) is staged", detail: "\(ts.stagedCount.of("change")) waiting in Gild. Nothing is applied yet.")
        } catch {
            pending = nil
            imported = Outcome(kind: .problem, title: "Not staged", detail: error.localizedDescription)
        }
    }

    // MARK: Export

    @ViewBuilder private var writeOut: some View {
        if edits.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle("Export")
                EmptyPlate("Nothing is staged.", detail: "Turn settings on or off in Gild first. Whatever you have staged there can be saved as a preset.")
                if let exported { Slab { Notice(exported.kind, exported.title, detail: exported.detail).outcome() } }
            }
        } else {
            Slab("Export", note: "Exported text edits contain the exact text you entered. No receipt history, device data or keys are included.") {
                FieldRow("Preset name", hint: nameIssue) { TextField("Preset name", text: $title).submitLabel(.done) }
                ForEach(edits, id: \.tweak.id) { line($0.tweak, $0.value, now: false) }
                if let exported { Notice(exported.kind, exported.title, detail: exported.detail).outcome() }
            }
        }
    }

    /// The same limits the file format checks, said while there is still time to change the name.
    private var nameIssue: String? {
        if title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return "Give the preset a name." }
        if title.utf8.count > 80 || title.unicodeScalars.contains(where: CharacterSet.controlCharacters.contains) { return "Use a shorter, plain name." }
        return nil
    }

    private func export() {
        exported = nil; imported = nil
        do { doc = StudioDataDocument(try PortableEdits.export(ts.staged, name: title, os: os)); save = true }
        catch { exported = Outcome(kind: .problem, title: "Not exported", detail: error.localizedDescription) }
    }

    // MARK: Rows

    private func value(_ value: PortableEdits.Value) -> PlistValue? {
        switch value { case .remove: nil; case .flag(let on): .bool(on); case .number(let n): .int(n); case .text(let text): .string(text) }
    }

    /// The picture shows what the file asks for.
    private func line(_ tweak: Tweak, _ value: PlistValue?, now: Bool) -> some View {
        // A number or a text has no “off”, so taking it out is said as that.
        let removes = value == nil && !tweak.isToggle, was = ts.loaded ? "\(tweak.words(ts.current[tweak.id])) now" : "Unknown now"
        let words = now ? was + (removes ? ", will be removed" : ", becomes \(tweak.words(value))") : removes ? "Removes the value" : "Sets \(tweak.words(value))"
        return HStack(spacing: 14) {
            SettingPicture(tweak, on: value != nil, value: value)
            VStack(alignment: .leading, spacing: 3) {
                Text(tweak.title).typeStyle(.body).foregroundStyle(t.ink)
                Text(words).typeStyle(.sub).foregroundStyle(t.ink2)
                Tag(style: tweak.tier.tag)
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
        .hairline(from: Metrics.rowH + TweakPicture.size.width + 14)
    }
}

/// The action that fits the moment: stage what was imported, or save what is staged.
private struct PresetFileBar: ViewModifier {
    let pending: Int?, staged: Int, nameIssue: String?
    let stage: () -> Void, discard: () -> Void, export: () -> Void
    func body(content: Content) -> some View {
        content.pinned(when: pending != nil || staged > 0) {
            if let pending {
                Button("Stage \(pending.of("change"))", action: stage).buttonStyle(PrimaryButtonStyle())
                Button("Discard import", action: discard).buttonStyle(SecondaryButtonStyle())
            } else {
                Button("Export \(staged.of("staged change"))", action: export).buttonStyle(PrimaryButtonStyle()).disabled(nameIssue != nil)
            }
        }
    }
}
