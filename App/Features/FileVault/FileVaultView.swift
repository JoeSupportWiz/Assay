import SwiftUI
import UniformTypeIdentifiers

@MainActor
struct FileVaultView: View {
    @Environment(\.theme) private var t
    @Environment(\.scenePhase) private var phase
    @AppStorage("vault.liveStatus") private var liveStatus = false
    /// iOS has a switch of its own for each app. It may have changed while Assay was away.
    @State private var allowed = true
    @State private var history = VaultHistory()
    @State private var reading = Reading.opening
    @State private var picking = false
    /// Set before the importer opens: saving picks many files, restoring picks one folder.
    @State private var next = Job.save
    /// What the progress and the outcome below belong to.
    @State private var job: Job?
    @State private var operation: UUID?
    @State private var step = ""
    @State private var outcome: Outcome?

    private enum Reading { case opening, again, done, failed }
    private enum Job: Equatable { case save, restore(snapshot: UUID, file: UUID) }
    private struct Outcome { let kind: Notice.Kind, title: String, detail: String? }

    private var second: String {
        if reading == .opening || reading == .again { return "Reading checkpoints." }
        guard !history.snapshots.isEmpty else { return reading == .failed || history.unreadable > 0 ? "No checkpoint could be read." : "Nothing saved yet." }
        return "\(history.snapshots.count.of("checkpoint")), \(history.snapshots.reduce(0) { $0 + $1.files.count }.of("file"))."
    }

    var body: some View {
        Page("File Vault", second: second, hue: .peach, art: .vault) {
            // The first reading takes a moment. What would have to make way for the list waits for it.
            if reading != .opening { contents }
        }
        .pinned {
            if operation != nil, job == .save {
                WorkingRow(step).frame(minHeight: 52)
            } else {
                Button("Choose files to save") { next = .save; picking = true }
                    .buttonStyle(PrimaryButtonStyle()).disabled(operation != nil)
            }
        }
        .animation(Motion.settle, value: operation)
        .fileImporter(isPresented: $picking, allowedContentTypes: next == .save ? [.item] : [.folder], allowsMultipleSelection: next == .save) { result in
            let chosen = next
            switch result {
            case .success(let urls):
                guard !urls.isEmpty else { return }
                Task { await perform(urls, chosen) }
            case .failure(let error):
                let e = error as NSError
                guard !(e.domain == NSCocoaErrorDomain && e.code == NSUserCancelledError) else { return }
                job = chosen
                outcome = Outcome(kind: .problem, title: "Files couldn’t open the selection", detail: "Try choosing it again.")
            }
        }
        .task {
            // The vault may still be busy with a save from before. The page waits a second for the list, but not for that.
            let late = Task { try? await Task.sleep(for: .seconds(1)); if !Task.isCancelled, reading == .opening { reading = .again } }
            await load(); late.cancel()
            if AssayPreviewArguments.state("vault-saved") { await seed() }
        }
    }

