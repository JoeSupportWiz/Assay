import SwiftUI
import UniformTypeIdentifiers

private enum PreflightPick { case certificate, profiles }
private typealias ProfileRead = Result<SignerProfileClaims, SignerPreflightError>

// File I/O and parsing run serially off the UI actor. No selected URLs are stored.
private actor PreflightLoader {
    func certificate(_ url: URL) throws -> SignerPublicCertificate { try SignerPreflightReader.certificate(url) }
    func profiles(_ urls: [URL]) throws -> [ProfileRead] {
        try urls.map { url in
            try Task.checkCancellation()
            do { return .success(try SignerPreflightReader.profile(url)) }
            catch { return .failure(error as? SignerPreflightError ?? .file) }
        }
    }
}

struct SignerPreflightView: View {
    @Environment(\.theme) private var t
    @State private var loader = PreflightLoader()
    @State private var pick = PreflightPick.certificate
    @State private var importing = false
    @State private var work: Task<Void, Never>?
    @State private var cert: SignerPublicCertificate?
    @State private var profiles: [ProfileRead] = []
    @State private var draft = ""
    @State private var target: String?
    @State private var problem: String?
    @State private var targetProblem: String?
    @State private var asOf = Date()
    @State private var sample = false
    @FocusState private var typing: Bool

    private var second: String {
        if work != nil { return "Reading locally." }
        if cert == nil, profiles.isEmpty { return "Does a certificate match a profile?" }
        return [cert == nil ? nil : "1 certificate", profiles.isEmpty ? nil : profiles.count.of("profile")].compactMap { $0 }.joined(separator: ", ") + "."
    }

    var body: some View {
        Page("Signer preflight", second: second) {
            files
            Slab(note: target.map { "Checked: \($0)" }) {
                FieldRow("Target bundle ID") {
                    TextField("Target bundle ID", text: $draft, prompt: Text("com.example.app").foregroundStyle(t.ink2))
                        .textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.asciiCapable)
                        .submitLabel(.done).focused($typing)
                }
                if let targetProblem { Notice(.problem, "That isn’t a bundle ID", detail: targetProblem) }
            }
            ForEach(profiles.indices, id: \.self) { i in ProfileAnswers(number: i + 1, read: profiles[i], cert: cert, target: target, asOf: asOf, sample: sample) }
            if let cert { certificate(cert) }
            limits
        }
        .pinned {
            if profiles.isEmpty { Text("Choose at least one profile to check a target.").typeStyle(.note).foregroundStyle(t.ink2) }
            Button("Check target") { check() }.buttonStyle(PrimaryButtonStyle()).disabled(profiles.isEmpty || work != nil)
        }
        .onChange(of: draft) { _, _ in target = nil; targetProblem = nil }
        .fileImporter(isPresented: $importing, allowedContentTypes: allowedTypes, allowsMultipleSelection: pick == .profiles) { result in
            if case .success(let urls) = result { load(urls) }
            else if case .failure(let error) = result, (error as NSError).code != NSUserCancelledError {
                problem = "File selection could not be opened."
            }
        }
        .task { if AssayPreviewArguments.state("preflight-read") { await seed() } }
        .onDisappear { clear() }
    }

    private var files: some View {
        Slab(note: "No private key is needed. No .p12, keys, or passwords. Files are read here and not kept.") {
            RowAction("Public certificate", detail: cert == nil ? "A .cer or a certificate-only PEM, up to 64 KB" : "Read. Its details are below.",
                      glyph: .symbol("checkmark.seal"), verb: cert == nil ? "Choose" : "Replace") { choose(.certificate) }.disabled(work != nil)
            RowAction("Provisioning profiles", detail: profiles.isEmpty ? "Up to six .mobileprovision files, 2 MB each" : "\(profiles.count.of("profile")) chosen.",
                      glyph: .symbol("doc.text"), verb: profiles.isEmpty ? "Choose" : "Replace") { choose(.profiles) }.disabled(work != nil)
            if work != nil { WorkingRow("Reading locally…") }
            if let problem { Notice(.problem, "Not read", detail: problem).outcome() }
        }
    }

    private func certificate(_ cert: SignerPublicCertificate) -> some View {
        Slab("Public certificate", demo: sample) {
            ValueRow("Valid from", cert.starts.map { $0.formatted(date: .abbreviated, time: .shortened) } ?? "Unknown")
            if let starts = cert.starts, asOf < starts { Notice(.caution, "Not valid yet", detail: "Its validity period has not started.") }
            ValueRow(SignerPreflightRules.expiry(cert.expires, asOf: asOf) == .no ? "Expired" : "Expires", cert.expires.map { $0.formatted(date: .abbreviated, time: .shortened) } ?? "Unknown")
            VStack(alignment: .leading, spacing: 3) {
                Text("SHA-256 of the full DER").typeStyle(.note).foregroundStyle(t.ink2)
                Text(cert.digest.map { String(format: "%02x", $0) }.joined()).typeStyle(.monoSmall).foregroundStyle(t.ink)
                    .textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var limits: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                NoteText("CMS signature and issuer trust: Unknown (not verified). Device eligibility, entitlements and signing identity are not checked.")
                if cert != nil || !profiles.isEmpty { NoteText("Dates compared at \(asOf.formatted(date: .abbreviated, time: .standard)).") }
            }
            if cert != nil || !profiles.isEmpty || !draft.isEmpty { Button("Clear selected data") { clear() }.buttonStyle(SmallButtonStyle()) }
        }
    }

    // MARK: Work

    private func check() {
        typing = false
        asOf = Date()
        if SignerPreflightRules.bundleID(draft) { target = draft; targetProblem = nil; Haptics.selection() }
        else { target = nil; targetProblem = "Use letters, numbers and hyphens, in parts separated by dots, such as com.example.app."; Haptics.warning() }
    }
    private var allowedTypes: [UTType] {
        (pick == .certificate ? ["cer", "pem"] : ["mobileprovision"]).compactMap { UTType(filenameExtension: $0) }
    }
    private func choose(_ kind: PreflightPick) {
        guard work == nil else { return }
        pick = kind; importing = true
    }
    private func load(_ urls: [URL]) {
        work?.cancel(); work = nil; problem = nil; target = nil
        let kind = pick
        if kind == .certificate { cert = nil } else { profiles = [] }
        guard !urls.isEmpty, urls.count <= (kind == .profiles ? SignerPreflightReader.maxProfiles : 1) else {
            problem = kind == .profiles ? "Choose between one and six profiles." : "Choose one certificate."; return
        }
        work = Task { @MainActor in
            defer { if !Task.isCancelled { work = nil } }
            do {
                if kind == .certificate {
                    let value = try await loader.certificate(urls[0]); try Task.checkCancellation(); cert = value
                } else {
                    let values = try await loader.profiles(urls); try Task.checkCancellation(); profiles = values
                }
                asOf = Date()
            } catch {
                if !Task.isCancelled { problem = (error as? SignerPreflightError ?? .file).rawValue }
            }
        }
    }
    private func clear() {
        work?.cancel(); work = nil; cert = nil; profiles = []; draft = ""; target = nil; problem = nil; targetProblem = nil; sample = false
    }

    /// CI only: made-up claims, one matching, one not, one unreadable.
    private func seed() async {
        let day: TimeInterval = 86_400, digest = Data((0..<32).map { UInt8(($0 * 37 + 11) % 256) })
        cert = SignerPublicCertificate(digest: digest, starts: Date(timeIntervalSinceNow: -200 * day), expires: Date(timeIntervalSinceNow: 165 * day))
        profiles = [
            .success(SignerProfileClaims(certificates: [digest], expires: Date(timeIntervalSinceNow: 40 * day), pattern: "com.example.fieldnotes")),
            .success(SignerProfileClaims(certificates: [Data([1])], expires: Date(timeIntervalSinceNow: -3 * day), pattern: "com.example.widgets.*")),
            .failure(.profile)
        ]
        sample = true; draft = "com.example.fieldnotes"
        try? await Task.sleep(for: .milliseconds(400))
        target = draft
    }
}

