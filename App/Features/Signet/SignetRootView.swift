import SwiftUI
import UniformTypeIdentifiers

// MARK: - Store

@MainActor @Observable
final class SignetStore {
    var demoOn = false
    var real: SignetInspection?
    var loading = false
    var progress = ""
    var errorText: String?
    private(set) var icsURL: URL?
    private let demo = SignetDemo.make()

    static let importTypes: [UTType] = [UTType.zip] + [UTType(filenameExtension: "ipa")].compactMap { $0 }

    var current: SignetInspection? { demoOn ? demo : real }

    func setDemo(_ on: Bool) {
        demoOn = on
        rebuildExports()
    }

    func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let e):
            guard (e as NSError).code != NSUserCancelledError else { return }
            errorText = "The file could not be opened: \(e.localizedDescription)"
        case .success(let urls):
            guard let url = urls.first else { return }
            run(url)
        }
    }

    private func run(_ url: URL) {
        loading = true
        errorText = nil
        progress = "Starting"
        let scoped = url.startAccessingSecurityScopedResource()
        SignetProgressBridge.shared.handler = { [weak self] text in self?.progress = text }
        Task {
            let outcome: Result<SignetInspection, Error> = await Task.detached(priority: .userInitiated) { () -> Result<SignetInspection, Error> in
                do { return .success(try SignetInspector.inspect(url: url, progress: { text in
                    Task { @MainActor in SignetProgressBridge.shared.post(text) }
                })) }
                catch { return .failure(error) }
            }.value
            if scoped { url.stopAccessingSecurityScopedResource() }
            loading = false
            switch outcome {
            case .success(let r):
                real = r
                demoOn = false
                Haptics.success()
            case .failure(let e):
                errorText = e.localizedDescription
                Haptics.error()
            }
            rebuildExports()
        }
    }

    func rebuildExports() {
        guard let i = current else { icsURL = nil; return }
        let name = i.isDemo ? "Signet-Demo-profile-expiry.ics" : "Signet-profile-expiry.ics"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        do {
            try SignetCalendar.ics(for: i).write(to: url, atomically: true, encoding: .utf8)
            icsURL = url
        } catch {
            icsURL = nil
        }
    }
}

/// Lets the background inspector report progress to the main-actor store without capturing it across threads.
@MainActor final class SignetProgressBridge {
    static let shared = SignetProgressBridge()
    var handler: ((String) -> Void)?
    func post(_ text: String) { handler?(text) }
}

// MARK: - Root

struct SignetRootView: View {
    @State private var store = SignetStore()
    @State private var showImporter = false
    @State private var preview: SignetPreview?

    private var second: String {
        guard let i = store.current else { return "What a signed app file says about itself." }
        return i.isDemo ? "A sample, not read from a file." : "\(i.fileName), \(Int(i.fileSize).fileSize)"
    }

    var body: some View {
        Page("Signet", second: second, hue: .butter, art: .signet) {
            VStack(alignment: .leading, spacing: 14) {
                outcome
                if let i = store.current { SignetReportCard(inspection: i); source(i) }
                else if !store.loading { opening }
            }
            if let i = store.current { SignetReport(inspection: i, icsURL: store.icsURL) }
            else { sample }
            related
        }
        .animation(Motion.settle, value: store.loading)
        .onAppear {
            if AssayPreviewArguments.values.contains("-uiDemo") { store.setDemo(true) }
            if AssayPreviewArguments.state("signet-error") { store.handleImport(.failure(SignetInspectError.noApp)) }
        }
        .task {
            guard let i = store.current else { return }
            preview = SignetPreview.allCases.first { AssayPreviewArguments.state($0.rawValue) }.flatMap { $0.applies(to: i) ? $0 : nil }
        }
        .navigationDestination(item: $preview) { place in
            if let i = store.current { place.screen(i, icsURL: store.icsURL) }
        }
        .fileImporter(isPresented: $showImporter, allowedContentTypes: SignetStore.importTypes, allowsMultipleSelection: false) { result in
            store.handleImport(result)
        }
    }

