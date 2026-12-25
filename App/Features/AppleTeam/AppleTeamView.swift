import CryptoKit
import SwiftUI
import UniformTypeIdentifiers

private struct TeamProfileDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.data] }
    var data: Data
    init(_ data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws { throw CocoaError(.fileReadUnsupportedScheme) }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}

/// Everything happens on this one page: leaving it wipes the key and all IDs.
@MainActor struct AppleTeamView: View {
    @Environment(\.theme) private var t
    @State private var issuer = ""
    @State private var keyID = ""
    @State private var name = ""
    @State private var bundle = ""
    @State private var certificate = ""
    @State private var phone = ""
    @State private var message: Message?
    @State private var credential: TeamCredential?
    @State private var inventory: TeamInventory?
    @State private var review: Review?
    @State private var exported: TeamProfileDocument?
    @State private var made: TeamGrant?
    @State private var pick = false
    @State private var busy = false
    @State private var save = false
    /// Whether the returned profile has been saved to Files. Until then the only copy is here.
    @State private var kept = false
    @State private var leaving = false
    @State private var sample = false
    @State private var generation = UUID()

    private struct Message { let kind: Notice.Kind, title: String, detail: String? }
    private struct Review: Identifiable { let id = UUID(), grant: TeamGrant }

    private var second: String {
        if exported != nil { return "Your profile is ready to save." }
        if let inventory { return "\(inventory.bundles.count.of("app ID")), \(inventory.certs.count.of("certificate")), \(inventory.devices.count.of("device"))." }
        return credential == nil ? "Make a development profile." : "Key loaded. Nothing sent yet."
    }

    var body: some View {
        Page("Developer team", second: second, hue: .butter, art: .team) {
            if let message { Slab { Notice(message.kind, message.title, detail: message.detail).outcome() } }
            if credential == nil { connect; promises }
            else if let made, exported != nil { profile(made) }
            else if let inventory { request(inventory) }
            else { promises }
            if credential != nil {
                Slab(note: exported == nil || kept ? nil : "Save the profile first. Leaving this page or disconnecting drops this copy.") {
                    if !keyID.isEmpty { ValueRow("Key in memory", keyID, mono: true) }
                    if inventory != nil, exported == nil { RowAction("Team records", detail: "Added something in the developer portal? Read them again.", verb: "Reload") { load() }.disabled(busy) }
                    if exported != nil, !kept { RowRemove("Disconnect and forget key", asking: Self.unsaved("Disconnect anyway")) { forget() } }
                    else { Button("Disconnect and forget key", role: .destructive) { forget() } }
                }
            }
        }
        .pinned { action }
        .fileImporter(isPresented: $pick, allowedContentTypes: [.data]) { result in
            if let refusal = result.refusal { message = Message(kind: .problem, title: "Key not loaded", detail: refusal) }
            guard case .success(let url) = result else { return }
            do {
                credential = try TeamCredential.load(url: url, issuer: issuer, keyID: keyID)
                message = Message(kind: .success, title: "Key loaded locally", detail: "No connection has been made.")
            } catch { message = Message(kind: .problem, title: "Key not loaded", detail: (error as? TeamError)?.localizedDescription ?? "Could not read the selected API key.") }
        }
        .sheet(item: $review) { asked in
            TeamReviewSheet(grant: asked.grant) { if let inventory { create(asked.grant, inventory) } }.environment(\.theme, t)
        }
        .fileExporter(isPresented: $save, document: exported, contentType: .data, defaultFilename: "Assay-Development.mobileprovision") { result in
            switch result {
            case .success: kept = true; message = Message(kind: .success, title: "Profile saved", detail: "It contains device and team identifiers, so keep it private.")
            case .failure(let error):
                guard (error as NSError).code != NSUserCancelledError else { return }
                message = Message(kind: .problem, title: "Profile not saved", detail: "Choose another folder in Files. The profile is still here.")
            }
        }
        .task { if AssayPreviewArguments.has("-state") { seed() } }
        .onDisappear { forget() }
    }

    // MARK: The one thing to do next

    @ViewBuilder private var action: some View {
        if busy {
            WorkingRow("Contacting Apple…").frame(minHeight: 52)
        } else if credential == nil {
            if let missing = missingKey { BarNote(missing) }
            Button("Choose team API key (.p8)") { pick = true }.buttonStyle(PrimaryButtonStyle()).disabled(missingKey != nil)
        } else if exported != nil {
            Button("Save profile to Files") { save = true }.buttonStyle(PrimaryButtonStyle())
            Button("Prepare another target") { if kept { another() } else { leaving = true } }.buttonStyle(SecondaryButtonStyle())
                .confirmationDialog(Self.unsaved("").title, isPresented: $leaving, titleVisibility: .visible) {
                    Button("Discard this copy", role: .destructive) { another() }
                    Button("Cancel", role: .cancel) {}
                } message: { Text(Self.unsaved("").message) }
        } else if let inventory {
            let ready = grant(inventory)
            if ready == nil { BarNote(missingChoice(inventory)) }
            Button("Review profile request") { review = ready.map { Review(grant: $0) } }.buttonStyle(PrimaryButtonStyle()).disabled(ready == nil)
        } else {
            Button("Load team from Apple") { load() }.buttonStyle(PrimaryButtonStyle())
        }
    }
    private var missingKey: String? {
        if UUID(uuidString: issuer) == nil { return "Enter the issuer ID first. It is a UUID." }
        return keyID.count == 10 ? nil : "Enter the 10-character key ID."
    }
    private static func unsaved(_ verb: String) -> RowQuestion {
        RowQuestion(title: "Leave this profile behind?", message: "You haven’t saved it. It stays in your Apple account, and you can download it from the developer portal.", verb: verb)
    }
    private func another() { withAnimation(Motion.settle) { exported = nil; made = nil }; name = ""; message = nil }

