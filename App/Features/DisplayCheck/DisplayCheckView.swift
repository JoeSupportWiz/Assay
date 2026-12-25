import SwiftUI
import UniformTypeIdentifiers

/// Is the status bar telling the truth? This phone's own clock is read by Assay. The status bar is *reported by the person*,
/// twice, a minute apart, because nothing in iOS lets an app read it.
struct DisplayCheckView: View {
    @Environment(\.theme) private var t
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var typed = ""
    @State private var trusted = ""
    @State private var clock = DisplayClockReport()
    @State private var clockError = ""
    @State private var lineReport: String?
    @State private var lineTime: Date?
    @State private var evidence: DisplayImportEvidence?
    @State private var picking = false
    @State private var reading = false
    @State private var error = ""
    /// A minute has passed since the first reading.
    @State private var ready = false
    /// Ten minutes have, so a second reading can no longer make a pair.
    @State private var expired = false
    @State private var clearing = false
    private enum Field: Hashable { case status, reference }
    @FocusState private var field: Field?

    private var first: DisplayClockReport.Sample? { clock.samples.first }
    private var done: Bool { clock.samples.count == 2 }

    var body: some View {
        Page("Clock & Lock Screen", second: done ? "Two readings recorded." : first != nil ? "One reading recorded." : "Two readings, a minute apart.",
             hue: .sky, desk: 120) {
            now
            if done { result } else { readings }
            line
            log
            if !done, first != nil || evidence != nil || lineReport != nil {
                Slab(note: Self.shareNote) {
                    ShareLink(item: report) { RowLabel("Share what you have so far", glyph: .symbol("square.and.arrow.up")) }
                    exactText
                }
            }
            next
        }
        .pinned { action }
        .animation(Motion.settle, value: clock.samples.count)
        .animation(Motion.settle, value: ready)
        .previewAsk($clearing)
        .task(id: clock.samples.count) {
            guard clock.samples.count == 1, let first else { return }
            do {
                try await Task.sleep(until: first.instant.advanced(by: .seconds(60)), clock: .continuous)
                try Task.checkCancellation()
                ready = true
                try await Task.sleep(until: first.instant.advanced(by: .seconds(600)), clock: .continuous)
                try Task.checkCancellation()
                expired = true
            } catch { /* Dismissing or clearing the check cancels the wait. */ }
        }
        .fileImporter(isPresented: $picking, allowedContentTypes: [.data], onCompletion: read)
        .onAppear(perform: preview)
    }

    private func startAgain(_ detail: String) -> some View {
        RowAction("Start again", detail: detail, verb: "Clear") { clearing = true }
            .confirmationDialog("Clear these readings?", isPresented: $clearing, titleVisibility: .visible) {
                Button("Clear readings", role: .destructive) { clear() }
                Button("Cancel", role: .cancel) { }
            } message: { Text("They aren’t saved anywhere else.") }
    }

    // MARK: This iPhone's clock

