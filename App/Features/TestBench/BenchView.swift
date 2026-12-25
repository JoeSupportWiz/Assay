import SwiftUI

/// The same few checks, run again whenever something changes, with the last run beside this one.
@MainActor struct BenchView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var t
    @State private var archive = BenchArchive()
    @State private var enabled = false
    @State private var running = false
    @State private var note: (kind: Notice.Kind, title: String, detail: String?)?
    private var current: [BenchRecord] { archive.history.filter { $0.engine == model.engine.mode.rawValue } }

    private static let cards: [(name: String, checks: [BenchCheck])] = [
        ("New iPhone", [.system, .power, .vault]), ("Developer setup", [.system, .vault, .changes]), ("Travel check", [.system, .power])
    ]

    var body: some View {
        Page("Test bench", second: !enabled && note != nil ? "Saved checks can’t be read." : current.first.map { "Last run \($0.at.whenInline)." } ?? "Not run yet.",
             hue: .mint, art: .bench) {
            if let note { Slab { Notice(note.kind, note.title, detail: note.detail).outcome() } }
            if let latest = current.first { result(latest, before: current.dropFirst().first) }
            checklist.disabled(!enabled || running)
        }
        .pinned {
            if enabled, archive.checks.isEmpty { BarNote("Choose at least one check.") }
            Button(running ? "Checking" : "Run saved checklist") { Task { await run() } }.buttonStyle(PrimaryButtonStyle()).disabled(running || !enabled || archive.checks.isEmpty)
        }
        .animation(Motion.settle, value: archive.history)
        .animation(Motion.settle, value: archive.checks)
        // Another engine has runs of its own, and this was about the last one's.
        .onChange(of: model.engineGeneration) { if enabled { note = nil } }
        .onAppear {
            withoutAnimation {
                do { archive = try .load(.standard); enabled = true }
                catch { enabled = false; note = (.problem, "Saved checks could not be read", "Existing records have not been overwritten.") }
                preview()
            }
        }
    }

    // MARK: Checklist

    private var checklist: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle("My checklist")
            ChipRow { ForEach(Self.cards, id: \.name) { card in Button(card.name) { save(card.checks) }.buttonStyle(ChipStyle(selected: archive.checks == card.checks)) } }
            Slab(note: "Only the selected checks run. A check doesn’t start a backup, change a setting or contact a server.") {
                ForEach(BenchCheck.allCases) { check in
                    Toggle(isOn: Binding(get: { archive.checks.contains(check) }, set: { on in save(on ? archive.checks + [check] : archive.checks.filter { $0 != check }) })) {
                        RowLabel(check.rawValue, detail: check.reads, glyph: .symbol(check.symbol))
                    }
                    .hairline(from: Metrics.glyphInset)
                }
            }
        }
    }

    // MARK: Result

    @ViewBuilder private func result(_ latest: BenchRecord, before: BenchRecord?) -> some View {
        Slab("Latest run", note: "Up to 20 runs are kept across engines on this installation. Comparisons use the same engine, not a unique hardware identifier. An unselected check is not a passing result.", demo: latest.engine == "demo") {
            if let before, before.version != latest.version {
                Notice(.caution, "iOS changed since the last run", detail: "\(before.version) then, \(latest.version) now. Recheck compatibility before using an old preset.")
            }
            ForEach(latest.observed, id: \.check) { item in BenchLine(observation: item, before: before?.value(of: item.check), compared: before != nil) }
            if let before { missing(latest, before) }
            if current.count > 1 { RowPush("Earlier runs", glyph: .symbol("clock.arrow.circlepath"), trailing: "\(current.count - 1)") { BenchHistory(runs: Array(current.dropFirst())) } }
        }
    }
    /// Checks that ran last time and not this time. Leaving them out would look like a pass.
    @ViewBuilder private func missing(_ latest: BenchRecord, _ before: BenchRecord) -> some View {
        ForEach(before.observed.filter { latest.value(of: $0.check) == nil }, id: \.check) { old in
            RowLabel(old.check.rawValue, detail: "Not checked this time. Last time: \(old.value)", glyph: .symbol(old.check.symbol)).hairline(from: Metrics.glyphInset)
        }
    }

    // MARK: Work

    private func save(_ checks: [BenchCheck]) {
        var next = archive
        next.checks = BenchCheck.allCases.filter { checks.contains($0) }
        do { try next.write(.standard); archive = next } catch { note = (.problem, "Checklist not saved", "Could not save the checklist.") }
    }

    private func run() async {
        guard enabled, !running else { return }
        running = true; note = nil; defer { running = false }
        let generation = model.engineGeneration, engine = model.engine, checks = archive.checks
        let snapshot = await engine.snapshot()
        guard generation == model.engineGeneration else { note = (.problem, "Engine changed", "Run the check again."); return }
        var observed = [BenchObservation]()
        for check in checks {
            let value: String
            switch check {
            case .system: value = snapshot.osVersion
            case .power: value = ["Low Power Mode", "Thermal state"].map { name in name + ": " + (snapshot.facts.first { $0.label == name }?.value ?? "unknown") }.joined(separator: " · ")
            case .changes: value = String(model.receipts.verifiedChangeCount(engine: engine.mode)) + " verified preference changes"
            case .vault:
                if engine.mode == .demo { value = "Not read in Demo" } else {
                    do { let history = try await VaultStore.shared.history(); value = "\(history.snapshots.count) saved · \(history.unreadable) unreadable records (not a restore test)" } catch { value = "Metadata unavailable" }
                }
            }
            observed.append(.init(check: check, value: value))
        }
        guard generation == model.engineGeneration else { note = (.problem, "Engine changed", "The mixed sample was discarded."); return }
        var next = archive
        next.add(.init(engine: engine.mode.rawValue, version: snapshot.osVersion, observed: observed))
        do {
            try next.write(.standard)
            archive = next
            note = (.info, "Checked", Self.summary(current.first, before: current.dropFirst().first))
            Haptics.success()
        } catch { note = (.problem, "Check not saved", "Could not save the check.") }
    }

    /// What this run says next to the last one. The answers themselves stand right below.
    private static func summary(_ latest: BenchRecord?, before: BenchRecord?) -> String? {
        guard let latest else { return nil }
        guard let before else { return "\(latest.observed.count.of("answer")) kept. The next run is compared with this one." }
        let shared = latest.observed.filter { before.value(of: $0.check) != nil }
        if shared.isEmpty { return "The last run had other checks, so there’s nothing to compare." }
        let changed = shared.filter { before.value(of: $0.check) != $0.value }.count
        return changed == 0 ? "Nothing changed since the last run." : "\(changed.of("answer")) changed since the last run."
    }

    /// CI only: a run with an earlier one to stand beside.
    private func preview() {
        guard AssayPreviewArguments.state("bench-run"), enabled, archive.history.isEmpty, model.engine.mode == .demo else { return }
        archive.checks = BenchCheck.allCases
        let version = model.snapshot?.osVersion ?? "26.1"
        archive.add(.init(engine: "demo", version: version, observed: [.init(check: .system, value: version), .init(check: .power, value: "Low Power Mode: unknown · Thermal state: unknown"), .init(check: .changes, value: "2 verified preference changes")], at: .now.addingTimeInterval(-86_400)))
        archive.add(.init(engine: "demo", version: version, observed: [.init(check: .system, value: version), .init(check: .power, value: "Low Power Mode: unknown · Thermal state: unknown"), .init(check: .vault, value: "Not read in Demo"), .init(check: .changes, value: "3 verified preference changes")]))
    }
}