    /// Progress and failures, right above the button that caused them.
    @ViewBuilder private var outcome: some View {
        if store.loading {
            Slab { WorkingRow(store.progress) }
        } else if let err = store.errorText {
            Slab(note: store.current.map { "Below is still \($0.app.name)." }) {
                Notice(.problem, "File not inspected", detail: err).outcome()
            }
        }
    }

    private var opening: some View {
        VStack(alignment: .leading, spacing: 9) {
            EmptyPlate("Choose a build to inspect", detail: "Signet checks the app and each extension against its provisioning profile: what is wrong, what is allowed and when it expires.") {
                Button("Choose .ipa file") { showImporter = true }.buttonStyle(PrimaryButtonStyle()).padding(.top, 6)
            }
            NoteText("A zipped .app works too. No Apple account is needed. The file is read in place and never copied or uploaded.")
        }
    }

    private var sample: some View {
        Slab {
            RowAction("Sample build", detail: "Shows a made-up app with three extensions. It is not read from a file.", verb: "Show") {
                withAnimation(Motion.settle) { store.setDemo(true) }
            }
        }
        .disabled(store.loading)
    }

    private func source(_ i: SignetInspection) -> some View {
        let choose = Button(store.real == nil ? "Choose .ipa file" : "Choose another file") { showImporter = true }
        let sample = Button(i.isDemo ? "Close sample" : "Show sample") { withAnimation(Motion.settle) { store.setDemo(!i.isDemo) } }
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) { choose; sample }
            VStack(alignment: .leading, spacing: 10) { choose; sample }
        }
        .buttonStyle(SmallButtonStyle()).disabled(store.loading)
    }

    private var related: some View {
        Slab("Related tools", note: "Signet reads apps. It does not sign them.") {
            RowLink("Assay builds", detail: "Get a compiled, unsigned IPA and verify its digest", to: StudioRoute.buildLibrary)
            RowLink("Developer team", detail: "Read your targets and request a development profile", to: StudioRoute.appleTeam)
            RowLink("Signer preflight", detail: "Check your own certificate against its profiles", to: StudioRoute.signerPreflight)
        }
    }
}

/// CI only: the screens behind the report, opened with `-state`.
private enum SignetPreview: String, CaseIterable, Hashable {
    case target = "signet-target", matrix = "signet-matrix", diff = "signet-diff", expiry = "signet-expiry", receipt = "signet-receipt"

    func applies(to i: SignetInspection) -> Bool { self != .target || !i.findings.isEmpty }
    @ViewBuilder func screen(_ i: SignetInspection, icsURL: URL?) -> some View {
        switch self {
        case .target: SignetTargetDetailView(inspection: i, targetID: i.findings.first?.target.id ?? "")
        case .matrix: SignetMatrixView(inspection: i)
        case .diff: SignetDiffView(inspection: i)
        case .expiry: SignetExpiryView(inspection: i, icsURL: icsURL)
        case .receipt: SignetReceiptView(inspection: i)
        }
    }
}

// MARK: - The answer

/// The report on one build: what is wrong, and when it stops working.
private struct SignetReportCard: View {
    @Environment(\.theme) private var t
    let inspection: SignetInspection