    private var now: some View {
        VStack(alignment: .leading, spacing: 0) {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                VStack(alignment: .leading, spacing: 2) {
                    Text("This iPhone’s own clock").typeStyle(.headline).foregroundStyle(t.heroInk)
                    Text(context.date, format: .dateTime.hour().minute().second()).figureStyle(58).foregroundStyle(t.heroInk).lineLimit(1).minimumScaleFactor(0.5)
                    Text("\(context.date.formatted(.dateTime.weekday(.wide).day().month(.wide))), \(TimeZone.current.identifier)").typeStyle(.sub).foregroundStyle(t.heroInk2)
                }
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
            }
            .padding(18)
            Rectangle().fill(t.heroInk.opacity(0.14)).frame(height: 1).padding(.leading, 18)
            HStack(spacing: 14) {
                SettingPicture(DisplayPresetCopy.clock, on: true, tier: .reversible).clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Check the very top of the phone").typeStyle(.headline).foregroundStyle(t.heroInk)
                    Text("Assay can read device time, but not the status bar.").typeStyle(.note).foregroundStyle(t.heroInk2)
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            .padding(18).accessibilityElement(children: .combine)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .featureSurface()
    }

    // MARK: Readings

    private var readings: some View {
        Slab("Is the status bar right?") {
            StepRow("First reading", detail: first.map { "You saw \($0.status.text). This iPhone said \(time($0))." }, first == nil ? .current : .passed)
            if first == nil { fields }
            if let first, !ready {
                TimelineView(.periodic(from: .now, by: 1)) { _ in
                    StepRow("Wait one minute", detail: "\(Self.left(until: first.instant.advanced(by: .seconds(60)))) to go", .current)
                }
                .hairline(from: Metrics.glyphInset)
            } else {
                StepRow("Wait one minute", first == nil ? .waiting : .passed)
            }
            if let first, ready, !expired {
                TimelineView(.periodic(from: .now, by: 1)) { _ in
                    StepRow("Second reading", detail: "Record it within \(Self.left(until: first.instant.advanced(by: .seconds(600)))).", .current)
                }
                .hairline(from: Metrics.glyphInset)
                fields
            } else {
                StepRow("Second reading", detail: expired ? "More than ten minutes have passed, so this pair can’t be compared." : nil, .waiting)
            }
            if first != nil, !expired { startAgain("Clears the first reading") }
        }
    }

    @ViewBuilder private var fields: some View {
        FieldRow("What the status bar shows") {
            TextField("Status bar time", text: $typed, prompt: Text("9:41 or 14:26").foregroundStyle(t.ink2)).focused($field, equals: .status).keyboardType(.numbersAndPunctuation)
        }
        FieldRow("A clock you trust, if you have one", hint: "For your current location, in 24-hour time. Don’t copy this phone’s time. Only a match in both readings can tell a stuck display from a wrong clock.") {
            TextField("Trusted local time, 24-hour", text: $trusted, prompt: Text("21:41").foregroundStyle(t.ink2)).focused($field, equals: .reference).keyboardType(.numbersAndPunctuation)
        }
        if !clockError.isEmpty { Notice(.problem, "Not recorded", detail: clockError).outcome() }
    }

    private func time(_ sample: DisplayClockReport.Sample) -> String {
        sample.date.formatted(Date.VerbatimFormatStyle(format: "\(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased)):\(minute: .twoDigits)", timeZone: sample.zone, calendar: .current))
    }
    private static func left(until instant: ContinuousClock.Instant) -> String {
        let seconds = max(0, (ContinuousClock.now.duration(to: instant) / .seconds(1)).rounded(.up))
        return Duration.seconds(seconds).formatted(.time(pattern: .minuteSecond))
    }

    // MARK: Result

    private var result: some View {
        Slab("What the readings show", note: Self.shareNote) {
            Notice(verdict.kind, verdict.title, detail: clock.summary).outcome()
            if typeSize.isAccessibilitySize {
                ForEach(Array(clock.samples.enumerated()), id: \.offset) { index, sample in
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Reading \(index + 1)").typeStyle(.headline).foregroundStyle(t.ink)
                        Text(sample.displayDetails).typeStyle(.sub).foregroundStyle(t.ink2)
                    }
                    .accessibilityElement(children: .combine)
                }
            } else {
                table
            }
            if let elapsed = clock.elapsedDescription { Text(elapsed).typeStyle(.sub).foregroundStyle(t.ink2) }
            exactText
            startAgain("Clears both readings")
        }
    }

    /// What sharing sends, word for word.
    private var exactText: some View {
        DisclosureGroup {
            Text(report).typeStyle(.sub).foregroundStyle(t.ink2).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
        } label: { Text("Read the exact text").typeStyle(.body) }
    }