    private func missingChoice(_ inventory: TeamInventory) -> String {
        if inventory.bundles.isEmpty || inventory.certs.isEmpty || inventory.devices.isEmpty { return "Add what’s missing in the developer portal, then reload." }
        if name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return "Name the profile first." }
        if !inventory.bundles.contains(where: { $0.id == bundle }) { return "Choose an app ID." }
        if !inventory.certs.contains(where: { $0.id == certificate }) { return "Choose a certificate." }
        if !inventory.devices.contains(where: { $0.id == phone }) { return "Choose a device." }
        return "Use a name of up to 80 characters and a certificate that hasn’t expired."
    }

    // MARK: Connect

    private var connect: some View {
        Slab("Team API key") {
            FieldRow("Issuer ID", hint: "A UUID. App Store Connect shows it above your team keys.") {
                TextField("Issuer ID", text: $issuer, prompt: Text("Team UUID").foregroundStyle(t.ink2)).textInputAutocapitalization(.never).autocorrectionDisabled()
            }
            FieldRow("Key ID", hint: "10 characters.") {
                TextField("Key ID", text: $keyID, prompt: Text("Key ID").foregroundStyle(t.ink2)).textInputAutocapitalization(.characters).autocorrectionDisabled()
            }
        }
    }
    private var promises: some View {
        Slab("What happens to the key", note: "It needs access to Certificates, Identifiers & Profiles.") {
            RowLabel("It stays in memory", detail: "Only while this screen is open.", glyph: .symbol("memorychip")).hairline(from: Metrics.glyphInset)
            RowLabel("Apple gets a five-minute token", detail: "Not the key itself.", glyph: .symbol("clock")).hairline(from: Metrics.glyphInset)
            RowLabel("No Apple ID password", detail: "Assay never asks for one.", glyph: .symbol("key.slash")).hairline(from: Metrics.glyphInset)
        }
    }

    // MARK: Request

    private func request(_ inventory: TeamInventory) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            Slab("Development profile", demo: sample) {
                FieldRow("New profile name") { TextField("New profile name", text: $name, prompt: Text("Field Notes development").foregroundStyle(t.ink2)).autocorrectionDisabled() }
                choice("App ID", inventory.bundles, $bundle, none: "This team has no explicit iOS app ID. Add one in the developer portal, then load the team again.")
                choice("Certificate", inventory.certs, $certificate, none: "This team has no current development certificate.")
                choice("Device", inventory.devices, $phone, none: "This team has no enabled iOS device.")
            }
            NoteText("Selecting a certificate does not mean its private signing key is on this iPhone.\(inventory.limited ? " Only the first 200 entries of each resource were loaded. Use the developer portal if a target is missing." : "")")
            NoteText("Creates one profile for the selected app or extension and one registered device. Existing identifiers, capabilities and certificates are not changed. This is provisioning, not IPA signing.")
        }
    }

    @ViewBuilder private func choice(_ label: String, _ items: [TeamItem], _ binding: Binding<String>, none: String) -> some View {
        if items.isEmpty {
            Notice(.caution, "No \(label.prefix(1).lowercased() + label.dropFirst()) to choose", detail: none)
        } else {
            FieldRow(label) {
                Menu {
                    Picker(label, selection: binding) { ForEach(items) { Text(Self.name($0)).tag($0.id) } }
                } label: {
                    HStack(spacing: 8) {
                        Text(items.first { $0.id == binding.wrappedValue }.map { Self.name($0).breakable } ?? "Choose from \(items.count)")
                            .foregroundStyle(binding.wrappedValue.isEmpty ? t.ink2 : t.ink).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 4)
                        Chevron(symbol: "chevron.up.chevron.down")
                    }
                    .typeStyle(.body).frame(minHeight: 28).contentShape(Rectangle())
                }
                .accessibilityLabel(label).accessibilityValue(items.first { $0.id == binding.wrappedValue }.map(Self.name) ?? "Not chosen")
            }
        }
    }
    /// Certificates carry their expiry and the end of their ID, because their names repeat.
    static func name(_ item: TeamItem) -> String {
        item.expires.map { "\(item.title), expires \($0.formatted(date: .abbreviated, time: .omitted)), …\(item.id.suffix(4))" } ?? item.title
    }

    // MARK: Result

    private func profile(_ grant: TeamGrant) -> some View {
        Slip(tail: .none, draft: sample) {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text("Development profile").typeStyle(.sub).foregroundStyle(t.ink2)
                        if sample { DemoStamp() }
                    }
                    Text(grant.name).typeStyle(.title).foregroundStyle(t.ink)
                }
                .fixedSize(horizontal: false, vertical: true).accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
                HallmarkRow {
                    Hallmark(shape: .shield, sign: .symbol("checkmark"), caption: "Returned by Apple", finish: .verified)
                    Hallmark(shape: .arch, sign: .symbol("square.and.arrow.down"), caption: "Not installed", finish: .open)
                    Hallmark(shape: .cut, sign: .symbol("signature"), caption: "Nothing signed", finish: .open)
                }
                Hairline()
                ValueRow("App ID", grant.bundle.title, mono: true)
                ValueRow("Certificate", Self.name(grant.cert))
                ValueRow("Device", grant.device.title)
            }
        } stub: { EmptyView() }
    }

    // MARK: Work

    private func grant(_ inventory: TeamInventory) -> TeamGrant? {
        guard let b = inventory.bundles.first(where: { $0.id == bundle }), let c = inventory.certs.first(where: { $0.id == certificate }),
              let p = inventory.devices.first(where: { $0.id == phone }) else { return nil }
        let g = TeamGrant(name: name, bundle: b, cert: c, device: p)
        return (try? g.body(in: inventory)) == nil ? nil : g
    }
    private func forget() {
        generation = UUID(); credential = nil; inventory = nil; exported = nil; made = nil; review = nil; busy = false; sample = false
        issuer = ""; keyID = ""; name = ""; bundle = ""; certificate = ""; phone = ""; message = nil
    }
    private func load() {
        guard !busy, let c = credential else { return }
        let g = UUID()
        generation = g; busy = true; inventory = nil; review = nil; exported = nil; message = nil
        Task {
            defer { if generation == g { busy = false } }
            do {
                let found = try await TeamPortal(cred: c).inventory()
                guard generation == g else { return }
                inventory = found; message = Message(kind: .success, title: "Team loaded", detail: "These records came from Apple. No account changes.")
            } catch {
                if generation == g { message = Message(kind: .problem, title: "Team not loaded", detail: (error as? TeamError)?.localizedDescription ?? "Could not load team inventory.") }
            }
        }
    }
    private func create(_ request: TeamGrant, _ inventory: TeamInventory) {
        guard !busy, let c = credential else { return }
        busy = true; message = nil
        let g = UUID()
        generation = g
        Task {
            defer { if generation == g { busy = false } }
            do {
                let data = try await TeamPortal(cred: c).create(request, in: inventory)
                guard generation == g else { return }
                withAnimation(Motion.settle) { exported = TeamProfileDocument(data); made = request; kept = false }
                message = Message(kind: .success, title: "Apple returned a development profile", detail: "Save it locally. It contains device and team identifiers.")
            } catch {
                if generation == g { message = Message(kind: .problem, title: "Check the portal before trying again", detail: (error as? TeamError)?.localizedDescription ?? "Creation could not be verified. Check your team’s portal before retrying.") }
            }
        }
    }

    /// CI only: a made-up team and a throwaway key. Nothing is sent.
    private func seed() {
        let loaded = AssayPreviewArguments.state("team-loaded"), returned = AssayPreviewArguments.state("team-profile"), asking = AssayPreviewArguments.state("team-review")
        guard loaded || returned || asking else { return }
        credential = try? TeamCredential(issuer: UUID().uuidString, keyID: "SAMPLE1234", pem: P256.Signing.PrivateKey().pemRepresentation)
        keyID = "SAMPLE1234"; sample = true
        let app = TeamItem(id: "a1", title: "com.example.fieldnotes"), extra = TeamItem(id: "a2", title: "com.example.fieldnotes.widget")
        let cert = TeamItem(id: "CERT7F3A", title: "Apple Development: Sample", expires: Date(timeIntervalSinceNow: 210 * 86_400)), device = TeamItem(id: "d1", title: "Sample iPhone")
        inventory = TeamInventory(bundles: [app, extra], certs: [cert], devices: [device], limited: false)
        name = "Field Notes development"; bundle = "a1"; certificate = "CERT7F3A"
        let grant = TeamGrant(name: name, bundle: app, cert: cert, device: device)
        if returned { exported = TeamProfileDocument(Data()); made = grant }
        if asking { phone = "d1"; review = Review(grant: grant) }
    }
}

/// The one action that changes an Apple account, reviewed like any other change.
private struct TeamReviewSheet: View {
    @Environment(\.dismiss) private var dismiss
    let grant: TeamGrant, create: () -> Void
    var body: some View {
        SheetPage {
            Page("Create this profile?", second: "One change in your Apple account.") {
                Slab(note: "Makes one change on Apple’s server. Nothing is installed.") {
                    ValueRow("Name", grant.name)
                    ValueRow("App ID", grant.bundle.title, mono: true)
                    ValueRow("Certificate", AppleTeamView.name(grant.cert))
                    ValueRow("Device", grant.device.title)
                }
            }
            .pinned { Button("Create development profile") { create(); dismiss() }.buttonStyle(PrimaryButtonStyle()) }
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }
}
