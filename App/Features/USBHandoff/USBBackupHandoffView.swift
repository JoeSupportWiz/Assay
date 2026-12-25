import SwiftUI
import UniformTypeIdentifiers

@MainActor public struct USBBackupHandoffView: View {
    @Environment(\.theme) private var t
    @State private var job: USBJob?
    /// Why there is no job: the file makes no sense, rather than being out of reach.
    @State private var damaged = false
    @State private var document: USBRequestDocument?
    @State private var exporting = false
    @State private var importing = false
    @State private var selectedJob: USBPending?
    @State private var reading = false
    @State private var launcherHelp = false
    /// Whether the request was saved during this visit. nil when it was found on disk: Assay doesn't record that.
    @State private var saved: Bool?
    @State private var message: Message?

    private enum Place { case request, result }
    private struct Message { let kind: Notice.Kind, title: String, detail: String?, place: Place }

    public init() {}

    private var second: String {
        switch job {
        case nil: "The last request couldn’t be read."
        case .idle?: "A standard backup, kept on your Mac."
        case .pending?: "Waiting for your Mac’s result."
        case .received?: "Your Mac reported back."
        }
    }

    public var body: some View {
        Page("USB backup", second: second, hue: .peach, art: .mac) {
            switch job {
            case nil:
                Slab {
                    if damaged {
                        Notice(.problem, "The saved request is damaged", detail: "Remove it to make a new one. A backup on your Mac isn’t affected.")
                        RowRemove("Remove the damaged request", asking: RowQuestion(title: "Remove the damaged request?", message: "A result from your Mac for that request can’t be imported any more.", verb: "Remove")) {
                            change(at: .request) { try $0.removeDamaged() }
                        }
                    } else {
                        Notice(.problem, "Local handoff unavailable", detail: "Unlock this iPhone and try again.")
                        Button("Reload local request") { reload() }
                    }
                }
            case .idle?:
                overview
                helper
            case .pending(let pending)?:
                steps(pending)
                helper
                Slab {
                    RowRemove("Abandon this request",
                              asking: RowQuestion(title: "Abandon this request?", message: "This iPhone will reject its receipt. This does not stop a backup already running on your Mac.", verb: "Abandon request")) {
                        change(at: .request) { try $0.abandon(pending) }
                    }
                }
            case .received(let receipt)?:
                result(receipt)
            }
            about
        }
        .disabled(reading)
        .pinned { action }
        .previewPage("mac-helper") { MacBackupToolsView() }
        .onAppear {
            reload()
            if AssayPreviewArguments.state("usb-pending") { seed(nil) }
            if AssayPreviewArguments.state("usb-completed") { seed(.completed) }
            if AssayPreviewArguments.state("usb-failed") { seed(.failed) }
        }
        .fileExporter(isPresented: $exporting, document: document, contentType: .json, defaultFilename: "Assay-USB-request.json") { result in
            document = nil
            switch result {
            case .success: withAnimation(Motion.settle) { saved = true; message = nil }
            case .failure(let error):
                if !cancelled(error) { message = Message(kind: .problem, title: "Request not saved", detail: "Choose another folder in Files.", place: .request) }
            }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
            switch result {
            case .success(let url): if let selectedJob { receive(url, for: selectedJob) }
            case .failure(let error): if !cancelled(error) { message = Message(kind: .problem, title: "Receipt not opened", detail: "Try choosing it again in Files.", place: .result) }
            }
        }
        .sheet(isPresented: $launcherHelp) { StartOnMacSheet().environment(\.theme, t) }
    }

    // MARK: The one thing to do next

    @ViewBuilder private var action: some View {
        switch job {
        case .idle?:
            Button("Create and save a request") { create(replacing: .idle) }.buttonStyle(PrimaryButtonStyle())
        case .pending(let pending)?:
            if reading { WorkingRow("Reading receipt…").frame(minHeight: 52) }
            else if saved == false { Button("Save request to Files") { export(pending) }.buttonStyle(PrimaryButtonStyle()) }
            else { Button("Import the result") { selectedJob = pending; importing = true }.buttonStyle(PrimaryButtonStyle()) }
        default: EmptyView()
        }
    }

    // MARK: States

    private var overview: some View {
        VStack(alignment: .leading, spacing: 9) {
            Slab {
                if let message { notice(message) }
                StepRow("Save a request", detail: "On this iPhone", .current)
                StepRow("Run the backup over USB", detail: "On your Mac", .waiting)
                StepRow("Bring the result back", detail: "On this iPhone", .waiting)
            }
            NoteText("A standard USB backup, not protective system rollback. The backup stays on your Mac; only a request and a receipt move through Files.")
        }
    }

    private var helper: some View {
        Slab { RowPush("Get the Mac helper", detail: "Your Mac needs it once", glyph: .symbol("laptopcomputer")) { MacBackupToolsView() } }
    }