    /// The two readings side by side, with what each reported time was against this phone's clock.
    private var table: some View {
        Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 12) {
            GridRow {
                Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                ForEach(["First", "Second"], id: \.self) { Text($0).typeStyle(.sub).foregroundStyle(t.ink2) }
            }
            GridRow {
                Text("This iPhone").typeStyle(.sub).foregroundStyle(t.ink)
                ForEach(clock.samples, id: \.date) { figure(time($0), nil) }
            }
            GridRow {
                Text("Status bar,\nyou said").typeStyle(.sub).foregroundStyle(t.ink)
                ForEach(clock.samples, id: \.date) { figure($0.status.text, word($0.statusResult)) }
            }
            GridRow {
                Text("Trusted clock,\nyou said").typeStyle(.sub).foregroundStyle(t.ink)
                ForEach(clock.samples, id: \.date) { figure($0.reference?.text ?? "None", $0.referenceResult.map(word)) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(clock.samples.enumerated().map { "Reading \($0.offset + 1). \($0.element.displayDetails)" }.joined(separator: ". "))
    }
    private func figure(_ time: String, _ word: String?) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(time).typeStyle(.section).foregroundStyle(t.ink).monospacedDigit()
            if let word { Text(word).typeStyle(.caption).foregroundStyle(t.ink2) }
        }
        .frame(minWidth: 84, alignment: .leading)
    }
    private func word(_ result: DisplayClockComparison) -> String {
        switch result {
        case .matches: "Fits"
        case .indeterminate: "A minute out"
        case .differs: "Differs"
        }
    }

    private var verdict: (kind: Notice.Kind, title: String) {
        switch clock.finding {
        case .empty, .incomplete: (.info, "One more reading needed")
        case .timing: (.problem, "This pair can’t be compared")
        case .other: (.info, "Not two reports of 9:41")
        case .ambiguous: (.info, "Too close to 9:41 to tell")
        case .unconfirmed: (.caution, "Needs a clock you trust")
        case .conflicting: (.caution, "Check this iPhone’s own clock")
        case .supported: (.caution, "This points to the display, not the clock")
        }
    }

    // MARK: Pinned action

    @ViewBuilder private var action: some View {
        if done {
            ShareLink(item: report) { Text("Share check summary") }.buttonStyle(PrimaryButtonStyle())
        } else if expired {
            Button("Start again") { clear() }.buttonStyle(PrimaryButtonStyle())
        } else if let first, !ready {
            TimelineView(.periodic(from: .now, by: 1)) { _ in
                BarNote("The second reading opens in \(Self.left(until: first.instant.advanced(by: .seconds(60)))).").monospacedDigit()
            }
            Button("Record second reading") { }.buttonStyle(PrimaryButtonStyle()).disabled(true)
        } else {
            Button(first == nil ? "Record first reading" : "Record second reading", action: record).buttonStyle(PrimaryButtonStyle())
        }
    }

    // MARK: Extras

    private var line: some View {
        Slab("Lock Screen line", note: "This observation is separate from the clock and from the preset log. Assay cannot inspect the live Lock Screen.") {
            HStack(spacing: 14) {
                SettingPicture(DisplayPresetCopy.line, on: true, tier: .reversible).clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                Text("Some presets draw a red or green line across the top of the Lock Screen.").typeStyle(.sub).foregroundStyle(t.ink2).fixedSize(horizontal: false, vertical: true)
            }
            PickerRow("What you see", selection: Binding(get: { lineReport }, set: { lineReport = $0; lineTime = $0 == nil ? nil : Date() })) {
                Text("Not recorded").tag(nil as String?)
                ForEach(["Green line", "Red line", "No line", "Not sure"], id: \.self) { Text($0).tag(Optional($0)) }
            }
            if let lineTime { Text("Reported by you at \(lineTime.formatted(date: .omitted, time: .shortened)).").typeStyle(.sub).foregroundStyle(t.ink2) }
        }
    }

    private var log: some View {
        Slab("Preset log", note: "Only exact names in complete preset-import lists count. Repeated imports may be the same preset. This is historical evidence, not a read-back from the phone.") {
            if reading { WorkingRow("Reading the log") } else {
                RowAction("GoldenNugget log", detail: "Looks for the two known settings", glyph: .symbol("doc.text.magnifyingglass"), verb: evidence == nil ? "Choose" : "Replace") { picking = true }
            }
            if let e = evidence {
                ValueRow("Complete preset lists", "\(e.records)")
                if e.records > 0 {
                    ValueRow("Recording status override", "\(e.recordingRecords) of \(e.records)")
                    ValueRow("Unlock indicator (red/green line)", "\(e.authLineRecords) of \(e.records)")
                    Text("Last complete list: recording override \(e.lastRecording ? "listed" : "not listed"); unlock indicator \(e.lastAuthLine ? "listed" : "not listed").")
                        .typeStyle(.sub).foregroundStyle(t.ink2)
                } else {
                    Text("No complete preset lists found. This does not tell you whether either setting is enabled.").typeStyle(.sub).foregroundStyle(t.ink2)
                }
            }
            if !error.isEmpty { Notice(.problem, "Log not read", detail: error).outcome() }
        }
    }