/// What one profile declares about the chosen certificate, today's date and the target. Three separate answers, never one verdict.
private struct ProfileAnswers: View {
    @Environment(\.theme) private var t
    let number: Int, read: ProfileRead, cert: SignerPublicCertificate?, target: String?, asOf: Date, sample: Bool

    var body: some View {
        Slab("Profile \(number)", demo: sample) {
            switch read {
            case .failure(let error):
                Notice(.problem, "This file couldn’t be read", detail: "\(error.rawValue) Profile checks: Unknown.").outcome()
            case .success(let claims):
                HStack(alignment: .top, spacing: 6) {
                    mark(SignerPreflightRules.membership(cert?.digest, in: claims.certificates), "Includes the certificate", "Certificate not in it", cert == nil ? "No certificate chosen" : "Certificate unknown")
                    mark(SignerPreflightRules.expiry(claims.expires, asOf: asOf), "Not expired", "Expired", "Expiry unknown")
                    mark(SignerPreflightRules.target(target, allowedBy: claims.pattern), "Allows the target", "Not for this target", target == nil ? "Target not checked" : "Target unknown")
                }
                .padding(.vertical, 6)
                ValueRow("Expires", claims.expires.map { $0.formatted(date: .abbreviated, time: .shortened) } ?? "Unknown")
                ValueRow("Allowed bundle IDs", claims.pattern ?? "Unknown", mono: claims.pattern != nil)
            }
        }
    }

    private func mark(_ answer: SignerObservation, _ yes: String, _ no: String, _ unknown: String) -> Hallmark {
        switch answer {
        case .yes: Hallmark(shape: .cut, sign: .symbol("checkmark"), caption: yes, finish: .verified)
        case .no: Hallmark(shape: .lozenge, sign: .symbol("xmark"), caption: no, finish: .warning)
        case .unknown: Hallmark(shape: .oval, sign: .symbol("questionmark"), caption: unknown, finish: .open)
        }
    }
}