    @ViewBuilder private var contents: some View {
        if job == .save, let outcome { Slab { notice(outcome) } }
        if reading == .failed {
            Slab {
                Notice(.problem, "Couldn’t load the checkpoints", detail: "Unlock this iPhone and try again.")
                Button("Try again") { reading = .again; Task { await load() } }
            }
        }
        if history.unreadable > 0 {
            Slab { Notice(.caution, "\(history.unreadable.of("checkpoint")) can’t be read", detail: "Its information is damaged or unsupported, so it isn’t listed.") }
        }
        checkpoints
        limits
        Slab(note: "Shows the last reported step on the Lock Screen while a file is saved or restored. No filenames, no background keep-alive.") {
            Toggle("Live Activity", isOn: $liveStatus)
            if liveStatus, !allowed {
                Notice(.info, "Live Activities are off in iOS", detail: "Nothing shows until you turn them on for Assay in Settings.")
                Button("Open Settings") { if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) } }
            }
        }
        .onChange(of: phase, initial: true) { allowed = VaultStatusActivity.allowed }
    }

    // MARK: Checkpoints

    @ViewBuilder private var checkpoints: some View {
        if let latest = history.snapshots.first {
            Slab("Latest checkpoint", note: "Restoring writes a checked copy to a folder you choose. An existing file is never replaced.") {
                CheckpointLabel(snapshot: latest)
                files(latest)
            }
        } else if reading == .done, history.unreadable == 0 {
            EmptyPlate("Keep a copy before you change a file.", detail: "Choose files and Assay stores an exact copy of each, checked by its hash. Restore any of them to a folder later.")
        }
        if history.snapshots.count > 1 {
            Slab("Earlier") {
                ForEach(history.snapshots.dropFirst()) { snapshot in
                    DisclosureGroup {
                        SlabRows { files(snapshot) }.padding(.horizontal, -Metrics.rowH).padding(.vertical, -Metrics.rowV)
                    } label: { CheckpointLabel(snapshot: snapshot) }
                }
            }
        }
    }

    private func files(_ snapshot: VaultSnapshot) -> some View {
        ForEach(snapshot.files) { file in
            let mine = Job.restore(snapshot: snapshot.id, file: file.id)
            RowAction(file.name.breakable, detail: file.size.fileSize, glyph: .symbol(Self.symbol(file.name)), verb: "Restore") { next = mine; picking = true }
                .privacySensitive().disabled(operation != nil)
                .accessibilityHint("Choose a folder for a verified copy")
            if job == mine {
                if operation != nil { WorkingRow(step) } else if let outcome { notice(outcome) }
            }
        }
    }

    private func notice(_ o: Outcome) -> some View { Notice(o.kind, o.title, detail: o.detail).outcome() }

    private static func symbol(_ name: String) -> String {
        guard let type = UTType(filenameExtension: (name as NSString).pathExtension) else { return "doc" }
        if type.conforms(to: .image) { return "photo" }
        if type.conforms(to: .movie) { return "film" }
        if type.conforms(to: .audio) { return "waveform" }
        if type.conforms(to: .archive) { return "doc.zipper" }
        if type.conforms(to: .json) || type.conforms(to: .propertyList) || type.conforms(to: .sourceCode) { return "curlybraces" }
        return type.conforms(to: .text) || type.conforms(to: .pdf) ? "doc.text" : "doc"
    }

    private var limits: some View {
        Slab("What fits", note: "Identical contents are stored once. Copies stay in Assay after you restore them. Deleting Assay deletes the vault. This is not a device or app backup.") {
            ValueRow("Files in a checkpoint", "Up to 32")
            ValueRow("One file", "16 MB")
            ValueRow("One checkpoint", "64 MB")
        }
    }

    // MARK: Work

    private func load() async {
        do { history = try await VaultStore.shared.history(); reading = .done } catch { reading = .failed }
    }

    private func perform(_ urls: [URL], _ work: Job) async {
        guard operation == nil else { return }
        let token = UUID(), restoring = work != .save
        operation = token; job = work; outcome = nil
        var verified = false
        VaultStatusActivity.shared.start(id: token, restoring: restoring, enabled: liveStatus)
        defer { VaultStatusActivity.shared.end(id: token, verified: verified); operation = nil }
        step = "Opening selection…"
        let progress: @Sendable (String) -> Void = { message in
            DispatchQueue.main.async { if operation == token { step = message; VaultStatusActivity.shared.update(id: token, stage: message) } }
        }
        func stopped(_ kind: Notice.Kind, _ detail: String) { outcome = Outcome(kind: kind, title: restoring ? "Not restored" : "Not saved", detail: detail) }
        do {
            switch work {
            case .restore(let snapshot, let file):
                try await VaultStore.shared.restore(snapshot: snapshot, file: file, to: urls[0], progress: progress)
                outcome = Outcome(kind: .success, title: "Verified copy saved", detail: "In the folder you chose.")
            case .save:
                let saved = try await VaultStore.shared.checkpoint(urls, progress: progress)
                history.snapshots.insert(saved, at: 0)
                reading = .done
                outcome = Outcome(kind: .success, title: "Checkpoint saved and verified", detail: "\(saved.files.count.of("file")), \(saved.size.fileSize).")
            }
            verified = true
            Haptics.success()
        } catch let fault as VaultFault { stopped(.problem, fault.rawValue) }
        catch is CancellationError { stopped(.info, "Operation cancelled.") }
        catch { stopped(.problem, "Could not complete the operation. Check file availability, free space and access.") }
        if !verified { Haptics.warning() }
    }

    /// CI only: saves generated files twice through the real store, so a checkpoint that reuses bytes can be photographed.
    private func seed() async {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("vault-sample", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for round in 1...2 {
            let urls = [("Home layout.json", 48_200), ("Dusk wallpaper.png", 3_420_000), ("Field notes.txt", 912_600 * round)].map { name, size in
                let url = folder.appendingPathComponent(name)
                try? Data(repeating: UInt8(name.count), count: size).write(to: url)
                return url
            }
            await perform(urls, .save)
        }
    }
}

extension VaultSnapshot {
    var size: Int { files.reduce(0) { $0 + $1.size } }
}

/// When it was saved, how much it holds, and how much of that was new.
private struct CheckpointLabel: View {
    @Environment(\.theme) private var t
    let snapshot: VaultSnapshot
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(snapshot.date.when).typeStyle(.headline).foregroundStyle(t.ink)
                Text("\(snapshot.files.count.of("file")), \(snapshot.size.fileSize)").typeStyle(.sub).foregroundStyle(t.ink2).monospacedDigit()
            }
            // Older checkpoints didn't record the split, so they show none.
            if let stored = snapshot.storedBytes, let reused = snapshot.reusedBytes, stored + reused > 0 {
                VStack(alignment: .leading, spacing: 5) {
                    StorageBar(stored: stored, reused: reused)
                    Text(reused == 0 ? "All new" : stored == 0 ? "All \(reused.fileSize) already stored" : "\(stored.fileSize) new, \(reused.fileSize) already stored")
                        .typeStyle(.note).foregroundStyle(t.ink2).monospacedDigit()
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true).padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}

/// Solid was written this time. Dashed was already in the vault, so nothing was written.
private struct StorageBar: View {
    @Environment(\.theme) private var t
    let stored: Int, reused: Int
    var body: some View {
        GeometryReader { proxy in
            let share = CGFloat(stored) / CGFloat(max(stored + reused, 1)), room = proxy.size.width - (stored > 0 && reused > 0 ? 3 : 0)
            HStack(spacing: 3) {
                if stored > 0 { Capsule().fill(t.ink).frame(width: reused == 0 ? room : max(9, room * share)) }
                if reused > 0 { Capsule().strokeBorder(t.ink2, style: StrokeStyle(lineWidth: 1.2, dash: [3, 2.4])) }
            }
        }
        .frame(height: 9).accessibilityHidden(true)
    }
}
