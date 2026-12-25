import SwiftUI
import UniformTypeIdentifiers

private struct BuildIPADocument: FileDocument {
    static let ipa = UTType(filenameExtension: "ipa") ?? .data
    static var readableContentTypes: [UTType] { [ipa] }
    var data: Data
    init(_ bytes: Data) { data = bytes }
    init(configuration: ReadConfiguration) throws { throw CocoaError(.fileReadUnsupportedScheme) }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}

/// Lists, checks and saves on one page: leaving it forgets the token and the bytes.
struct SignetBuildLibrary: View {
    @Environment(\.theme) private var t
    @State private var token = ""
    @State private var builds: [SignetBuildRef] = []
    @State private var selected: SignetBuildRef?
    @State private var verified: SignetVerifiedPayload?
    @State private var working: String?
    @State private var message: Message?
    @State private var exporting = false
    @State private var sequence = UUID()
    @State private var sample = false
    @FocusState private var typing: Bool
    private let client = SignetBuildClient()

    private struct Message { let kind: Notice.Kind, title: String, detail: String? }

    private var second: String {
        if verified != nil { return "1 build checked." }
        return builds.isEmpty ? "Unsigned, straight from GitHub." : "\(builds.count.of("build")) available."
    }

    var body: some View {
        Page("Assay builds", second: second, hue: .butter, art: .builds) {
            if verified == nil { access }
            if !builds.isEmpty, verified == nil { list }
            if let selected, verified == nil { archive(selected) }
            if let verified { checked(verified) }
            if builds.isEmpty, message == nil {
                EmptyPlate("Builds will be listed here.", detail: "Choose one and Assay checks its workflow, source revision and SHA-256. Then save the IPA and open it in Signet.")
            }
        }
        .pinned { action }
        .animation(Motion.settle, value: working)
        .fileExporter(isPresented: $exporting, document: verified.map { BuildIPADocument($0.bytes) }, contentType: BuildIPADocument.ipa,
                      defaultFilename: "Assay-\(selected.map { String($0.sha.prefix(8)) } ?? "unsigned")") { result in
            switch result {
            case .success: message = Message(kind: .success, title: "Saved", detail: "Open the file in Signet to inspect its app and extension before signing.")
            case .failure(let error):
                guard (error as NSError).code != NSUserCancelledError else { return }
                message = Message(kind: .problem, title: "IPA not saved", detail: "Choose another folder in Files. The checked build is still here.")
            }
        }
        .onChange(of: token) { _, _ in builds = []; selected = nil; verified = nil; message = nil }
        .task { if AssayPreviewArguments.has("-state") { await seed() } }
        .onDisappear { sequence = UUID(); token = ""; builds = []; selected = nil; verified = nil; working = nil }
    }

    @ViewBuilder private var action: some View {
        if let working {
            WorkingRow(working).frame(minHeight: 52)
        } else if verified != nil {
            Button("Save IPA to Files") { exporting = true }.buttonStyle(PrimaryButtonStyle())
            Button("Choose another build") { withAnimation(Motion.settle) { verified = nil; selected = nil; message = nil } }.buttonStyle(SecondaryButtonStyle())
        } else if let selected {
            Button("Download and verify") { download(selected) }.buttonStyle(PrimaryButtonStyle()).disabled(token.isEmpty)
        } else {
            if token.isEmpty { BarNote("Enter a read token to list builds.") }
            Button(builds.isEmpty ? "List available builds" : "List again") { typing = false; fetchList() }.buttonStyle(PrimaryButtonStyle()).disabled(token.isEmpty)
        }
    }

    // MARK: Parts

    private var access: some View {
        Slab(note: "Use a fine-grained GitHub token restricted to this repository with Actions: Read. Kept in memory on this screen only. No Apple login is needed. Listing sends a request to GitHub.") {
            ValueRow("Repository", SignetBuildRef.repo)
            FieldRow("Read token") {
                SecureField("Read token", text: $token, prompt: Text("github_pat_…").foregroundStyle(t.ink2))
                    .textInputAutocapitalization(.never).autocorrectionDisabled(true).privacySensitive().focused($typing).disabled(working != nil)
            }
            if selected == nil, let message { Notice(message.kind, message.title, detail: message.detail).outcome() }
        }
    }

    private var list: some View {
        Slab("Choose a build", demo: sample) {
            ForEach(builds) { b in
                ChoiceRow(b.made.map { "Built \($0.whenInline)" } ?? "Run ID \(String(b.run))", detail: "\(b.branch), \(b.sha.prefix(10)), \(b.size.fileSize)", selected: selected?.id == b.id) {
                    selected = b; verified = nil; message = nil; Haptics.selection()
                }
                .disabled(working != nil)
            }
            if selected != nil { Button("List again") { fetchList() }.disabled(working != nil || token.isEmpty) }
        }
    }

