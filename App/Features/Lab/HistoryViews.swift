import SwiftUI

struct HistoryView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var t
    @State private var confirmNewHistory = false

    private var store: ReceiptStore { model.receipts }

    var body: some View {
        Page("Undo history", second: second, hue: .lilac, art: .receipts) {
            if let issue = store.storageIssue {
                Slab {
                    Notice(.problem, "Undo history is paused", detail: issue.message)
                    RowAction("Read history again", verb: "Read") { withAnimation(Motion.settle) { store.reload() } }
                    if issue == .damaged { RowAction("Start a new history", detail: "Keeps the damaged file as a backup", verb: "Start") { confirmNewHistory = true } }
                }
            } else {
                if let backup = store.lastBackupName {
                    Slab { Notice(.success, "New history started", detail: "The previous history is kept on this device as \(backup).") }
                }
                if store.receipts.isEmpty {
                    EmptyPlate("Nothing yet.", second: "Receipts are kept here.", detail: "Every change you apply or preview leaves a receipt here. An undo is offered only for verified reversible changes.")
                } else {
                    restore
                    ForEach(grouped, id: \.0) { day, items in
                        // One stamp for the day when all of it is practice.
                        let practice = items.allSatisfy { $0.engine == .demo }
                        Slab(day, demo: practice) { ForEach(items) { ReceiptRow($0, stamped: !practice) } }
                    }
                }
                ReceiptCalendarView(receipts: store.receipts, engine: model.engine.mode)
            }
        }
        .alert("Start a new undo history?", isPresented: $confirmNewHistory) {
            Button("Keep existing history", role: .cancel) { }
            Button("Keep backup and start new history") {
                store.startNewHistory()
                if store.storageIssue == nil { Voice.say("New history started.") }
            }
        } message: {
            Text("Assay will keep the original file as a backup. The new history starts empty; old changes won’t be available to undo from it.")
        }
    }

    private var second: String {
        if store.storageIssue != nil { return "Paused." }
        if store.receipts.isEmpty { return "Nothing to undo." }
        // An undo needs the engine that made the change.
        let mode = model.engine.mode, here = standing.contains { $0.engine != mode } ? " here" : ""
        let made = Self.applied(standing), stuck = Self.applied(standing.filter { !$0.undoable || $0.engine != mode })
        guard made > 0 else { return store.receipts.contains(where: \.rolledBack) ? "Everything is undone." : "Nothing was changed." }
        let undo = stuck == 0 ? (made == 1 ? "It can be undone." : "All can be undone.")
            : stuck < made ? "\(stuck)\u{00A0}can’t be undone\(here)."
            : made == 1 ? "It can’t be undone\(here)." : "None can be undone\(here)."
        return "\(made.of("change")) made. " + undo
    }

    /// Changes that are still in place. An undo has a receipt of its own, which isn't a change to undo.
    private var standing: [Receipt] {
        store.receipts.filter { !$0.dryRun && !$0.rolledBack && $0.kind != .undo && $0.kind != .restoreAll }
    }
    private static func applied(_ receipts: [Receipt]) -> Int {
        receipts.reduce(0) { $0 + $1.items.filter { $0.outcome.potentiallyApplied }.count }
    }

    /// Offered only when every step back is known. Otherwise it says so instead of disappearing.
    private var restore: some View {
        let plan = store.restoreAllPlan(engine: model.engine.mode)
        return Slab(note: "Undo is limited to verified changes from the selected engine. If a value or its history is uncertain, Assay leaves it alone.") {
            if let plan {
                RowAction("Restore to before Assay", detail: plan.changes.count == 1 ? "Puts back 1 saved value" : "Puts back \(plan.changes.count) saved values", glyph: .symbol("arrow.counterclockwise"), verb: "Review") { model.activePlan = plan }
            } else {
                HStack(spacing: Metrics.gap) {
                    GlyphView(.symbol("arrow.counterclockwise")).foregroundStyle(t.ink2)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Restore to before Assay").typeStyle(.body).foregroundStyle(t.ink)
                        Text(whyNot).typeStyle(.sub).foregroundStyle(t.ink2)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
    private var whyNot: String {
        let made = standing.filter { $0.engine == model.engine.mode && Self.applied([$0]) > 0 }
        if made.isEmpty { return "Nothing to put back with \(model.engine.mode.title)." }
        let reason = made.allSatisfy(\.undoable) ? "the saved values don’t follow on from each other, so what came first isn’t known." : "at least one change wasn’t fully verified, or its old value isn’t known."
        return "Not offered: \(reason) Open a receipt below to see whether it can still be undone."
    }

    private var grouped: [(String, [Receipt])] {
        let cal = Calendar.current
        let f = DateFormatter(); f.dateStyle = .medium; f.timeStyle = .none
        var order: [String] = []; var map: [String: [Receipt]] = [:]
        for r in store.receipts {
            let key = cal.isDateInToday(r.date) ? "Today" : (cal.isDateInYesterday(r.date) ? "Yesterday" : f.string(from: r.date))
            if map[key] == nil { order.append(key) }
            map[key, default: []].append(r)
        }
        return order.map { ($0, map[$0] ?? []) }
    }
}

/// A receipt in a list: its outcome as a struck mark, then the same outcome in words.
struct ReceiptRow: View {
    @Environment(\.theme) private var t
    let receipt: Receipt, stamped: Bool
    init(_ receipt: Receipt, stamped: Bool = true) { self.receipt = receipt; self.stamped = stamped }

    var body: some View {
        NavigationLink(value: LabRoute.receipt(receipt.id)) {
            HStack(spacing: 13) {
                ReceiptMark(status: receipt.status)
                VStack(alignment: .leading, spacing: 2) {
                    Text(receipt.title).typeStyle(.body)
                    Text(facts).typeStyle(.sub).foregroundStyle(t.ink2).monospacedDigit()
                }
                .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if stamped, receipt.engine == .demo { DemoStamp() }
                Chevron()
            }
            .accessibilityElement(children: .combine)
        }
        .hairline(from: Metrics.rowH + 30 + 13)
    }
    private var facts: String {
        let n = receipt.items.count, time = receipt.date.formatted(date: .omitted, time: .shortened)
        return "\(receipt.statusTag.1) · \(time) · \(n) change\(n == 1 ? "" : "s")"
    }
}

/// The shape changes with the outcome as well as the colour. A dry run is only an outline.
struct ReceiptMark: View {
    @Environment(\.theme) private var t
    let status: Receipt.Status
    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 30

    var body: some View {
        ZStack {
            switch status {
            case .complete: StampShape.cut.fill(Palette.mintDeep); sign("checkmark", Color(hex: 0x06281A))
            case .partial: StampShape.cut.fill(Palette.butterDeep); sign("exclamationmark", Color(hex: 0x2A1F00))
            case .failed: StampShape.lozenge.fill(Palette.peachDeep); sign("xmark", Color(hex: 0x2E0F00))
            case .simulated: StampShape.cut.stroke(t.ink2, style: StrokeStyle(lineWidth: 1.4, dash: [3, 2.6])); sign("pencil.slash", t.ink2)
            case .rolledBack: StampShape.arch.stroke(t.ink2, lineWidth: 1.4); sign("arrow.uturn.backward", t.ink)
            }
        }
        .frame(width: size, height: size).accessibilityHidden(true)
    }
    private func sign(_ name: String, _ colour: Color) -> some View {
        Image(systemName: name).font(.system(size: size * 0.42, weight: .bold)).foregroundStyle(colour)
    }
}

struct ReceiptView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var t
    let id: Int

    var body: some View {
        if let r = model.receipts.receipts.first(where: { $0.id == id }) {
            Page("Receipt", heading: false) {
                VStack(alignment: .leading, spacing: 14) {
                    ReceiptSlip(receipt: r)
                    if let note = model.receipts.undoNote(for: r, engine: model.engine.mode) {
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Image(systemName: "arrow.uturn.backward").accessibilityHidden(true)
                            Text(note).fixedSize(horizontal: false, vertical: true)
                        }
                        .typeStyle(.sub).foregroundStyle(t.ink2).accessibilityElement(children: .combine)
                    }
                }
                if open(r) { question(r) }
            }
            .animation(Motion.settle, value: r.rolledBack)
        } else {
            Page("Receipt", heading: false) { EmptyPlate("Receipt not found", detail: "It may belong to a history that was replaced.") }
        }
    }

    /// Some effects can only be seen later, so the question stays open here.
    private func open(_ r: Receipt) -> Bool {
        model.receipts.storageIssue == nil && r.userConfirmed == nil && !r.dryRun && !r.rolledBack && r.status != .failed
    }
    private func question(_ r: Receipt) -> some View {
        let asked = r.items.count == 1 ? Knowledge.symptoms.first { $0.culprit == r.items[0].change.target && r.kind == .fix }?.userCheck : nil
        return VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                SectionTitle(asked ?? "Did everything look right afterwards?")
                NoteText(r.engine == .demo ? "This was the sample device, so your own screen hasn’t changed." : "Assay can read the setting back, but only you can see whether the screen looks right.")
            }
            HStack(spacing: 10) {
                Button("Yes") { say(r, true) }.buttonStyle(SecondaryButtonStyle())
                Button("No") { say(r, false) }.buttonStyle(SecondaryButtonStyle())
            }
        }
    }
    private func say(_ r: Receipt, _ ok: Bool) {
        withAnimation(Motion.settle) { model.receipts.confirm(r.id, ok: ok) }
        if ok { Haptics.success() }
    }
}
