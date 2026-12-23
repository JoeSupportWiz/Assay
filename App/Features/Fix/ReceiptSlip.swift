import SwiftUI

// The receipt is Assay's own object. It looks the same when a fix has just finished and when it is found again in Undo history.

/// A saved value: solid when there is one, an empty outline when there is none, dashed when nobody could read it.
struct ValuePill: View {
    enum Kind { case present, absent, unknown }
    @Environment(\.theme) private var t
    let text: String, kind: Kind
    init(_ text: String, _ kind: Kind) { self.text = text; self.kind = kind }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 7, style: .continuous)
        Text(text).typeStyle(.mono).foregroundStyle(kind == .present ? t.onPill : t.ink)
            .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 9).padding(.vertical, 3.5)
            .background { if kind == .present { shape.fill(t.pillInk) } }
            .overlay {
                if kind != .present { shape.strokeBorder(kind == .unknown ? t.ink2 : t.ink, style: StrokeStyle(lineWidth: 1.2, dash: kind == .unknown ? [3.5, 2.8] : [])) }
            }
    }
}

extension Theme {
    fileprivate var pillInk: Color { isDark ? ink : isHomage ? ink : Palette.ink }
    fileprivate var onPill: Color { palette.map { Color(hex: $0.ground) } ?? (isDark ? Palette.ink : .white) }
}

/// One change, before and after, with the name of the setting behind it.
struct ChangeLines: View {
    @Environment(\.theme) private var t
    let change: Change
    /// False when the page already carries the change's name.
    var named = true
    var item: Receipt.Item? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            if named || item == nil {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    if named { Text(change.label).typeStyle(.headline).foregroundStyle(t.ink).fixedSize(horizontal: false, vertical: true); Spacer(minLength: 4) }
                    if item == nil { Tag(style: change.tier.tag) }
                }
            }
            Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 14, verticalSpacing: 7) {
                GridRow {
                    Text("Before").typeStyle(.sub).foregroundStyle(t.ink2)
                    if !change.beforeKnown { ValuePill("unknown", .unknown) }
                    else if let before = change.before { ValuePill(before.display, .present) }
                    else { ValuePill("not set", .absent) }
                }
                GridRow {
                    Text(item == nil || item?.outcome == .simulated ? "After" : item?.outcome == .verified ? "Read back" : "Asked for").typeStyle(.sub).foregroundStyle(t.ink2)
                    if let after = change.after { ValuePill(after.display, .present) }
                    else { ViewThatFits(in: .horizontal) { HStack(spacing: 8) { removed; hint }; VStack(alignment: .leading, spacing: 4) { removed; hint } } }
                }
            }
            if let item { OutcomeLine(item: item) }
            Text("\(change.target.domain) › \(change.target.key)").typeStyle(.monoSmall).foregroundStyle(t.ink2)
                .fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .ignore).accessibilityLabel(spoken)
    }

    private var removed: some View { ValuePill("removed", .absent) }
    private var hint: some View { Text("iOS uses its default").typeStyle(.note).foregroundStyle(t.ink2) }
    private var spoken: String {
        let before = !change.beforeKnown ? "unknown, it couldn’t be read" : change.before?.display ?? "not set"
        let after = change.after?.display ?? "removed, so iOS uses its default"
        return [change.label, "Before: \(before)", "After: \(after)", item.map { [$0.outcome.tag.1, $0.note].compactMap { $0 }.joined(separator: ". ") } ?? "Risk: \(change.tier.title)", "Setting \(change.target.key)"].joined(separator: ". ")
    }
}

