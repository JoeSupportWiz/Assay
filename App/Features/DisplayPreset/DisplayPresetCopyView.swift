import SwiftUI
import UniformTypeIdentifiers

/// Turns two known switches off in a *copy* of an exported preset. The phone and the original are never touched.
struct DisplayPresetCopyView: View {
    @Environment(\.theme) private var t
    @State private var review: DisplayPresetCopy?
    @State private var file: String?
    @State private var picking = false
    @State private var saving = false
    @State private var busy = false
    @State private var saved: String?
    @State private var problem: (title: String, detail: String)?

    private var pending: Bool { review?.changed.isEmpty == false && saved == nil }
    private var second: String {
        guard let review else { return "Turn two switches off in a copy." }
        if saved != nil { return "A new copy is saved." }
        return review.changed.isEmpty ? "Nothing to change in this file." : "\(review.changed.count.of("switch")) to turn off."
    }

    var body: some View {
        Page("Display preset", second: second, hue: .lilac, art: .copied) {
            if let problem { Slab { Notice(.problem, problem.title, detail: problem.detail).outcome() } }
            Slab(file?.breakable ?? "The two switches", note: review == nil ? nil : "Review any other selections separately.") {
                line(DisplayPresetCopy.clock, "Recording clock override", "Keeps the status bar at 9:41")
                line(DisplayPresetCopy.line, "Red/green unlock line", "Draws a line across the Lock Screen")
            }
            if let saved { Slab { Notice(.success, "Saved and read back", detail: "\(saved). Your original and phone settings were not changed.").outcome() } }
            Slab("What this does", note: "Assay checks only these two entries. It never opens another app’s private data.") {
                Text("This edits a file, not the iPhone. Keep the original.").typeStyle(.body).foregroundStyle(t.ink)
                Text("Use the new copy instead of the old preset if you want these switches off in future. It does not undo an earlier system change.").typeStyle(.body).foregroundStyle(t.ink)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .toolbar { ToolbarItem(placement: .primaryAction) { if review != nil { Button("Another file", systemImage: "folder") { picking = true }.disabled(busy) } } }
        .pinned {
            if busy {
                WorkingRow(pending ? "Saving a separate copy" : "Reading the preset").frame(minHeight: 52)
            } else if pending {
                Button("Save a separate copy") { saving = true }.buttonStyle(PrimaryButtonStyle())
            } else {
                if review == nil { BarNote("A GoldenNugget preset you exported, or its autosave.json.") }
                Button(review == nil ? "Choose a preset from Files" : "Choose another preset") { picking = true }.buttonStyle(PrimaryButtonStyle())
            }
        }
        .animation(Motion.settle, value: saved)
        .fileImporter(isPresented: $picking, allowedContentTypes: [.json], allowsMultipleSelection: false) { result in
            switch result {
            case .success(let urls): if let url = urls.first { read(url) }
            case .failure(let error): refused(error, "File not read", "Try choosing it again in Files.")
            }
        }
        // A second picker needs a view of its own.
        .background(Color.clear.fileImporter(isPresented: $saving, allowedContentTypes: [.folder]) { result in
            switch result {
            case .success(let folder): if let review { save(review, in: folder) }
            case .failure(let error): refused(error, "Copy not saved", "Choose another folder in Files.")
            }
        })
        .onAppear(perform: preview)
    }

    // MARK: One switch

    /// What it draws on the phone, what the file says, and what the copy will say.
    private func line(_ key: String, _ title: String, _ detail: String) -> some View {
        let changed = review?.changed.contains(key) ?? false, present = review?.present.contains(key) ?? false
        return HStack(alignment: .top, spacing: 14) {
            SettingPicture(key, on: review == nil || (changed && saved == nil), tier: .reversible)
            VStack(alignment: .leading, spacing: 7) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).typeStyle(.headline).foregroundStyle(t.ink)
                    Text(detail).typeStyle(.sub).foregroundStyle(t.ink2)
                }
                .fixedSize(horizontal: false, vertical: true)
                if review != nil {
                    if changed {
                        HStack(spacing: 7) {
                            ValuePill("on", .present)
                            Image(systemName: "arrow.right").font(.footnote.weight(.semibold)).foregroundStyle(t.ink2).accessibilityLabel("becomes")
                            ValuePill("off", .absent)
                            Text("in the copy").typeStyle(.sub).foregroundStyle(t.ink2)
                        }
                    } else {
                        HStack(spacing: 7) {
                            ValuePill(present ? "off" : "not listed", present ? .absent : .unknown)
                            Text(present ? "Already off" : "Not in this preset").typeStyle(.sub).foregroundStyle(t.ink2)
                        }
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 3).accessibilityElement(children: .combine)
    }

    // MARK: Files

    private func refused(_ error: Error, _ title: String, _ detail: String) {
        if (error as NSError).code != NSUserCancelledError { problem = (title, detail) }
    }

    private func read(_ url: URL) {
        // The file being read replaces the last one, even if it turns out to be no good.
        busy = true; problem = nil; review = nil; file = nil; saved = nil
        Task { @MainActor in
            defer { busy = false }
            do {
                review = try await Task.detached(priority: .userInitiated) {
                    let access = url.startAccessingSecurityScopedResource(); defer { if access { url.stopAccessingSecurityScopedResource() } }
                    guard url.isFileURL, try url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true else { throw DisplayPresetCopy.Issue.invalid }
                    let handle = try FileHandle(forReadingFrom: url); defer { try? handle.close() }
                    var data = Data()
                    while data.count <= DisplayPresetCopy.limit {
                        guard let block = try handle.read(upToCount: min(65536, DisplayPresetCopy.limit + 1 - data.count)), !block.isEmpty else { break }
                        data.append(block)
                    }
                    return try DisplayPresetCopy.review(data)
                }.value
                file = url.lastPathComponent
            } catch let issue as DisplayPresetCopy.Issue {
                problem = ("Preset not used", issue.localizedDescription)
            } catch {
                problem = ("File not read", "Couldn’t read that file. The original was not changed.")
            }
        }
    }

    private func save(_ review: DisplayPresetCopy, in folder: URL) {
        busy = true; problem = nil
        Task { @MainActor in
            defer { busy = false }
            do {
                saved = try await Task.detached(priority: .userInitiated) {
                    let access = folder.startAccessingSecurityScopedResource(); defer { if access { folder.stopAccessingSecurityScopedResource() } }
                    let target = folder.appendingPathComponent("Assay-display-off-\(UUID().uuidString.prefix(8)).json")
                    try review.data.write(to: target, options: .withoutOverwriting)
                    guard try Data(contentsOf: target) == review.data else { throw CocoaError(.fileReadCorruptFile) }
                    return target.lastPathComponent
                }.value
            } catch {
                problem = ("Copy not verified", "Could not verify a new copy in that folder. Check Files; the original was not overwritten.")
            }
        }
    }

    /// CI only: a preset with one switch on and one off.
    private func preview() {
        guard AssayPreviewArguments.state("preset-read"), review == nil else { return }
        let sample = #"{"metadata":{"version":2},"tweaks":{"\#(DisplayPresetCopy.clock)":{"enabled":true},"\#(DisplayPresetCopy.line)":{"enabled":false}}}"#
        review = try? DisplayPresetCopy.review(Data(sample.utf8)); file = "Desk setup.json"
    }
}