private extension BenchRecord {
    func value(of check: BenchCheck) -> String? { observed.first { $0.check == check }?.value }
}

private extension BenchCheck {
    var symbol: String {
        switch self {
        case .system: "iphone"
        case .power: "battery.75percent"
        case .vault: "archivebox"
        case .changes: "checkmark.seal"
        }
    }
    var reads: String {
        switch self {
        case .system: "The iOS version the engine reports"
        case .power: "Low Power Mode and thermal state"
        case .vault: "How many checkpoints File Vault holds"
        case .changes: "How many changes were read back"
        }
    }
}

/// One check: what it says now, and in words whether that is different from last time.
private struct BenchLine: View {
    @Environment(\.theme) private var t
    let observation: BenchObservation, before: String?, compared: Bool
    private var changed: Bool { compared && before != nil && before != observation.value }

    var body: some View {
        HStack(alignment: .top, spacing: Metrics.gap) {
            GlyphView(.symbol(observation.check.symbol)).foregroundStyle(t.ink)
            VStack(alignment: .leading, spacing: 3) {
                Text(observation.check.rawValue).typeStyle(.sub).foregroundStyle(t.ink2)
                // Two facts read together are stored on one line.
                ForEach(observation.value.components(separatedBy: " · "), id: \.self) { Text(verbatim: $0).typeStyle(.body).foregroundStyle(t.ink) }
                if changed, let before {
                    Text("Changed. Last time: \(before)").typeStyle(.sub).fontWeight(.semibold).foregroundStyle(t.ink)
                } else if compared {
                    Text(before == nil ? "Not checked last time" : "Same as last time").typeStyle(.sub).foregroundStyle(t.ink2)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if changed { Image(systemName: "arrow.left.arrow.right").font(.footnote.weight(.bold)).foregroundStyle(t.ink).accessibilityHidden(true) }
        }
        .accessibilityElement(children: .combine)
        .hairline(from: Metrics.glyphInset)
    }
}

private struct BenchHistory: View {
    let runs: [BenchRecord]
    var body: some View {
        Page("Earlier runs", second: "Newest first.") {
            ForEach(runs) { run in
                Slab(run.at.when, demo: run.engine == "demo") { ForEach(run.observed, id: \.check) { ValueRow($0.check.rawValue, $0.value) } }
            }
        }
    }
}