    private func archive(_ b: SignetBuildRef) -> some View {
        Slab("Before you download", note: "Checks the GitHub workflow, source revision and archive SHA-256 before accepting the IPA. This does not establish an Apple signature or install anything.") {
            ValueRow("GitHub run ID", String(b.run), mono: true)
            ValueRow("Archive size", b.size.fileSize)
            digest("Expected archive SHA-256", b.digest)
            if let message { Notice(message.kind, message.title, detail: message.detail).outcome() }
        }
    }

    private func checked(_ v: SignetVerifiedPayload) -> some View {
        Slip(tail: .none, draft: sample) {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text("Archive integrity verified").typeStyle(.sub).foregroundStyle(t.ink2)
                        if sample { DemoStamp() }
                    }
                    Text("Assay \(v.version) (\(v.build))").typeStyle(.title).foregroundStyle(t.ink)
                    Text("With \(v.parts.of("extension")), unsigned").typeStyle(.sub).foregroundStyle(t.ink2)
                }
                .fixedSize(horizontal: false, vertical: true).accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
                HallmarkRow {
                    Hallmark(shape: .shield, sign: .symbol("gearshape"), caption: "GitHub workflow", finish: .verified)
                    Hallmark(shape: .arch, sign: .symbol("arrow.triangle.branch"), caption: "Source revision", finish: .verified)
                    Hallmark(shape: .cut, sign: .symbol("checkmark"), caption: "SHA-256", finish: .verified)
                    Hallmark(shape: .oval, sign: .symbol("signature"), caption: "Apple signing not checked", finish: .open)
                }
                Hairline()
                digest("IPA SHA-256", v.digest)
                if let message { Hairline(); Notice(message.kind, message.title, detail: message.detail).outcome() }
            }
        } stub: { EmptyView() }
    }

    private func digest(_ name: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(name).typeStyle(.note).foregroundStyle(t.ink2)
            Fingerprint(value)
        }
    }

    // MARK: Work

    private func fetchList() {
        let op = UUID(), key = token.trimmingCharacters(in: .whitespacesAndNewlines)
        sequence = op; selected = nil; verified = nil; message = nil; working = "Reading GitHub artifact metadata…"
        Task {
            do {
                let found = try await client.list(key)
                guard sequence == op else { return }
                builds = found
                if found.isEmpty { message = Message(kind: .info, title: "No builds to list", detail: "GitHub has no current, eligible unsigned IPA artifacts.") }
            } catch {
                guard sequence == op else { return }
                message = Message(kind: .problem, title: "Not listed", detail: (error as? BuildFetchError)?.rawValue ?? "Cannot list builds.")
            }
            working = nil
        }
    }
    private func download(_ ref: SignetBuildRef) {
        let op = UUID(), key = token.trimmingCharacters(in: .whitespacesAndNewlines)
        sequence = op; verified = nil; message = nil; working = "Verifying workflow and downloaded bytes…"
        Task {
            do {
                let payload = try await client.fetch(ref, key: key)
                guard sequence == op else { return }
                verified = payload
                Haptics.success()
            } catch {
                guard sequence == op else { return }
                message = Message(kind: .problem, title: "Not accepted", detail: (error as? BuildFetchError)?.rawValue ?? "Cannot verify this archive. Nothing was exported.")
                Haptics.warning()
            }
            working = nil
        }
    }

    /// CI only: made-up builds, never fetched.
    private func seed() async {
        guard AssayPreviewArguments.state("builds-listed") || AssayPreviewArguments.state("build-verified") else { return }
        token = "sample"
        try? await Task.sleep(for: .milliseconds(400))
        func hex(_ seed: Int, _ count: Int) -> String { (0..<count).map { String(($0 * seed + 5) % 16, radix: 16) }.joined() }
        builds = [(17_822_701_234, 7, 8_912_004, 2.0), (17_809_338_120, 11, 8_904_120, 26), (17_754_610_987, 3, 8_731_552, 79)].map { run, seed, size, hours in
            SignetBuildRef(id: run, run: run, sha: hex(seed, 40), branch: "main", digest: hex(seed + 2, 64), size: size, made: Date(timeIntervalSinceNow: -hours * 3600))
        }
        sample = true; selected = builds[0]
        if AssayPreviewArguments.state("build-verified") { verified = SignetVerifiedPayload(bytes: Data(), digest: hex(13, 64), version: "1.0", build: "214", parts: 1) }
    }
}
