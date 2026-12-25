import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// A report for Minis, another app. It is only an outline until the person has read it and said yes.
/// Push inside the existing NavigationStack. Preparing a report does not hand it off.
@MainActor
struct MinisReviewView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var t
    @Environment(\.openURL) private var openURL
    @State private var choosingLog = false
    @State private var logSummary: MinisTransport?
    @State private var loadingLog = false
    @State private var logGeneration = UUID()
    @State private var exportName = "assay-minis-report"
    @State private var includeReceipts = false
    @State private var request: Request?
    @State private var document: MinisDocument?
    /// The same report before it became text, for the summary beside it.
    @State private var report: MinisReport?
    @State private var showingPreview = false
    @State private var reviewed = false
    @State private var exporting = false
    @State private var notice: News?
    @State private var usedDemoHook = false

    /// Shown beside the control that caused it.
    private struct News {
        enum Place { case log, handover, action }
        let place: Place, kind: Notice.Kind, title: String, detail: String
    }
    private struct Inputs: Equatable {
        let mode: EngineMode?
        let receipts: Bool
        let log: MinisTransport?
    }
    private struct Request: Equatable {
        let id = UUID()
        let inputs: Inputs
    }
    private var inputs: Inputs { Inputs(mode: model.engineMode, receipts: includeReceipts, log: logSummary) }
    private var current: MinisDocument? { request?.inputs == inputs ? document : nil }
    private var ready: MinisDocument? { reviewed ? current : nil }
    private var preparing: Bool { request != nil && document == nil }
    private var mode: EngineMode { model.engineMode ?? .demo }

    var body: some View {
        Page("Minis report", second: ready != nil ? "Reviewed. Ready to hand over." : current != nil ? "Waiting for your review." : preparing ? "Reading a snapshot." : "Not prepared yet.") {
            slip
            Slab("Choose what goes in", note: "Changing this starts a new report.") {
                Toggle("Include receipt summaries", isOn: $includeReceipts)
                if mode != .demo { logRow; news(.log) }
            }
            handover
            Slab(note: "Separate from the report. Paste into your chat if useful.") {
                DisclosureGroup {
                    VStack(alignment: .leading, spacing: 14) {
                        Text(verbatim: Self.prompt).typeStyle(.sub).foregroundStyle(t.ink2).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
                        Button("Copy prompt only") { copy(Self.prompt); model.show(Toast(kind: .success, title: "Prompt copied", subtitle: "Without report data")) }.buttonStyle(SmallButtonStyle())
                    }
                } label: { Text("Optional analysis prompt").typeStyle(.body) }
            }
        }
        .toolbar { ToolbarItem(placement: .primaryAction) { if current != nil { Button("Prepare a new report", systemImage: "arrow.clockwise", action: prepare).disabled(preparing || loadingLog) } } }
        .pinned { action }
        .animation(Motion.settle, value: reviewed)
        .animation(Motion.settle, value: current == nil)
        .onChange(of: model.engineMode) { logGeneration = UUID(); logSummary = nil; loadingLog = false; invalidate() }
        .onChange(of: inputs) { invalidate() }
        .task(id: request) { [request] in
            if let request, document == nil { await capture(request) }
        }
        .onAppear {
            let args = AssayPreviewArguments.values
            if !usedDemoHook, args.contains("-uiDemo"), args.contains("-minisReportPreview"),
               model.engineMode == .demo, !includeReceipts {
                usedDemoHook = true
                prepare()
            }
        }
        .sheet(isPresented: $showingPreview) {
            if let current { preview(current).environment(\.theme, t) }
        }
        .fileImporter(isPresented: $choosingLog, allowedContentTypes: [.data]) { result in
            if let refusal = result.refusal { notice = News(place: .log, kind: .problem, title: "Log not opened", detail: refusal) }
            guard case .success(let url) = result else { return }
            let token = UUID(); logGeneration = token; loadingLog = true; invalidate()
            Task {
                let summary = await Task.detached(priority: .utility) { try? MinisTransport.fromFile(url) }.value
                guard token == logGeneration, mode != .demo else { return }
                loadingLog = false; logSummary = summary
                if summary == nil { notice = News(place: .log, kind: .problem, title: "No recognised backup events", detail: "Choose a UTF-8 app or minimuxer log of 8 MB or less. Nothing was saved or shared.") }
            }
        }
        .fileExporter(isPresented: $exporting, document: ready, contentType: .json,
                      defaultFilename: exportName) { result in
            switch result {
            case .success: model.show(Toast(kind: .success, title: "Report saved", subtitle: "The reviewed JSON is in Files"))
            case .failure(let error):
                let nsError = error as NSError
                guard nsError.domain != NSCocoaErrorDomain || nsError.code != NSUserCancelledError else { return }
                notice = News(place: .handover, kind: .problem, title: "File not saved", detail: "Try another folder, share the JSON or copy it into your chat.")
            }
        }
    }

    // MARK: The report

    private var slip: some View {
        Slip(tail: .none, draft: ready == nil) {
            VStack(alignment: .leading, spacing: 18) {
                SlipHead("For Minis", demo: mode == .demo)
                VStack(alignment: .leading, spacing: 4) {
                    Text(ready != nil ? "Reviewed by you" : current != nil ? "Read it before it goes" : "What it will hold").typeStyle(.section).foregroundStyle(t.ink)
                    Text(sourceName + ". " + limits).typeStyle(.sub).foregroundStyle(t.ink2)
                }
                .fixedSize(horizontal: false, vertical: true)
                VStack(alignment: .leading, spacing: 13) {
                    let shown = current == nil ? nil : report
                    part("Device facts", shown.map { $0.facts.map(\.name).joined(separator: ", ") } ?? (mode == .demo ? "The status bar override" : "iOS version, battery, power and heat"), count: shown?.facts.count)
                    part("Check findings", "By name, with how sure each one is", count: shown?.findings.count)
                    part("Receipts", includeReceipts ? "Up to 20, by number, date and outcome" : "Not included", count: includeReceipts ? shown?.receipts.count : nil, included: includeReceipts)
                    if mode != .demo { part("Backup log", logSummary.map(Self.counts) ?? "Not included", count: nil, included: logSummary != nil) }
                }
                Hairline()
                Text("Never in it: your name, identifiers, file paths, log lines or the values inside a receipt.").typeStyle(.note).foregroundStyle(t.ink2).fixedSize(horizontal: false, vertical: true)
            }
        } stub: { EmptyView() }
    }

    private func part(_ name: String, _ detail: String, count: Int?, included: Bool = true) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: included ? "checkmark" : "minus").font(.footnote.weight(.bold)).foregroundStyle(included ? t.ink : t.ink2).frame(width: 18).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(name).typeStyle(.body).foregroundStyle(included ? t.ink : t.ink2)
                Text(detail).typeStyle(.sub).foregroundStyle(t.ink2)
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            if let count { Text("\(count)").typeStyle(.headline).foregroundStyle(t.ink).monospacedDigit() }
        }
        .accessibilityElement(children: .combine)
    }
    private static func counts(_ log: MinisTransport) -> String { "Counts only: \(log.heartbeatSamples.of("backup sample")), \(log.explicitResetLines.of("reset line"))" }

    @ViewBuilder private var logRow: some View {
        if loadingLog {
            WorkingRow("Reading the log")
        } else if let summary = logSummary {
            RowAction("Backup log", detail: Self.counts(summary), verb: "Remove") { logSummary = nil }
        } else {
            RowAction("Backup log", detail: "Optional. Only counts are kept.", verb: "Add") { choosingLog = true }
        }
    }

    private var sourceName: String { mode == .demo ? "Demo, sample data" : "Real, local iPhone data" }

    private var limits: String {
        switch mode {
        case .demo: "Clock findings and backup progress are examples, not observations from your iPhone."
        case .iphone: "Assay can read what iOS shares about this iPhone, not its settings or backup progress. Missing evidence does not rule out a problem."
        case .mac: "Assay can read what iOS shares about this iPhone, not its settings or the backups on your Mac. Missing evidence does not rule out a problem."
        }
    }

    @ViewBuilder private func news(_ place: News.Place) -> some View {
        if let notice, notice.place == place { Notice(notice.kind, notice.title, detail: notice.detail).outcome() }
    }

    // MARK: Handing it over

    @ViewBuilder private var action: some View {
        news(.action)
        if preparing {
            WorkingRow("Preparing the report").frame(minHeight: 52)
        } else if let ready {
            Button("Copy report and open Minis") {
                guard let url = URL(string: "minis://action/new_chat") else { return }
                notice = nil
                copy(Self.prompt + "\n\n" + ready.text)
                openURL(url) { ok in if !ok { notice = News(place: .action, kind: .caution, title: "Minis didn’t open", detail: "Report copied. Open Minis manually and paste it into a chat.") } }
            }
            .buttonStyle(PrimaryButtonStyle())
        } else if current != nil {
            Button("Review the report") { showingPreview = true }.buttonStyle(PrimaryButtonStyle())
        } else {
            BarNote("Reads a snapshot. Nothing is changed, saved or sent.")
            Button("Prepare report", action: prepare).buttonStyle(PrimaryButtonStyle()).disabled(loadingLog)
        }
    }

    private var handover: some View {
        VStack(alignment: .leading, spacing: 9) {
            Slab("Other ways to hand it over", note: (ready == nil ? "These open up once you’ve reviewed the report. " : "")
                 + "Minis is a separate app. Your chosen Minis model may be hosted. No automatic upload.") {
                ShareLink(item: ready?.text ?? "") { RowLabel("Share reviewed JSON", glyph: .symbol("square.and.arrow.up")) }.hairline(from: Metrics.glyphInset)
                RowAction("Reviewed JSON", detail: "Clears from the clipboard after three minutes", glyph: .symbol("doc.on.doc"), verb: "Copy") {
                    guard let ready else { return }
                    copy(ready.text)
                    model.show(Toast(kind: .success, title: "Report copied", subtitle: "Paste it into the chat you choose"))
                }
                RowAction("A file of it", detail: "The same bytes, in a folder you choose", glyph: .symbol("folder"), verb: "Save") { notice = nil; exporting = ready != nil }
                news(.handover)
            }
            .disabled(ready == nil)
            NoteText("For optional read-only MCP access, choose the Assay Reports folder you set up in Minis. Assay runs no live server or background sync. A file is exported only when you save it.")
        }
    }

    // MARK: Review

    private func preview(_ document: MinisDocument) -> some View {
        SheetPage {
            Page("Review report", heading: false) {
                if let report {
                    Slab("In short", note: limits, demo: mode == .demo) {
                        ForEach(report.facts, id: \.name) { evidenceRow($0.name, $0.value, $0.evidence) }
                        ForEach(report.findings, id: \.id) { finding in
                            evidenceRow(name(of: finding.id), finding.evidence.capitalized, finding.evidence)
                        }
                        ValueRow("Receipts", report.receipts.isEmpty ? (includeReceipts ? "None yet" : "Not included") : "\(report.receipts.count)")
                    }
                }
                Slab("The whole report", note: "This is the complete JSON. Sharing and copying use this text; Files saves the same bytes.") {
                    Text(verbatim: document.text).typeStyle(.monoSmall).foregroundStyle(t.ink).lineSpacing(3).textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading).fixedSize(horizontal: false, vertical: true).padding(.vertical, 4)
                }
            }
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { showingPreview = false } } }
            .pinned {
                BarNote("This opens up copying and sharing. Nothing is sent yet.")
                Button("Use this report") { reviewed = current != nil; showingPreview = false }.buttonStyle(PrimaryButtonStyle())
            }
        }
    }

    /// The report names a finding by its code. People get its title, whether or not Assay has checked since it was made.
    private func name(of id: String) -> String {
        model.findings.first { $0.id == id }?.title ?? Knowledge.symptoms.first { $0.id == id }?.title ?? id
    }

    /// The report says how each thing is known but not how sure Assay is, so no percentage is shown or spoken.
    private func evidenceRow(_ name: String, _ value: String, _ word: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            EvidenceMark(kind: word == "observed" ? .observed : word == "inferred" ? .inferred : .unknown).foregroundStyle(t.ink)
            Text(name).typeStyle(.body).foregroundStyle(t.ink2)
            Spacer(minLength: 8)
            Text(value).typeStyle(.body).foregroundStyle(t.ink).multilineTextAlignment(.trailing).monospacedDigit()
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine).accessibilityValue(word.capitalized)
    }

    // MARK: Work

    private func prepare() {
        invalidate()
        request = Request(inputs: inputs)
    }

    private func invalidate() {
        request = nil
        document = nil
        report = nil
        reviewed = false
        showingPreview = false
        exporting = false
        notice = nil
    }

    // The engine can suspend without respecting cancellation. Check identity AND live inputs
    // before touching the model or publishing either a result or an error.
    private func accepts(_ candidate: Request) -> Bool {
        !Task.isCancelled && request == candidate && inputs == candidate.inputs
    }

    private func capture(_ candidate: Request) async {
        guard accepts(candidate) else { return }
        do {
            var captured = try await MinisReport.capture(from: model, includeReceipts: candidate.inputs.receipts)
            guard accepts(candidate) else { return }
            captured.importedLogSummary = candidate.inputs.mode == .demo ? nil : candidate.inputs.log
            exportName = "assay-minis-report-" + String(Int(captured.capturedAt.timeIntervalSince1970)) + "-" + String(UUID().uuidString.prefix(6))
            document = try MinisDocument(data: captured.encoded())
            report = captured
            if AssayPreviewArguments.state("minis-reviewed") { reviewed = true } else { showingPreview = true }
        } catch {
            guard accepts(candidate) else { return }
            invalidate()
            notice = News(place: .action, kind: .problem, title: "Report not prepared", detail: "Nothing was shared. Check the selected engine and try again.")
        }
    }

    private func copy(_ text: String) {
        UIPasteboard.general.setItems([[UTType.utf8PlainText.identifier: text]], options: [.localOnly: true, .expirationDate: Date().addingTimeInterval(180)])
    }

    private static let prompt = """
    Analyse only the attached Assay report. Identify its source first; don’t treat Demo data as evidence about my phone. Cite the JSON fields behind each conclusion and distinguish observations, hypotheses and unknowns.

    For a clock stuck at 09:41, what would distinguish a display override from incorrect system time? For a slow or stalled backup, what do the recorded progress, power and thermal facts actually establish? Don’t infer a trend from a single snapshot. Rank plausible explanations, note missing evidence and suggest read-only checks I can make next. Don’t run commands or change settings.
    """
}
