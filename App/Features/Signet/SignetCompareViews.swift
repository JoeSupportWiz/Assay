import SwiftUI

// MARK: - Entitlement matrix

struct SignetMatrixView: View {
    @Environment(\.theme) private var t
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .caption) private var keyWidth: CGFloat = 148
    @ScaledMetric(relativeTo: .caption) private var cellWidth: CGFloat = 76
    let inspection: SignetInspection

    var body: some View {
        let targets = inspection.targetsByNeed, keys = keysByNeed, missing = inspection.missingCount
        Page("Entitlement matrix", second: keys.isEmpty ? "Nothing to compare." : missing == 0 ? "No expected key is missing." : "\(missing.of("expected key")) missing.") {
            if keys.isEmpty {
                EmptyPlate("No entitlements to compare", detail: "None of the profiles list non-standard entitlements.")
            } else {
                VStack(alignment: .leading, spacing: 9) {
                    if typeSize >= .xxLarge { byKey(keys, targets) }
                    else { Slab(targets.count.of("target"), demo: inspection.isDemo) { table(keys, targets).flushRow() } }
                    NoteText(note(targets))
                }
            }
        }
    }

    /// Keys missing somewhere come first, so the gap is on screen when the page opens.
    private var keysByNeed: [String] {
        let short = Set(inspection.targets.flatMap { target in target.profile == nil ? [] : inspection.diff(for: target).filter { $0.kind == .missing }.map(\.key) })
        let keys = inspection.matrixKeys
        return keys.filter(short.contains) + keys.filter { !short.contains($0) }
    }

    private func note(_ targets: [SignetTarget]) -> String {
        let read = targets.filter { $0.binary.state == .xml }.count
        let source = read == targets.count ? "Expected keys were read from each executable."
            : read == 0 ? "Expected keys were inferred from each target’s metadata, not read from its executable."
            : "Expected keys were read from the executable where the column says read, and inferred from metadata elsewhere."
        return "Yes: in the profile. No: not in the profile, not expected. Missing: expected, not in the profile. \(source) This is a key-presence comparison, not a signing verdict."
    }

    // MARK: Table

    /// The keys stand still while the targets slide beneath them. Both halves lay out the same row, so their heights always agree.
    private func table(_ keys: [String], _ targets: [SignetTarget]) -> some View {
        ScrollView(.horizontal) {
            grid(keys, targets, fixed: false)
                .containerRelativeFrame(.horizontal, alignment: .leading) { width, _ in max(width, keyWidth + cellWidth * CGFloat(targets.count)) }
        }
        .scrollIndicators(.visible)
        .overlay(alignment: .leading) {
            grid(keys, targets, fixed: true)
                .frame(width: keyWidth, alignment: .leading).clipped()
                .background(paper)
                .overlay(alignment: .trailing) { Rectangle().fill(t.line).frame(width: 1) }
                .allowsHitTesting(false)
        }
    }

    private func grid(_ keys: [String], _ targets: [SignetTarget], fixed: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            line(fixed: fixed) {
                Text("Entitlement").typeStyle(.note).fontWeight(.semibold).foregroundStyle(t.ink)
            } cells: {
                ForEach(targets) { target in head(target) }
            }
            ForEach(keys, id: \.self) { key in
                Hairline()
                line(fixed: fixed) {
                    SignetCodeText(key).foregroundStyle(t.ink)
                } cells: {
                    ForEach(targets) { target in cell(key, target).frame(width: cellWidth) }
                }
            }
        }
    }

    private func line<Key: View, Cells: View>(fixed: Bool, @ViewBuilder key: () -> Key, @ViewBuilder cells: () -> Cells) -> some View {
        let key = key().padding(.leading, Metrics.rowH).padding(.trailing, 8).frame(width: keyWidth, alignment: .leading)
        let cells = HStack(spacing: 0) { cells() }
        return HStack(spacing: 0) {
            if fixed { key; cells.hidden() } else { key.hidden(); cells }
        }
        .padding(.vertical, 11)
    }

    private func head(_ target: SignetTarget) -> some View {
        VStack(spacing: 3) {
            Text(target.shortName).typeStyle(.note).fontWeight(.semibold).foregroundStyle(t.ink)
            HStack(spacing: 4) {
                EvidenceMark(kind: target.binary.state == .xml ? .observed : .inferred, base: 8)
                Text(target.binary.state == .xml ? "read" : "inferred").typeStyle(.caption)
            }
            .foregroundStyle(t.ink2)
        }
        .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 3).frame(width: cellWidth)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(target.shortName), expected keys \(target.binary.state == .xml ? "read from the executable" : "inferred")")
    }

    private func cell(_ key: String, _ target: SignetTarget) -> some View {
        let answer = SignetAnswer(inspection.cell(key: key, target: target), target: target)
        return VStack(spacing: 4) {
            SignetAnswerMark(answer: answer)
            Text(answer.word).typeStyle(.caption).fontWeight(answer.isMissing ? .bold : .regular).foregroundStyle(answer.isMissing ? t.ink : t.ink2)
        }
        .accessibilityElement(children: .ignore).accessibilityLabel("\(target.shortName), \(key): \(answer.spoken)")
    }

    /// Opaque, because the cells pass underneath. Wallpaper cards are see-through, so theirs is mixed here.
    private var paper: Color {
        t.palette.map { Color(hex: WallpaperPalette.mix($0.ground, 0xFFFFFF, 0.11)) } ?? t.card
    }

    /// Large type: one card per key, one line per target.
    private func byKey(_ keys: [String], _ targets: [SignetTarget]) -> some View {
        VStack(alignment: .leading, spacing: Metrics.gap) {
            if inspection.isDemo { DemoStamp() }
            ForEach(keys, id: \.self) { key in
                Slab {
                    SignetCodeText(key, role: .mono).foregroundStyle(t.ink).accessibilityAddTraits(.isHeader)
                    ForEach(targets) { target in
                        let answer = SignetAnswer(inspection.cell(key: key, target: target), target: target)
                        HStack(alignment: .top, spacing: Metrics.gap) {
                            SignetAnswerMark(answer: answer)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(target.shortName).typeStyle(.body).foregroundStyle(t.ink)
                                Text(answer.word).typeStyle(.sub).fontWeight(answer.isMissing ? .bold : .regular).foregroundStyle(answer.isMissing ? t.ink : t.ink2)
                            }
                        }
                        .accessibilityElement(children: .ignore).accessibilityLabel("\(target.shortName), \(key): \(answer.spoken)")
                    }
                }
            }
        }
    }
}