    private func steps(_ pending: USBPending) -> some View {
        let id = pending.id.uuidString.lowercased()
        return Slab {
            HandoffStep("Save the request to Files", place: "On this iPhone", saved == true ? .passed : .current,
                        text: "Choose On My iPhone, then touch and hold the saved JSON in Files and choose Share, AirDrop. Or save it in a folder you share with your Mac.") {
                Text("Made \(pending.created.whenInline)").typeStyle(.note).foregroundStyle(t.ink2).monospacedDigit()
                if saved != false { Button(saved == true ? "Save it again" : "Save request to Files") { export(pending) }.buttonStyle(SmallButtonStyle()) }
                if let message, message.place == .request { notice(message) }
            }
            HandoffStep("Run the backup", place: "On your Mac", saved == false ? .waiting : .current,
                        text: "Connect this iPhone to your Mac by USB, unlock it, and approve Trust if asked. Open the launcher, select the request and confirm the backup.") {
                Button("How to start it") { launcherHelp = true }.buttonStyle(SmallButtonStyle())
            }
            HandoffStep("Import the result", place: "On this iPhone", saved == false ? .waiting : .current,
                        text: "After the helper stops, find this file beside the request on your Mac. AirDrop it back and save it to Files, or open the shared folder here. Do not send the backup folder.") {
                Text("assay-usb-result-\(id).json").typeStyle(.monoSmall).foregroundStyle(t.ink).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
                if let message, message.place == .result { notice(message) }
            }
        }
    }

    private func result(_ receipt: USBReceipt) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Slip(tail: .none) {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Mac-reported result").typeStyle(.sub).foregroundStyle(t.ink2)
                        Text(headline(receipt.outcome)).typeStyle(.title).foregroundStyle(t.ink)
                        Text(span(receipt)).typeStyle(.sub).foregroundStyle(t.ink2).monospacedDigit()
                    }
                    .fixedSize(horizontal: false, vertical: true).accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
                    HallmarkRow {
                        tool(receipt)
                        Hallmark(shape: .cut, sign: .symbol(receipt.manifestVerified ? "checkmark" : "questionmark"), caption: receipt.manifestVerified ? "Fresh manifest" : "Manifest not verified", finish: receipt.manifestVerified ? .ink : .open)
                        Hallmark(shape: .arch, sign: .symbol("arrow.uturn.backward"), caption: "Restore not tested", finish: .open)
                    }
                    Hairline()
                    Text(detail(receipt.outcome)).typeStyle(.body).foregroundStyle(t.ink).fixedSize(horizontal: false, vertical: true)
                }
            } stub: { EmptyView() }
            VStack(alignment: .leading, spacing: 9) {
                Button("Make a new request") { create(replacing: .received(receipt)) }.buttonStyle(SecondaryButtonStyle())
                NoteText("A new request replaces the result stored here.")
                if let message { Slab { notice(message) } }
            }
        }
    }

    /// What the Mac said its backup tool did. Ink, not green: Assay didn't see it happen.
    private func tool(_ receipt: USBReceipt) -> Hallmark {
        if receipt.toolSucceeded { return Hallmark(shape: .shield, sign: .symbol("externaldrive"), caption: "Tool finished") }
        if receipt.outcome == .failed { return Hallmark(shape: .lozenge, sign: .symbol("xmark"), caption: "Tool failed", finish: .warning) }
        return Hallmark(shape: .shield, sign: .symbol("stop"), caption: "Tool stopped", finish: .open)
    }

    private var about: some View {
        NoteText("The result is your Mac’s own report, not a paired or live connection. It is not cryptographically authenticated and cannot prove complete data recovery. Only import a receipt from your own Mac.\n\nAssay keeps only the pending request or latest result on this iPhone. Nothing is sent automatically.")
    }

    private func notice(_ m: Message) -> some View { Notice(m.kind, m.title, detail: m.detail).outcome() }

    // MARK: Words

    private func headline(_ outcome: USBReceipt.Outcome) -> String {
        switch outcome {
        case .completed: "Backup completed"
        case .unverified: "Finished, not verified"
        case .failed: "Backup failed"
        case .cancelled: "Backup cancelled"
        }
    }
    private func detail(_ outcome: USBReceipt.Outcome) -> String {
        switch outcome {
        case .completed: "The Mac reports that the backup tool succeeded and verified a fresh manifest. No restore was tested."
        case .unverified: "The Mac reports that the tool succeeded but a fresh manifest was not verified. Keep a known-good backup."
        case .failed: "The Mac reports a failed backup. Check the cable, trust and free disk space before making a new request."
        case .cancelled: "The Mac reports cancellation. A partial backup may remain; make a new request if you want to retry."
        }
    }
    private func span(_ receipt: USBReceipt) -> String {
        let took = Duration.seconds(receipt.finished.timeIntervalSince(receipt.started))
        return "\(receipt.started.when), took \(took.formatted(.units(allowed: [.hours, .minutes, .seconds], width: .abbreviated, maximumUnitCount: 2)))"
    }

    // MARK: Work

    private func create(replacing previous: USBJob) {
        change(at: .request) { try $0.create(replacing: previous) }
        if case .pending(let pending)? = job, message == nil { saved = false; export(pending) }
    }

    private func export(_ pending: USBPending) {
        document = USBRequestDocument(pending)
        message = nil
        exporting = true
    }

    private func receive(_ url: URL, for pending: USBPending) {
        reading = true
        Task {
            defer { reading = false }
            do {
                let data = try await Task.detached(priority: .userInitiated) { try USBRequestDocument.readReceipt(at: url) }.value
                change(at: .result) { try $0.accept(data, for: pending) }
            } catch { message = Message(kind: .problem, title: "Cannot read that receipt", detail: "Choose a small result JSON from Files.", place: .result) }
        }
    }

    private func reload() {
        do { job = try USBJobStore.local().load(); message = nil }
        catch { job = nil; damaged = error is DecodingError }
    }

    private func change(at place: Place, _ operation: (USBJobStore) throws -> USBJob) {
        do {
            let next = try operation(USBJobStore.local())
            withAnimation(Motion.settle) { message = nil; job = next }
        } catch {
            reload()
            let (title, detail): (String, String) = switch error {
            case USBFault.time: ("Receipt times don’t fit", "They are invalid for this request. Check both clocks and choose the current receipt.")
            case USBFault.wrongJob, USBFault.changed: ("Not this request", "This request is no longer current or the receipt belongs to another request.")
            case USBFault.format, USBFault.size, is DecodingError: ("Not a valid result", "Choose the result JSON from your Mac, not the request.")
            default: ("Could not update the local handoff", "Unlock this iPhone and retry.")
            }
            message = Message(kind: .problem, title: title, detail: detail, place: place)
        }
    }

    private func cancelled(_ error: Error) -> Bool {
        let e = error as NSError
        return e.domain == NSCocoaErrorDomain && e.code == NSUserCancelledError
    }

    /// CI only: makes a real request and, if asked, answers it as the Mac helper would.
    private func seed(_ outcome: USBReceipt.Outcome?) {
        if case .pending(let old)? = job { change(at: .request) { try $0.abandon(old) } }
        guard let previous = job else { return }
        change(at: .request) { try $0.create(replacing: previous, now: Date(timeIntervalSinceNow: -1800)) }
        guard let outcome, case .pending(let pending)? = job else { return }
        let iso = ISO8601DateFormatter(), id = pending.id.uuidString.lowercased(), fine = outcome == .completed
        let start = iso.string(from: Date(timeIntervalSinceNow: -1500)), end = iso.string(from: Date(timeIntervalSinceNow: -60))
        let receipt = #"{"schema":"assay.usb.result.v1","job_id":"\#(id)","state":"\#(outcome.rawValue)","started_at":"\#(start)","finished_at":"\#(end)","backup_tool_succeeded":\#(fine),"fresh_manifest_verified":\#(fine)}"#
        change(at: .result) { try $0.accept(Data(receipt.utf8), for: pending) }
    }
}

