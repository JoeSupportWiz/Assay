import SwiftUI

/// Four weeks of receipts for the selected engine. A day opens into its own receipts.
struct ReceiptCalendarView: View {
    let receipts: [Receipt]
    let engine: EngineMode
    @Environment(\.theme) private var t
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var selected: Date?

    private enum Kind: CaseIterable { case verified, uncertain, preview
        var word: String { switch self { case .verified: "Verified"; case .uncertain: "Not all verified"; case .preview: "Dry runs only" } }
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { time in
            let days = ReceiptCalendar.days(receipts.map { .init(date: $0.date, engine: $0.engine.rawValue, preview: $0.dryRun) }, engine: engine.rawValue, now: time.date, calendar: .current)
            let busy = days.filter { $0.total > 0 }
            Slab(engine == .demo ? "Demo receipts · last 28 days" : "\(engine.title) · last 28 days", note: "Counts include previews and failed attempts, not just verified changes.") {
                if busy.isEmpty {
                    Text("No receipts saved in this period for this engine.").typeStyle(.body).foregroundStyle(t.ink2).fixedSize(horizontal: false, vertical: true)
                } else if typeSize.isAccessibilitySize {
                    ForEach(busy) { Text(summary($0)).typeStyle(.body).foregroundStyle(t.ink).fixedSize(horizontal: false, vertical: true) }
                } else {
                    VStack(alignment: .leading, spacing: 10) {
                        grid(days)
                        legend(busy)
                    }
                    .padding(.vertical, 5)
                    if let day = busy.first(where: { $0.date == selected }) {
                        Text(summary(day)).typeStyle(.sub).foregroundStyle(t.ink2).fixedSize(horizontal: false, vertical: true)
                        ForEach(on(day)) { ReceiptRow($0) }
                    }
                }
            }
        }
    }

    // MARK: Grid

    private func grid(_ days: [ReceiptDay]) -> some View {
        let week = Array(repeating: GridItem(.flexible(), spacing: 5), count: 7)
        return LazyVGrid(columns: week, spacing: 5) {
            ForEach(days.prefix(7)) { Text($0.date, format: .dateTime.weekday(.narrow)).typeStyle(.caption).foregroundStyle(t.ink2).accessibilityHidden(true) }
            ForEach(days) { day in
                if day.total == 0 {
                    number(day).foregroundStyle(t.ink2).frame(maxWidth: .infinity, minHeight: 44).accessibilityHidden(true)
                } else {
                    Button { withAnimation(Motion.settle) { selected = selected == day.date ? nil : day.date }; Haptics.selection() } label: { cell(day) }
                        .buttonStyle(CardButtonStyle())
                        .accessibilityLabel(summary(day)).accessibilityAddTraits(selected == day.date ? [.isSelected] : [])
                        .accessibilityHint("Shows this day’s receipts.")
                }
            }
        }
    }

    /// The month is named where it starts, so the numbers can't be misread.
    private func number(_ day: ReceiptDay) -> some View {
        let first = Calendar.current.component(.day, from: day.date) == 1
        return VStack(spacing: 0) {
            Text(day.date, format: .dateTime.day()).typeStyle(.sub)
            if first { Text(day.date, format: .dateTime.month(.abbreviated)).typeStyle(.caption) }
        }
        .monospacedDigit()
    }

    private func cell(_ day: ReceiptDay) -> some View {
        let shape = RoundedRectangle(cornerRadius: min(t.tileRadius, 12), style: .continuous), kind = kind(day)
        return VStack(spacing: 0) {
            Text(day.date, format: .dateTime.day()).typeStyle(.sub).fontWeight(.semibold)
            Text("\(day.total)").typeStyle(.caption)
        }
        .monospacedDigit()
        .foregroundStyle(kind == .preview ? t.ink : Palette.ink)
        .frame(maxWidth: .infinity, minHeight: 44)
        .background { if kind != .preview { shape.fill(paper(kind)) } }
        .overlay {
            if kind == .preview { shape.strokeBorder(t.ink2, style: StrokeStyle(lineWidth: 1.2, dash: [3.5, 2.8])) }
            if selected == day.date { shape.inset(by: -3).strokeBorder(t.ink, lineWidth: 2) }
        }
        .contentShape(Rectangle())
    }

    private func legend(_ busy: [ReceiptDay]) -> some View {
        let used = Set(busy.map(kind))
        return HStack(spacing: 14) {
            ForEach(Kind.allCases.filter(used.contains), id: \.word) { kind in
                HStack(spacing: 6) {
                    let swatch = RoundedRectangle(cornerRadius: 4, style: .continuous)
                    ZStack { if kind == .preview { swatch.strokeBorder(t.ink2, style: StrokeStyle(lineWidth: 1.2, dash: [3, 2.4])) } else { swatch.fill(paper(kind)) } }.frame(width: 13, height: 13)
                    Text(kind.word).typeStyle(.note).foregroundStyle(t.ink2)
                }
            }
        }
        .accessibilityHidden(true)
    }
    private func paper(_ kind: Kind) -> Color { kind == .verified ? Palette.mint : ModuleHue.butter.mid }

    // MARK: Days

    private func on(_ day: ReceiptDay) -> [Receipt] {
        receipts.filter { $0.engine == engine && Calendar.current.isDate($0.date, inSameDayAs: day.date) }
    }
    private func kind(_ day: ReceiptDay) -> Kind {
        let real = on(day).filter { !$0.dryRun }
        if real.isEmpty { return .preview }
        return real.allSatisfy { $0.items.allSatisfy { $0.outcome == .verified } && !$0.items.isEmpty } ? .verified : .uncertain
    }
    private func summary(_ d: ReceiptDay) -> String {
        "\(d.date.formatted(date: .abbreviated, time: .omitted)): \(d.previews) preview\(d.previews == 1 ? "" : "s"), \(d.other) other receipt\(d.other == 1 ? "" : "s")."
    }
}