/// What one profile says about one key.
private enum SignetAnswer {
    case yes, no, missing(read: Bool), noProfile

    init(_ cell: SignetCell, target: SignetTarget) {
        switch cell {
        case .present: self = .yes
        case .absent: self = .no
        case .missing: self = target.profile == nil ? .noProfile : .missing(read: target.binary.state == .xml)
        }
    }
    var isMissing: Bool { if case .missing = self { true } else { false } }
    var word: String {
        switch self { case .yes: "yes"; case .no: "no"; case .missing: "missing"; case .noProfile: "no profile" }
    }
    var spoken: String {
        switch self {
        case .yes: SignetCell.present.spoken
        case .no: SignetCell.absent.spoken
        case .missing(let read): "\(SignetCell.missing.spoken), \(read ? "read from the executable" : "inferred")"
        case .noProfile: "expected, but there is no profile to look in"
        }
    }
}

/// A missing key is filled in only when the request was read. An inferred one is the outline.
private struct SignetAnswerMark: View {
    @Environment(\.theme) private var t
    let answer: SignetAnswer
    @ScaledMetric(relativeTo: .caption) private var size: CGFloat = 24

    var body: some View {
        ZStack {
            switch answer {
            case .yes: sign("checkmark", t.ink)
            case .no: sign("minus", t.ink2)
            case .missing(let read):
                if read { StampShape.lozenge.fill(Palette.peachDeep) }
                else { StampShape.lozenge.fill(Palette.peachDeep.opacity(0.22)); StampShape.lozenge.stroke(Palette.peachDeep, lineWidth: 2) }
                sign("xmark", read ? Color(hex: 0x2E0F00) : t.ink)
            case .noProfile:
                StampShape.oval.stroke(t.ink2, style: StrokeStyle(lineWidth: 1.5, dash: [3, 2.6]))
                sign("questionmark", t.ink2)
            }
        }
        .frame(width: size, height: size).accessibilityHidden(true)
    }
    private func sign(_ name: String, _ colour: Color) -> some View {
        Image(systemName: name).font(.system(size: size * 0.46, weight: .bold)).foregroundStyle(colour)
    }
}

