import SwiftUI
import UniformTypeIdentifiers

/// One crash report, read on this phone and put into plain words. It says how the app stopped, never why.
struct CrashReviewView: View {
    @Environment(\.theme) private var t
    @State private var picking = false
    @State private var reading = false
    @State private var evidence: CrashEvidence?
    @State private var sample = false
    @State private var notice: String?
    @State private var sharing = false

    var body: some View {
        Page("Crash review", second: evidence == nil ? "How an app stopped, in plain words." : sample ? "A made-up report." : "Read from your file.",
             hue: .peach, art: .crash) {
            if let notice { Slab { Notice(.problem, "Report not read", detail: notice).outcome() } }
            if let evidence {
                CrashPage(evidence: evidence, sample: sample)
                Slab("What this tells you") {
                    Text("These fields describe how execution stopped. They do not identify a root cause or establish the health of your device.").typeStyle(.body).foregroundStyle(t.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    RowAction(sample ? "Close the example" : "Finished with this report?", verb: sample ? "Close" : "Clear") { withAnimation(Motion.settle) { reset() } }
                }
            } else {
                Slab("Where to find one", note: "You don’t need to collect a sysdiagnose archive or turn on analytics sharing.") {
                    RowLabel("Open Analytics Data", detail: "Settings → Privacy & Security → Analytics & Improvements", glyph: .symbol("1.circle")).hairline(from: Metrics.glyphInset)
                    RowLabel("Open the app’s report", detail: "The one for the time it stopped", glyph: .symbol("2.circle")).hairline(from: Metrics.glyphInset)
                    RowLabel("Save it to Files", detail: "Share → Save to Files → On My iPhone", glyph: .symbol("3.circle"))
                }
                Slab(note: "One local file, up to 5 MB. Assay reads it on this device without saving a copy.") {
                    RowAction("Never seen one?", detail: "Look at a made-up report first", glyph: .symbol("doc.text"), verb: "Show", action: example).disabled(reading)
                }
            }
        }
        .modifier(CrashBar(reading: reading, share: evidence != nil && !sample, choose: { picking = true }, review: { sharing = true }))
        .navigationDestination(isPresented: $sharing) { if let evidence, !sample { CrashShareView(summary: evidence.summary) } }
        .toolbar { ToolbarItem(placement: .primaryAction) { if evidence != nil, !sample { Button("Another report", systemImage: "folder") { picking = true }.disabled(reading) } } }
        .fileImporter(isPresented: $picking, allowedContentTypes: [UTType(filenameExtension: "ips") ?? .data]) { result in
            switch result {
            case .success(let url):
                reading = true; notice = nil
                Task { @MainActor in
                    let loaded = await Task.detached(priority: .utility) { Result { try CrashReview.read(url) } }.value
                    withAnimation(Motion.settle) {
                        switch loaded {
                        case .success(let report): evidence = report; sample = false
                        // A file that can't be read must not leave the last one standing in for it.
                        case .failure(let error): evidence = nil; sample = false; notice = ((error as? CrashReviewError) ?? .file).rawValue
                        }
                        reading = false
                    }
                }
            case .failure(let error):
                if (error as NSError).code != NSUserCancelledError { notice = CrashReviewError.file.rawValue }
            }
        }
        .onAppear { if AssayPreviewArguments.state("crash-example"), evidence == nil { example() } }
        .task { if AssayPreviewArguments.state("crash-picker") { try? await Task.sleep(for: .seconds(1)); picking = true } }
    }

    private func example() {
        withAnimation(Motion.settle) { reset(); sample = true; evidence = try? CrashReview.parse(CrashReview.sample) }
    }
    private func reset() { evidence = nil; notice = nil; sample = false }
}

private struct CrashBar: ViewModifier {
    let reading: Bool, share: Bool, choose: () -> Void, review: () -> Void
    func body(content: Content) -> some View {
        content.pinned {
            if reading {
                WorkingRow("Reading the report").frame(minHeight: 52)
            } else if share {
                Button("Review summary for sharing", action: review).buttonStyle(PrimaryButtonStyle())
            } else {
                Button("Choose an .ips file", action: choose).buttonStyle(PrimaryButtonStyle())
            }
        }
    }
}

// MARK: - The report

private struct CrashPage: View {
    @Environment(\.theme) private var t
    let evidence: CrashEvidence, sample: Bool