    var body: some View {
        let i = inspection, findings = i.findings
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Text(i.app.name).typeStyle(.headline).foregroundStyle(t.heroInk)
                    if i.isDemo { DemoStamp(onDark: true) }
                }
                Text(version).typeStyle(.sub).foregroundStyle(t.heroInk2).monospacedDigit()
            }
            .accessibilityElement(children: .combine)
            VStack(alignment: .leading, spacing: 5) {
                let problems = i.problemCount
                Text(problems == 0 ? "No problems found" : problems.of("problem")).figureStyle(problems == 0 ? 32 : 44).foregroundStyle(t.heroInk)
                if problems > 0, let first = findings.first {
                    Text(first.check.title).typeStyle(.headline).foregroundStyle(t.heroInk)
                    Text(problems > 1 ? "First of \(problems), in \(i.label(for: first.target))" : "In \(i.label(for: first.target))").typeStyle(.sub).foregroundStyle(t.heroInk2)
                } else {
                    Text(checked(findings)).typeStyle(.sub).foregroundStyle(t.heroInk)
                }
            }
            .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
            Rectangle().fill(t.heroInk2.opacity(0.35)).frame(height: 1).accessibilityHidden(true)
            expiry
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(18).frame(maxWidth: .infinity, alignment: .leading)
        .featureSurface()
    }

    private var version: String {
        let v = inspection.app.version.map { "Version \($0)" } ?? "Version not available"
        return inspection.app.build.map { "\(v), build \($0)" } ?? v
    }

    /// What "no problems" rests on, so it is never read as a verdict on the signature.
    private func checked(_ findings: [SignetFinding]) -> String {
        if inspection.profileUsage.isEmpty { return "There is no readable profile in this build, so bundle IDs, dates and entitlements had nothing to be checked against." }
        let base = "Bundle IDs, dates, expected entitlements and App Groups were checked. The signature was not."
        let more = findings.isEmpty ? "" : " \(findings.count.of("thing")) to look at below."
        // Every real file has one standing note. Any other says something was skipped.
        return base + more + (!inspection.isDemo && inspection.notes.count > 1 ? " Read the notes too: part of the file was handled differently." : "")
    }

    @ViewBuilder private var expiry: some View {
        let usage = inspection.usageByExpiry
        if let next = usage.first, let date = next.profile.expirationDate {
            VStack(alignment: .leading, spacing: 12) {
                SignetAxisView(usage: usage, numbered: false)
                VStack(alignment: .leading, spacing: 2) {
                    Text(expiryLine(next.profile)).typeStyle(.headline).foregroundStyle(t.heroInk)
                    Text("\(next.profile.name), \(date.formatted(date: .abbreviated, time: .omitted))").typeStyle(.sub).foregroundStyle(t.heroInk2)
                }
                .accessibilityElement(children: .combine)
            }
        } else {
            Text(usage.isEmpty ? "No provisioning profile, so nothing here expires." : "No profile here gives an expiry date.").typeStyle(.sub).foregroundStyle(t.heroInk2)
        }
    }

    private func expiryLine(_ profile: SignetProfile) -> String {
        let days = profile.daysLeft() ?? 0
        if days < 0 { return "A profile expired \((-days).of("day")) ago" }
        return days == 0 ? "First profile expires within a day" : "First profile expires in \(days.of("day"))"
    }
}

// MARK: - The report

private struct SignetReport: View {
    @Environment(\.theme) private var t
    let inspection: SignetInspection
    let icsURL: URL?

    var body: some View {
        let findings = inspection.findings
        if !findings.isEmpty {
            Slab(inspection.problemCount > 0 ? "What needs attention" : "To look at", demo: inspection.isDemo) {
                ForEach(findings) { f in
                    NavigationLink { SignetTargetDetailView(inspection: inspection, targetID: f.target.id) } label: {
                        HStack(spacing: Metrics.gap) {
                            SignetCheckRow(check: f.check, place: inspection.label(for: f.target), demo: inspection.isDemo)
                            Chevron()
                        }
                    }
                    .hairline(from: Metrics.glyphInset)
                }
            }
        }
        targets
        compare
        if !inspection.notes.isEmpty {
            Slab("Notes") { ForEach(inspection.notes, id: \.self) { SignetCodeText($0, role: .sub).foregroundStyle(t.ink) } }
        }
        facts
    }

    private var targets: some View {
        let extensions = inspection.targets.count - 1
        return Slab(extensions > 0 ? "App and \(extensions.of("extension"))" : "App", demo: inspection.isDemo) {
            ForEach(inspection.targets) { target in
                NavigationLink { SignetTargetDetailView(inspection: inspection, targetID: target.id) } label: {
                    SignetTargetRow(inspection: inspection, target: target)
                }
                .hairline(from: Metrics.glyphInset)
            }
        }
    }