// MARK: - Requested vs allowed

struct SignetDiffView: View {
    let inspection: SignetInspection

    var body: some View {
        let missing = inspection.missingCount
        Page("Requested vs allowed", second: missing == 0 ? "Nothing is missing from a profile." : "\(missing.of("key")) missing from a profile.") {
            ForEach(inspection.targetsByNeed) { SignetTargetDiff(inspection: inspection, target: $0) }
            NoteText("Extra keys are only allowed by the profile, not asked for. When a key is on both sides, values may still differ.")
        }
    }
}

private struct SignetTargetDiff: View {
    @Environment(\.theme) private var t
    @ScaledMetric(relativeTo: .caption) private var column: CGFloat = 62
    let inspection: SignetInspection, target: SignetTarget

    private var read: Bool { target.binary.state == .xml }

    var body: some View {
        let lines = sorted
        Slab(inspection.label(for: target), demo: target.isDemo) {
            VStack(alignment: .leading, spacing: 5) {
                SignetCodeText(target.bundleID).foregroundStyle(t.ink)
                Tag(style: read ? .observed : .inferred(nil), text: read ? "Observed: requests read from the executable" : "Inferred: requests worked out from metadata", colour: t.ink2)
            }
            if target.profile == nil { Notice(.info, "No profile to compare", detail: "The allowed set is unknown.") }
            if lines.isEmpty {
                if target.profile != nil { Text("Nothing to compare.").typeStyle(.body).foregroundStyle(t.ink2) }
            } else {
                HStack(spacing: 0) {
                    Text("Key").frame(maxWidth: .infinity, alignment: .leading)
                    Text(read ? "Requested" : "Expected").frame(width: column)
                    Text("Allowed").frame(width: column)
                }
                .typeStyle(.caption).fontWeight(.semibold).foregroundStyle(t.ink2).lineLimit(1).minimumScaleFactor(0.7).accessibilityHidden(true)
            }
            ForEach(lines) { row($0) }
        }
    }

    private var sorted: [SignetDiffLine] {
        let all = inspection.diff(for: target)
        return [SignetDiffLine.Kind.missing, .same, .extra].flatMap { kind in all.filter { $0.kind == kind } }
    }

    private func row(_ line: SignetDiffLine) -> some View {
        HStack(alignment: .center, spacing: 0) {
            VStack(alignment: .leading, spacing: 3) {
                SignetCodeText(line.key).foregroundStyle(t.ink)
                ForEach(values(line), id: \.self) { SignetCodeText($0).foregroundStyle(t.ink2) }
                Text(outcome(line)).typeStyle(.note).fontWeight(line.kind == .missing ? .bold : .regular).foregroundStyle(line.kind == .missing ? t.ink : t.ink2)
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(.trailing, 6)
            side(line.kind == .extra ? .no : .yes).frame(width: column)
            side(line.kind != .missing ? .yes : target.profile == nil ? .noProfile : .missing(read: read)).frame(width: column)
        }
        .accessibilityElement(children: .combine)
    }

    private func side(_ answer: SignetAnswer) -> some View { SignetAnswerMark(answer: answer) }

    /// Both values when the executable was read and they are not the same.
    private func values(_ line: SignetDiffLine) -> [String] {
        let allowed = target.profile?.entitlements[line.key], asked = target.binary.values[line.key]
        switch line.kind {
        case .missing: return asked.map { [$0] } ?? []
        case .extra: return [line.note]
        case .same:
            guard let asked, let allowed, asked != allowed else { return [line.note] }
            return ["Requested: \(asked)", "Allowed: \(allowed)"]
        }
    }

    private func outcome(_ line: SignetDiffLine) -> String {
        switch line.kind {
        case .missing: target.profile == nil ? "? Unknown, no profile" : "− Missing from the profile"
        case .extra: "+ Extra, allowed only"
        case .same: "= Key present on both sides"
        }
    }
}

// MARK: - Expiry

struct SignetExpiryView: View {
    @Environment(\.theme) private var t
    let inspection: SignetInspection
    let icsURL: URL?