/// How one change went. A fact, so it never borrows a risk colour.
private struct OutcomeLine: View {
    @Environment(\.theme) private var t
    let item: Receipt.Item
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                switch item.outcome {
                case .verified: EvidenceMark(kind: .observed)
                case .unverified, .simulated: EvidenceMark(kind: .unknown)
                case .failed: Image(systemName: "xmark").font(.caption.weight(.heavy)).foregroundStyle(t.dangerInk)
                case .skipped: Image(systemName: "minus").font(.caption.weight(.heavy))
                }
                Text(item.outcome.tag.1).typeStyle(.sub).fontWeight(.semibold)
            }
            .foregroundStyle(t.ink)
            // The note often repeats the outcome. Print it only when it adds something.
            if let note = item.note, note != item.outcome.tag.1, item.outcome != .simulated {
                Text(note).typeStyle(.note).foregroundStyle(t.ink2).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

struct ReceiptSlip: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var t
    let receipt: Receipt
    private var r: Receipt { receipt }

    var body: some View {
        let plan = model.receipts.undoPlan(for: r, engine: model.engine.mode)
        Slip(tail: plan != nil ? .stub : r.rolledBack ? .torn : .none, draft: r.dryRun) {
            VStack(alignment: .leading, spacing: 18) {
                head
                marks
                ForEach(Array(r.items.enumerated()), id: \.offset) { _, item in
                    VStack(alignment: .leading, spacing: 14) { Hairline(); ChangeLines(change: item.change, item: item) }
                }
            }
        } stub: {
            if let plan { stub(plan) }
        }
    }

    private var head: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                FoldMark().fill(t.ink).frame(width: 15, height: 21).accessibilityHidden(true)
                Spacer(minLength: 0)
                if r.engine == .demo { DemoStamp() }
                Text(model.receipts.receipts.contains { $0.id == r.id } ? "Receipt #\(r.id)" : "Not saved").typeStyle(.headline).monospacedDigit().foregroundStyle(t.ink)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(r.title).typeStyle(.sub).foregroundStyle(t.ink2)
                Text(r.headline).typeStyle(.title).foregroundStyle(t.ink)
                Text("\(r.engine.title) · \(r.when)").typeStyle(.sub).foregroundStyle(t.ink2).monospacedDigit()
            }
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
        }
    }

    /// What was established, struck like the marks on silver. A dashed one was not checked.
    private var marks: some View {
        HStack(alignment: .top, spacing: 6) {
            Hallmark(shape: .shield, sign: .text("\(r.items.count)"), caption: r.items.count == 1 ? "change" : "changes")
            Hallmark(shape: .arch, sign: .symbol("tray.and.arrow.down"), caption: known ? (r.dryRun ? "Read first" : "Saved first") : "Not saved", finish: known ? .verified : .open)
            proof
            if !r.dryRun, r.status != .failed { screen }
        }
    }
    private var known: Bool { !r.items.isEmpty && r.items.allSatisfy(\.change.beforeKnown) }
    private var proof: Hallmark {
        if r.dryRun { return Hallmark(shape: .cut, sign: .symbol("pencil.slash"), caption: "Not written", finish: .open) }
        if !r.items.isEmpty, r.items.allSatisfy({ $0.outcome == .verified }) { return Hallmark(shape: .cut, sign: .symbol("checkmark"), caption: "Read back", finish: .verified) }
        if r.status == .failed { return Hallmark(shape: .cut, sign: .symbol("xmark"), caption: "Not applied", finish: .warning) }
        return Hallmark(shape: .cut, sign: .symbol("exclamationmark"), caption: "Not all read", finish: .caution)
    }
    private var screen: Hallmark {
        switch r.userConfirmed {
        case true?: Hallmark(shape: .oval, sign: .symbol("eye"), caption: "You agreed", finish: .verified)
        case false?: Hallmark(shape: .oval, sign: .symbol("eye"), caption: "You said no", finish: .warning)
        case nil: Hallmark(shape: .oval, sign: .symbol("eye"), caption: "Your screen", finish: .open)
        }
    }

    private func stub(_ plan: OperationPlan) -> some View {
        Button { model.activePlan = plan } label: {
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(r.reversibleCount == 1 ? "Undo this" : "Undo \(r.reversibleCount) changes").typeStyle(.headline).foregroundStyle(t.ink)
                    Text(putsBack).typeStyle(.sub).foregroundStyle(t.ink2)
                }
                .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Image(systemName: "arrow.uturn.backward").font(.body.weight(.semibold)).foregroundStyle(t.ink)
            }
            .padding(.horizontal, 20).padding(.top, 17).padding(.bottom, 21).contentShape(Rectangle())
            .accessibilityElement(children: .combine)
        }
        .buttonStyle(CardButtonStyle()).accessibilityHint("Shows what will change first.")
    }
    private var putsBack: String {
        guard r.items.count == 1 else { return "Puts back the saved values" }
        return r.items[0].change.before.map { "Puts back \($0.display)" } ?? "Removes the setting again"
    }
}

extension Receipt {
    /// Never a bare "Fixed": it says what was proved.
    var headline: String {
        switch status {
        case .complete: "Applied and read back"
        case .partial: "Not all changes were verified"
        case .failed: "No verified changes"
        case .simulated: "Dry run, nothing written"
        case .rolledBack: "Rolled back"
        }
    }
    var when: String {
        let time = date.formatted(date: .omitted, time: .shortened)
        if Calendar.current.isDateInToday(date) { return "Today \(time)" }
        if Calendar.current.isDateInYesterday(date) { return "Yesterday \(time)" }
        return date.formatted(date: .abbreviated, time: .shortened)
    }
}

extension ReceiptStore {
    /// Why a receipt has no stub to tear off, or nil when it has one.
    func undoNote(for r: Receipt, engine: EngineMode) -> String? {
        guard undoPlan(for: r, engine: engine) == nil else { return nil }
        if storageIssue != nil { return "Undo history is paused, so nothing can be undone yet." }
        if r.dryRun { return "Nothing was written, so there is nothing to undo." }
        if r.rolledBack { return "Already undone." }
        if r.kind == .undo || r.kind == .restoreAll { return "An undo can’t itself be undone." }
        if r.status == .failed { return "No change was verified, so there is nothing Assay can safely undo." }
        if r.engine != engine { return "This was made with \(r.engine.title). Choose that engine in More to undo it." }
        if r.items.contains(where: { !$0.change.beforeKnown }) { return "The old value couldn’t be read first, so Assay can’t put it back." }
        if !r.undoable { return "Not every change was read back, so Assay leaves this one alone." }
        return "A newer receipt changed the same setting. Undo that one first."
    }
}