    private var compare: some View {
        let keys = inspection.matrixKeys.count, missing = inspection.missingCount
        return Slab("Compare and export") {
            RowPush("Entitlement matrix", detail: keys == 0 ? "No keys to compare" : "\(keys.of("key")) across \(inspection.targets.count.of("target"))") { SignetMatrixView(inspection: inspection) }
            RowPush("Requested vs allowed", detail: missing == 0 ? "No missing keys" : "\(missing.of("key")) missing from a profile") { SignetDiffView(inspection: inspection) }
            RowPush("Profile expiry", detail: "Dates, and reminders for your calendar") { SignetExpiryView(inspection: inspection, icsURL: icsURL) }
            RowPush("Build receipt", detail: "Versions, profiles and dates as plain text") { SignetReceiptView(inspection: inspection) }
        }
    }

    private var facts: some View {
        let a = inspection.app, demo = inspection.isDemo, binary = inspection.appTarget?.binary
        return VStack(alignment: .leading, spacing: 9) {
            Slab("About the file", demo: demo) {
                Group {
                    SignetFactRow("Bundle ID", a.bundleID, demo: demo, code: true)
                    SignetFactRow("Minimum iOS", a.minimumOS, demo: demo)
                    SignetFactRow("Devices", a.deviceFamilies.isEmpty ? nil : a.deviceFamilies.joined(separator: ", "), demo: demo)
                    SignetFactRow("URL schemes", list(a.urlSchemes), demo: demo, code: !a.urlSchemes.isEmpty)
                    SignetFactRow("Background modes", list(a.backgroundModes), demo: demo, code: !a.backgroundModes.isEmpty)
                    SignetFactRow("Usage descriptions", list(a.usageDescriptionKeys), demo: demo, code: !a.usageDescriptionKeys.isEmpty)
                }
                SignetFactRow("Frameworks", inspection.frameworks.isEmpty ? "None listed" : inspection.frameworks.joined(separator: "\n"), demo: demo)
                SignetFactRow("File", "\(inspection.fileName), \(Int(inspection.fileSize).fileSize)", demo: demo)
                SignetFactRow("Binary entitlements", binary?.summary ?? "Unknown", source: binary?.observed != true ? .missing : demo ? .sample : .file)
            }
            SignetSourceKey(demo: demo)
        }
    }

    private func list(_ values: [String]) -> String { values.isEmpty ? "None" : values.joined(separator: "\n") }
}

private struct SignetTargetRow: View {
    @Environment(\.theme) private var t
    let inspection: SignetInspection
    let target: SignetTarget

    var body: some View {
        let checks = inspection.checks(for: target)
        let problems = checks.filter { $0.status == .fail }.count, warnings = checks.filter { $0.status == .warn }.count
        HStack(spacing: Metrics.gap) {
            NoticeMark(kind: problems > 0 ? .problem : warnings > 0 ? .caution : target.profile == nil ? .info : .success)
            VStack(alignment: .leading, spacing: 2) {
                Text(target.displayName).typeStyle(.body).foregroundStyle(t.ink)
                SignetCodeText(target.bundleID).foregroundStyle(t.ink2)
                Text(state(problems, warnings)).typeStyle(.sub).foregroundStyle(t.ink2).monospacedDigit()
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            Chevron()
        }
        .accessibilityElement(children: .combine)
    }

    private func state(_ problems: Int, _ warnings: Int) -> String {
        let found = problems > 0 ? problems.of("problem") : warnings > 0 ? "\(warnings) to look at" : "No problems"
        guard let profile = target.profile else { return problems > 0 ? "\(found), no profile" : "No profile" }
        return "\(found). \(profile.expiryWords())"
    }
}

// MARK: - One target

struct SignetTargetDetailView: View {
    @Environment(\.theme) private var t
    let inspection: SignetInspection
    let targetID: String

    var body: some View {
        if let target = inspection.targets.first(where: { $0.id == targetID }) {
            Page(target.displayName, second: target.kind == .app ? "The app itself." : "An extension of \(inspection.app.name).") {
                checks(target)
                if let profile = target.profile { self.profile(profile, demo: target.isDemo) }
                else { Slab("Profile") { Text("No embedded.mobileprovision in this bundle.").typeStyle(.body).foregroundStyle(t.ink) } }
                bundle(target)
                executable(target)
            }
        } else {
            Page("Target") { EmptyPlate("This target is no longer available.", detail: "Go back to Signet and open it from the current build.") }
        }
    }