/// One of the three steps, with who does it, how, and what to press.
private struct HandoffStep<Actions: View>: View {
    @Environment(\.theme) private var t
    let title: String, place: String, stage: StepRow.Stage, text: String, actions: Actions
    init(_ title: String, place: String, _ stage: StepRow.Stage, text: String, @ViewBuilder actions: () -> Actions) {
        self.title = title; self.place = place; self.stage = stage; self.text = text; self.actions = actions()
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            StepRow(title, detail: place, stage)
            if stage != .waiting {
                VStack(alignment: .leading, spacing: 9) {
                    Text(text).typeStyle(.sub).foregroundStyle(t.ink2).fixedSize(horizontal: false, vertical: true)
                    actions
                }
                .padding(.leading, 38).padding(.bottom, 4)
            }
        }
        .hairline(from: Metrics.glyphInset)
    }
}

/// The part that happens at the Mac, small enough to read while you are there.
private struct StartOnMacSheet: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        SheetPage {
            Page("Start on your Mac", second: "Four things, in this order.") {
                VStack(alignment: .leading, spacing: 9) {
                    Slab {
                        MacStep(1, "Open the helper folder", "In Finder, unzip the Mac helper and open the extracted folder.")
                        MacStep(2, "Double-click Assay USB Backup.command", "Not the request JSON. Keep the launcher with its helper files.")
                        MacStep(3, "Select the request", "In the file chooser, from Downloads or your shared folder.")
                        MacStep(4, "Follow the Terminal prompts", "Choose a private local backup folder and confirm before writing.")
                    }
                    NoteText("Working from the Assay source instead? Open Mac, then usb-backup.")
                }
            }
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }
}

/// A numbered instruction. Numbers, because these really are done in order.
struct MacStep: View {
    @Environment(\.theme) private var t
    let number: Int, title: String, detail: String?
    init(_ number: Int, _ title: String, _ detail: String? = nil) { self.number = number; self.title = title; self.detail = detail }
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 14) {
            Text("\(number)").typeStyle(.headline).monospacedDigit().foregroundStyle(t.ink2).frame(minWidth: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).typeStyle(.body).foregroundStyle(t.ink)
                if let detail { Text(detail).typeStyle(.sub).foregroundStyle(t.ink2) }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine).hairline(from: Metrics.glyphInset)
    }
}