    var body: some View {
        let usage = inspection.usageByExpiry
        Page("Profile expiry", second: second(usage.first?.profile)) {
            if usage.isEmpty {
                EmptyPlate("No provisioning profiles found", detail: "An unsigned build has none to expire. Nothing to export.")
            } else {
                Slab(usage.count.of("profile"), note: "Days are counted from now to the profile’s expiry date. Nearer days are drawn wider apart.", demo: inspection.isDemo) {
                    if usage.contains(where: { $0.profile.expirationDate != nil }) {
                        SignetAxisView(usage: usage, numbered: true).padding(.vertical, 6)
                    }
                    ForEach(Array(usage.enumerated()), id: \.offset) { index, use in row(index + 1, use.profile, use.targets) }
                }
                Slab("Reminders") {
                    Text("One event per profile at its expiry time, with reminders 14 days, 3 days and at expiry. Import the file into any calendar app. Nothing is added automatically.")
                        .typeStyle(.sub).foregroundStyle(t.ink).fixedSize(horizontal: false, vertical: true)
                    if icsURL == nil { Notice(.problem, "Calendar file not available", detail: "Go back to Signet and open this page again.") }
                }
            }
        }
        .pinned {
            if let icsURL, !usage.isEmpty {
                ShareLink(item: icsURL) { Text("Share expiry calendar (.ics)") }.buttonStyle(PrimaryButtonStyle())
            }
        }
    }

    private func second(_ next: SignetProfile?) -> String {
        guard let next else { return "Nothing to expire." }
        guard let days = next.daysLeft() else { return "No expiry dates given." }
        if days < 0 { return "At least one has expired." }
        return days == 0 ? "The first ends within a day." : "The first ends in \(days.of("day"))."
    }

    private func row(_ number: Int, _ profile: SignetProfile, _ targets: [SignetTarget]) -> some View {
        let tier = SignetExpiryTier(daysLeft: profile.daysLeft())
        return HStack(alignment: .top, spacing: Metrics.gap) {
            SignetPinMark(number: number, tier: tier)
            VStack(alignment: .leading, spacing: 3) {
                Text(profile.name).typeStyle(.headline).foregroundStyle(t.ink)
                Text(profile.expiryWords()).typeStyle(.body).foregroundStyle(t.ink)
                if let date = profile.expirationDate {
                    Text(date.formatted(date: .long, time: .shortened)).typeStyle(.sub).foregroundStyle(t.ink2)
                }
                ForEach(targets) { SignetCodeText($0.bundleID).foregroundStyle(t.ink2) }
            }
            .monospacedDigit().fixedSize(horizontal: false, vertical: true)
        }
        .hairline(from: Metrics.glyphInset)
        .accessibilityElement(children: .combine)
    }
}

/// The number from the axis, beside the profile it stands for.
private struct SignetPinMark: View {
    @Environment(\.theme) private var t
    let number: Int, tier: SignetExpiryTier
    @ScaledMetric(relativeTo: .headline) private var size: CGFloat = 26
    var body: some View {
        let shape = SignetExpiryAxis.shape(tier)
        ZStack {
            if tier == .none { shape.stroke(t.ink2, style: StrokeStyle(lineWidth: 1.5, dash: [3, 2.6])) }
            else { shape.fill(SignetExpiryAxis.fill(tier, solid: t.ink)) }
            Text("\(number)").font(.system(size: size * 0.5, weight: .bold)).foregroundStyle(tier == .none ? t.ink2 : SignetExpiryAxis.sign(tier, onSolid: t.pinInk))
        }
        .frame(width: size, height: size).accessibilityHidden(true)
    }
}

/// The axis with this build's dates. Numbered on paper, plain on the featured card.
struct SignetAxisView: View {
    @Environment(\.theme) private var t
    let usage: [(profile: SignetProfile, targets: [SignetTarget])], numbered: Bool