    // MARK: Checks, worst first

    @ViewBuilder private func checks(_ target: SignetTarget) -> some View {
        let all = inspection.checks(for: target)
        let open = all.worst, passed = all.filter { $0.status == .pass }, notes = all.filter { $0.status == .note }
        Slab(open.isEmpty ? "Checks" : "What needs attention", demo: target.isDemo) {
            if open.isEmpty {
                Notice(target.profile == nil ? .info : .success, "No problems found",
                       detail: target.profile == nil ? "There is no profile to check this target against." : "\(passed.count.of("check")) passed. The signature was not verified.")
            }
            ForEach(open) { SignetCheckRow(check: $0, demo: target.isDemo) }
        }
        if !passed.isEmpty { Slab("Passed", demo: target.isDemo) { ForEach(passed) { SignetCheckRow(check: $0, demo: target.isDemo) } } }
        if !notes.isEmpty { Slab("Also noted", demo: target.isDemo) { ForEach(notes) { SignetCheckRow(check: $0, demo: target.isDemo) } } }
    }

    // MARK: Facts

    @ViewBuilder private func profile(_ p: SignetProfile, demo: Bool) -> some View {
        let day = { (date: Date?) -> String? in date?.formatted(date: .abbreviated, time: .omitted) }
        VStack(alignment: .leading, spacing: 9) {
            Slab("Profile", demo: demo) {
                Group {
                    SignetFactRow("Name", p.name, demo: demo)
                    SignetFactRow("Expires", day(p.expirationDate).map { "\($0), \(p.expiryWords().loweredFirst)" }, demo: demo)
                    SignetFactRow("Created", day(p.creationDate), demo: demo)
                    SignetFactRow("Type", p.kind.rawValue, source: .inferred)
                    SignetFactRow("Team", p.teamName, demo: demo)
                    SignetFactRow("Team ID", p.teamIdentifier, demo: demo, code: true)
                }
                Group {
                    SignetFactRow("App ID name", p.appIDName, demo: demo)
                    SignetFactRow("App ID pattern", p.appIDPattern, demo: demo, code: true)
                    SignetFactRow("Devices", p.provisionsAllDevices ? "All devices" : p.deviceCount.map { $0.of("device") } ?? "No device list", demo: demo)
                    SignetFactRow("Certificates", "\(p.certificateCount)", demo: demo)
                    SignetFactRow("get-task-allow", p.getTaskAllow.map { $0 ? "true" : "false" } ?? "Not set", demo: demo)
                    SignetFactRow("aps-environment", p.apsEnvironment ?? "Not set", demo: demo)
                }
            }
            SignetSourceKey(demo: demo, inferred: true)
        }
        Slab("Entitlements allowed", note: "These are declarations in the profile, not proof of what the executable requests or can use.", demo: demo) {
            if p.entitlements.isEmpty { Text("The profile lists no entitlements.").typeStyle(.body).foregroundStyle(t.ink) }
            ForEach(p.entitlements.keys.sorted(), id: \.self) { SignetEntitlement(key: $0, value: p.entitlements[$0] ?? "") }
        }
    }

    private func bundle(_ target: SignetTarget) -> some View {
        Slab("Bundle", demo: target.isDemo) {
            SignetFactRow("Bundle ID", target.bundleID, demo: target.isDemo, code: true)
            SignetFactRow("Path", target.path, demo: target.isDemo, code: true)
            if let point = target.extensionPoint { SignetFactRow("Extension point", point, demo: target.isDemo, code: true) }
            SignetFactRow("Code signature folder", target.hasCodeSignature ? "Present" : "Absent", demo: target.isDemo)
            SignetFactRow("Privacy manifest", target.hasPrivacyManifest ? "Present" : "Absent", demo: target.isDemo)
        }
    }