    /// "EXC_BAD_ACCESS — An attempted memory access failed." is a code and what it means.
    private var exception: (code: String, meaning: String) {
        let parts = evidence.exception.components(separatedBy: " — ")
        if parts.count == 2 { return (parts[0], parts[1]) }
        return (evidence.exception, evidence.exception == "Unknown" ? "The report has an exception Assay doesn’t recognise." : "The report doesn’t say which exception it was.")
    }
    private var gaps: Bool { [evidence.osVersion, evidence.exception, evidence.namespace, evidence.signal, evidence.ordinal, evidence.total].contains { $0 == "Unknown" || $0 == "Unavailable" } }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 8) {
                Text(sample ? "Synthetic example" : "Observed in the report").typeStyle(.sub).foregroundStyle(t.heroInk2)
                if sample { DemoStamp(text: "Example", onDark: true) }
            }
            VStack(alignment: .leading, spacing: 6) {
                Text(exception.meaning).typeStyle(.title).foregroundStyle(t.heroInk)
                Text(verbatim: exception.code).typeStyle(.mono).foregroundStyle(t.heroInk2).textSelection(.enabled)
            }
            .fixedSize(horizontal: false, vertical: true)
            if let total = Int(evidence.total), total > 0 { ThreadStrip(total: total, stopped: Int(evidence.ordinal)) }
        }
        .padding(18).frame(maxWidth: .infinity, alignment: .leading)
        .featureSurface()
        Slab(note: gaps ? "Unknown means a value was unrecognised or could not be verified. Unavailable means the information was not supplied." : nil) {
            row("iOS version", evidence.osVersion)
            row("Signal", evidence.signal)
            row("Ended by", evidence.namespace)
            row("Crashing thread, counted from one", evidence.ordinal)
            row("Threads listed", evidence.total)
        }
    }

    private func row(_ name: String, _ value: String) -> some View {
        ValueRow(name, value, evidence: value == "Unknown" || value == "Unavailable" ? .unknown : .observed)
    }
}

/// Every thread in the report as a line: a few lie across the card, many stand side by side. The one that crashed is cut short.
private struct ThreadStrip: View {
    @Environment(\.theme) private var t
    let total: Int, stopped: Int?
    private var shown: Int { min(total, 48) }

    var body: some View {
        let few = shown <= 8
        VStack(alignment: .leading, spacing: 8) {
            Canvas { context, size in
                let long = few ? size.width : size.height, pitch = few ? size.height / CGFloat(shown) : min(24, size.width / CGFloat(shown))
                let width = max(1.5, min(3, pitch * 0.34)), quiet = GraphicsContext.Shading.color(t.heroInk.opacity(0.34))
                for index in 0..<shown {
                    let across = pitch * (CGFloat(index) + 0.5), hit = index + 1 == stopped
                    func line(_ from: CGFloat, _ to: CGFloat) -> Path {
                        var path = Path()
                        path.move(to: few ? CGPoint(x: from, y: across) : CGPoint(x: across, y: from))
                        path.addLine(to: few ? CGPoint(x: to, y: across) : CGPoint(x: across, y: to))
                        return path
                    }
                    // Round ends stay inside the drawing.
                    let end = long - 3
                    context.stroke(line(3, hit ? long * 0.52 : end), with: hit ? .color(t.heroArt.sheet) : quiet, style: StrokeStyle(lineWidth: hit ? width + 1.5 : width, lineCap: .round))
                    if hit { context.stroke(line(long * (few ? 0.58 : 0.68), end), with: quiet, style: StrokeStyle(lineWidth: width, lineCap: .round, dash: [1, width * 2.4])) }
                }
            }
            .frame(height: few ? CGFloat(shown) * 13 : 54).accessibilityHidden(true)
            Text(words).typeStyle(.sub).foregroundStyle(t.heroInk2).fixedSize(horizontal: false, vertical: true)
        }
    }
    private var words: String {
        let more = total > shown ? " The first \(shown) are drawn." : ""
        guard let stopped else { return "\(total.of("thread")) listed. The report doesn’t say which one crashed." + more }
        return "Thread \(stopped) of \(total) crashed." + more
    }
}

// MARK: - Sharing

/// The words that will be shared, and nothing else.
private struct CrashShareView: View {
    @Environment(\.theme) private var t
    let summary: String
    var body: some View {
        Page("Review summary", second: "Everything that will be shared.") {
            Slab(note: "The .ips file itself is never shared.") {
                Text(verbatim: summary).typeStyle(.mono).foregroundStyle(t.ink).lineSpacing(5).textSelection(.enabled).fixedSize(horizontal: false, vertical: true).padding(.vertical, 4)
            }
        }
        .pinned { ShareLink(item: summary) { Text("Share this text only") }.buttonStyle(PrimaryButtonStyle()) }
    }
}