    var body: some View {
        let pins = self.pins
        let ink = numbered ? SignetExpiryAxis.Ink(line: t.ink3, label: t.ink2, solid: t.ink, onSolid: t.pinInk)
                           : SignetExpiryAxis.Ink(line: t.heroInk2, label: t.heroInk2, solid: t.heroInk, onSolid: Palette.ink)
        Canvas { context, size in SignetExpiryAxis.draw(context, size: size, pins: pins, ink: ink) }
            .frame(maxWidth: .infinity).frame(height: SignetExpiryAxis.height(pins)).accessibilityHidden(true)
    }

    private var pins: [SignetExpiryAxis.Pin] {
        usage.enumerated().compactMap { index, use in
            guard let date = use.profile.expirationDate else { return nil }
            return SignetExpiryAxis.Pin(days: date.timeIntervalSinceNow / 86_400, tier: SignetExpiryTier(daysLeft: use.profile.daysLeft()), number: numbered ? index + 1 : nil)
        }
    }
}

extension Theme {
    /// Numbers on a mark filled with the theme's ink.
    fileprivate var pinInk: Color { palette.map { Color(hex: $0.ground) } ?? (isDark ? Palette.ink : .white) }
}

// MARK: - Receipt

struct SignetReceiptView: View {
    let inspection: SignetInspection

    var body: some View {
        let text = SignetReceipt.text(for: inspection)
        Page("Build receipt", second: "Shared exactly as shown.") {
            VStack(alignment: .leading, spacing: 14) {
                Slip(tail: .none, draft: inspection.isDemo) { SignetReceiptText(text: text) } stub: { EmptyView() }
                NoteText("Contains the app ID, version, targets, profile names, expiry and the SHA-256 of the file. Device lists show a count only. No certificates, UDIDs or keys are included.")
            }
        }
        .pinned {
            ShareLink(item: text, subject: Text("Signet build receipt")) { Text("Share receipt") }.buttonStyle(PrimaryButtonStyle())
        }
    }
}

/// Sets the plain text as a printed slip, line by line. Nothing is added, left out or reworded.
private struct SignetReceiptText: View {
    @Environment(\.theme) private var t
    let text: String

    var body: some View {
        let lines = text.trimmingCharacters(in: .newlines).components(separatedBy: "\n")
        VStack(alignment: .leading, spacing: 9) {
            ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
                if line.isEmpty { Hairline().padding(.vertical, 6) }
                else if index == 0 { Text(line).typeStyle(.section).foregroundStyle(t.ink).padding(.bottom, 2).accessibilityAddTraits(.isHeader) }
                else { row(line) }
            }
        }
        .textSelection(.enabled)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// "Name: value" becomes a small name over its value. Anything else is a sentence.
    @ViewBuilder private func row(_ line: String) -> some View {
        let target = line.hasPrefix("- "), detail = line.hasPrefix("  ")
        if let cut = line.range(of: ": ") {
            let name = String(line[..<cut.lowerBound]) + ":", value = String(line[cut.upperBound...])
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 12) { label(name).lineLimit(1); Spacer(minLength: 8); figure(value).lineLimit(1) }
                VStack(alignment: .leading, spacing: 2) { label(name); figure(value) }
            }
            .padding(.leading, detail ? 14 : 0).padding(.top, target ? 6 : 0)
            .accessibilityElement(children: .combine)
        } else {
            Text(line).typeStyle(.sub).fontWeight(.semibold).foregroundStyle(t.ink).fixedSize(horizontal: false, vertical: true)
        }
    }
    private func label(_ text: String) -> some View {
        Text(text.trimmingCharacters(in: .whitespaces)).typeStyle(.note).foregroundStyle(t.ink2).fixedSize(horizontal: false, vertical: true)
    }
    private func figure(_ text: String) -> some View {
        Text(text).typeStyle(.monoSmall).foregroundStyle(t.ink).fixedSize(horizontal: false, vertical: true)
    }
}