    private func executable(_ target: SignetTarget) -> some View {
        Slab("Executable", note: "Read-only inspection. The embedded signature is not authenticated.", demo: target.isDemo) {
            SignetFactRow("Entitlements", target.binary.summary, source: !target.binary.observed ? .missing : target.isDemo ? .sample : .file)
            ForEach(target.binary.values.keys.sorted(), id: \.self) { SignetEntitlement(key: $0, value: target.binary.values[$0] ?? "") }
        }
    }
}

// MARK: - Shared pieces

/// One check: its outcome as a headline, what was seen, the status in a word and how it is known.
struct SignetCheckRow: View {
    @Environment(\.theme) private var t
    let check: SignetCheck
    var place: String? = nil
    let demo: Bool

    var body: some View {
        HStack(alignment: .top, spacing: Metrics.gap) {
            NoticeMark(kind: check.status.kind)
            VStack(alignment: .leading, spacing: 3) {
                Text(check.title).typeStyle(.headline).foregroundStyle(t.ink)
                if let place { Text(place).typeStyle(.sub).foregroundStyle(t.ink) }
                SignetCodeText(check.detail, role: .sub).foregroundStyle(t.ink2)
                HStack(spacing: 12) {
                    Text(check.status.word).typeStyle(.note).fontWeight(.semibold).foregroundStyle(t.ink)
                    evidence
                }
                .padding(.top, 2)
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .hairline(from: Metrics.glyphInset)
        .accessibilityElement(children: .combine)
    }

    /// Nothing in the sample was observed, so it never carries that mark.
    @ViewBuilder private var evidence: some View {
        switch check.evidence {
        case .observed: if !demo { Tag(style: .observed, colour: t.ink2) }
        case .inferred(let sure): Tag(style: .inferred(sure), colour: t.ink2)
        case .unknown: Tag(style: .unknown, colour: t.ink2)
        }
    }
}

/// A fact and where it came from. The solid mark is only for something read from the chosen file.
struct SignetFactRow: View {
    enum Source { case file, sample, inferred, missing }
    @Environment(\.theme) private var t
    let label: String, value: String, source: Source
    var code = false

    init(_ label: String, _ value: String, source: Source, code: Bool = false) {
        self.label = label; self.value = value; self.source = source; self.code = code
    }
    init(_ label: String, _ value: String?, demo: Bool, code: Bool = false) {
        let known = value != nil && value != "Not available"
        self.init(label, value ?? "Not available", source: !known ? .missing : demo ? .sample : .file, code: code && known)
    }

    var body: some View {
        Group {
            if code || value.contains("\n") { stacked }
            else {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: 12) { name.lineLimit(1); Spacer(minLength: 8); amount.lineLimit(1) }
                    stacked
                }
            }
        }
        .accessibilityElement(children: .combine).accessibilityValue(word)
    }