    private var next: some View {
        Slab("What to do next") {
            advice("The status bar is wrong, but this iPhone is right", "First stop any active screen recording or mirroring and compare again. Don’t change Date & Time just to remove a display override.")
            advice("Another app turned on a test setting", "If you enabled the unlock-test indicator or recording-status override in another app, use that app’s undo or targeted reset for that setting. Don’t select a whole-device reset. If the source tool can’t restore the original value, this app can’t safely invent it.")
            advice("This iPhone’s own clock is wrong", "Check it against a clock you trust, then go to Settings → General → Date & Time, including the time zone.")
        }
    }
    private func advice(_ title: String, _ detail: String) -> some View {
        DisclosureGroup { Text(detail).typeStyle(.sub).foregroundStyle(t.ink2).fixedSize(horizontal: false, vertical: true) } label: { Text(title).typeStyle(.body) }
    }

    // MARK: Work

    private static let shareNote = "Share before leaving to keep a copy. Includes reading times, time zones and any line report or preset counts, never the imported log. Assay doesn’t save these observations."

    private func read(_ result: Result<URL, Error>) {
        guard case .success(let url) = result else { return }
        reading = true; evidence = nil; error = ""
        Task {
            let parsed = await Task.detached(priority: .utility) { () -> DisplayImportEvidence? in
                let scoped = url.startAccessingSecurityScopedResource(); defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }; defer { try? handle.close() }
                let max = 8 * 1024 * 1024
                do {
                    var data = Data()
                    while data.count <= max, let chunk = try handle.read(upToCount: min(65_536, max + 1 - data.count)), !chunk.isEmpty { data.append(chunk) }
                    guard data.count <= max, !data.contains(0), let text = String(data: data, encoding: .utf8) else { return nil }
                    return DisplayImportEvidence.parse(text)
                } catch { return nil }
            }.value
            reading = false; evidence = parsed
            if parsed == nil { error = "Choose a UTF-8 text log of up to 8 MB. No data was changed." }
        }
    }

    private func record() {
        do {
            try clock.record(status: typed, reference: trusted)
            typed = ""; trusted = ""; field = nil; clockError = ""; ready = false
            Haptics.success()
        } catch { clockError = error.localizedDescription }
    }

    private func clear() {
        clock = DisplayClockReport(); typed = ""; trusted = ""; clockError = ""; ready = false; expired = false; field = nil
    }

    private var report: String {
        var rows = ["Assay · Clock & Lock Screen (read-only)", clock.text]
        if let lineReport, let lineTime { rows.append("\(lineTime.ISO8601Format()) · Lock Screen, user-reported: \(lineReport). Not read from system preferences.") }
        if let e = evidence { rows.append("Historical preset imports: \(e.records). Recording override listed: \(e.recordingRecords). Unlock indicator listed: \(e.authLineRecords). No current preference value observed.") }
        return rows.joined(separator: "\n")
    }

    /// CI only: readings that would otherwise take a minute to make.
    private func preview() {
        guard clock.samples.isEmpty else { return }
        func trusted(_ date: Date) -> String { DisplayMinute(date.formatted(Date.VerbatimFormatStyle(format: "\(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased)):\(minute: .twoDigits)", timeZone: .current, calendar: .current)))?.text ?? "" }
        if AssayPreviewArguments.state("clock-wait") { try? clock.record(status: "9:41", reference: trusted(.now), instant: .now.advanced(by: .seconds(-14))) }
        if AssayPreviewArguments.state("clock-result") {
            let earlier = Date.now.addingTimeInterval(-95)
            try? clock.record(status: "9:41", reference: trusted(earlier), date: earlier, instant: .now.advanced(by: .seconds(-95)))
            Task {
                // With the page already open, as it is after a tap.
                try? await Task.sleep(for: .seconds(1))
                try? clock.record(status: "9:41", reference: trusted(.now))
                lineReport = "Green line"; lineTime = .now
            }
        }
    }
}