    private var stacked: some View { VStack(alignment: .leading, spacing: 3) { name; amount }.frame(maxWidth: .infinity, alignment: .leading) }
    private var name: some View {
        HStack(spacing: 7) {
            switch source {
            case .file: EvidenceMark(kind: .observed)
            case .inferred: EvidenceMark(kind: .inferred)
            case .missing: EvidenceMark(kind: .unknown)
            case .sample: EmptyView()
            }
            Text(label).typeStyle(.body).foregroundStyle(t.ink2)
        }
        .foregroundStyle(t.ink)
    }
    private var amount: some View { SignetCodeText(value, role: code ? .monoSmall : .body).foregroundStyle(t.ink) }
    private var word: String {
        switch source { case .file: "Observed"; case .sample: "Demo"; case .inferred: "Inferred"; case .missing: "Unknown" }
    }
}

/// Names the marks used in the facts above it.
struct SignetSourceKey: View {
    @Environment(\.theme) private var t
    let demo: Bool
    var inferred = false
    var body: some View {
        if demo {
            NoteText("Made-up values. Nothing here was read from a file.")
        } else {
            HStack(spacing: 16) {
                Tag(style: .observed, text: "Read from the file", colour: t.ink2)
                if inferred { Tag(style: .inferred(nil), text: "Inferred", colour: t.ink2) }
                Tag(style: .unknown, text: "Unknown", colour: t.ink2)
            }
            .accessibilityHidden(true)
        }
    }
}

struct SignetEntitlement: View {
    @Environment(\.theme) private var t
    let key: String, value: String
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            SignetCodeText(key).foregroundStyle(t.ink)
            SignetCodeText(value).foregroundStyle(t.ink2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// Bundle IDs, paths and entitlement keys, in full. They wrap after a dot, slash or hyphen instead of inside a word.
struct SignetCodeText: View {
    let text: String
    var role = TypeRole.monoSmall
    init(_ text: String, role: TypeRole = .monoSmall) { self.text = text; self.role = role }

    var body: some View {
        Text(Self.wrapping(text)).typeStyle(role).multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true).accessibilityLabel(text)
    }

    static func wrapping(_ text: String) -> String {
        var out = ""
        for c in text {
            out.append(c)
            if c == "." || c == "/" || c == "-" || c == "_" { out.append("\u{200B}") }
        }
        return out
    }
}

/// A long hexadecimal digest in groups of eight, so two of them can be compared by eye and no line ends in a made-up hyphen.
struct Fingerprint: View {
    @Environment(\.theme) private var t
    let hex: String
    init(_ hex: String) { self.hex = hex }

    var body: some View {
        Text(stride(from: 0, to: hex.count, by: 8).map { hex.dropFirst($0).prefix(8) }.joined(separator: " "))
            .typeStyle(.monoSmall).foregroundStyle(t.ink).lineSpacing(2).fixedSize(horizontal: false, vertical: true)
            .accessibilityLabel(hex).contentShape(Rectangle())
            // Selecting the text would copy the spaces too.
            .contextMenu { Button("Copy", systemImage: "doc.on.doc") { UIPasteboard.general.string = hex } }
    }
}

// MARK: - Reading the inspection

struct SignetFinding: Identifiable {
    var id: String { target.id + "|" + check.id }
    let target: SignetTarget, check: SignetCheck
}

extension SignetInspection {
    /// Failed checks first, then the ones worth a look, in target order.
    var findings: [SignetFinding] {
        let all = targets.flatMap { target in checks(for: target).worst.map { SignetFinding(target: target, check: $0) } }
        return all.filter { $0.check.status == .fail } + all.filter { $0.check.status == .warn }
    }
    var problemCount: Int { findings.filter { $0.check.status == .fail }.count }

    /// Expected keys that a target's own profile leaves out. A target without a profile has nothing to be missing from.
    var missingCount: Int { targets.map(missingCount).reduce(0, +) }
    func missingCount(in target: SignetTarget) -> Int { target.profile == nil ? 0 : diff(for: target).filter { $0.kind == .missing }.count }

    /// Targets with a missing key first, otherwise in the file's own order.
    var targetsByNeed: [SignetTarget] { targets.filter { missingCount(in: $0) > 0 } + targets.filter { missingCount(in: $0) == 0 } }

    /// Soonest first. Profiles without a date come last.
    var usageByExpiry: [(profile: SignetProfile, targets: [SignetTarget])] {
        profileUsage.sorted { ($0.profile.expirationDate ?? .distantFuture) < ($1.profile.expirationDate ?? .distantFuture) }
    }

    /// An extension often carries its app's name, so the last part of its bundle ID is added when names repeat.
    func label(for target: SignetTarget) -> String {
        targets.filter { $0.displayName == target.displayName }.count > 1 ? "\(target.displayName) (\(target.shortName))" : target.displayName
    }
}

extension [SignetCheck] {
    var worst: [SignetCheck] { filter { $0.status == .fail } + filter { $0.status == .warn } }
}

extension SignetCheckStatus {
    var kind: Notice.Kind {
        switch self { case .pass: .success; case .warn: .caution; case .fail: .problem; case .note: .info }
    }
}

extension String {
    /// For words that follow a comma.
    fileprivate var loweredFirst: String { prefix(1).lowercased() + dropFirst() }
}
