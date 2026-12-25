import SwiftUI

struct LabView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var t
    @Environment(\.dynamicTypeSize) private var typeSize

    private var demo: Bool { model.engine.mode == .demo }
    /// Things about the device, not the standing limits of this build.
    private var needsLook: Int { model.findings.filter { $0.id != "prefs-unreadable" }.count }
    /// Stays as it is while a check runs, like the line in the card, so nothing below jumps. The button says that one is running.
    private var second: String {
        guard model.lastCheck != nil else { return "Not checked yet." }
        // Without the settings behind them, most known problems can't be ruled out.
        if needsLook == 0 { return model.engine.canRead ? "Nothing needs a look." : "What iOS shares looks fine." }
        return needsLook == 1 ? "1 thing needs a look." : "\(needsLook) things need a look."
    }

    var body: some View {
        Page("Lab", second: second, root: true) {
            VStack(spacing: Metrics.gap) {
                check
                describe
            }
            tools
            Slab("Copies and undo") {
                if !demo {
                    RowLink("USB backup with a Mac", glyph: .symbol("externaldrive"), to: LabRoute.usbHandoff)
                    RowLink("Edit a display preset copy", glyph: .symbol("doc.on.doc"), to: LabRoute.displayPreset)
                }
                RowLink("File Vault", glyph: .fold("vault"), to: LabRoute.fileVault)
                RowLink("Undo history", glyph: .symbol("clock.arrow.circlepath"), trailing: "\(model.receipts.receipts.count)", to: LabRoute.history)
            }
            if let snapshot = model.snapshot { passport(snapshot) }
        }
        .refreshable { await model.runCheck() }
    }

    // MARK: Device check

    private var check: some View {
        VStack(alignment: .leading, spacing: 0) {
            let stacked = typeSize.isAccessibilitySize
            let line = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 14)) : AnyLayout(HStackLayout(spacing: 0))
            line {
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 8) {
                        Text("Device check").typeStyle(.headline).foregroundStyle(t.heroInk)
                        if demo { DemoStamp(onDark: true) }
                    }
                    checked.typeStyle(.note).foregroundStyle(t.heroInk2)
                }
                .fixedSize(horizontal: false, vertical: true)
                if !stacked { Spacer(minLength: 10) }
                Button(model.checking ? "Checking" : "Run check") { Task { await model.runCheck() } }
                    .buttonStyle(SmallButtonStyle(tone: .onHero)).disabled(model.checking)
                    .accessibilityLabel(model.checking ? "Checking" : "Run device check").accessibilityHint("Reads only. Changes nothing.")
            }
            .padding(16).frame(maxWidth: .infinity, alignment: .leading)
            if model.lastCheck != nil {
                ForEach(model.findings) { finding in
                    Rectangle().fill(t.heroLine).frame(height: 1).padding(.leading, 16)
                    if let id = finding.symptomID, finding.fix != nil {
                        NavigationLink(value: LabRoute.symptom(id)) { row(finding, opens: true) }.buttonStyle(HeroRowStyle())
                    } else {
                        row(finding, opens: false)
                    }
                }
                if model.findings.contains(where: { $0.setting != nil }) {
                    Text("These settings can explain what you see. Assay reads the settings, not your screen.").typeStyle(.note).foregroundStyle(t.heroInk2)
                        .fixedSize(horizontal: false, vertical: true).padding(.horizontal, 16).padding(.bottom, 16)
                }
                if model.findings.isEmpty {
                    Rectangle().fill(t.heroLine).frame(height: 1).padding(.leading, 16)
                    Label("Nothing found", systemImage: "checkmark").typeStyle(.body).foregroundStyle(t.heroInk).padding(16)
                }
            }
        }
        .featureSurface()
    }
    private var checked: Text {
        guard let date = model.lastCheck else { return Text("Reads only. Changes nothing.") }
        // Large text gives each sentence a line of its own, instead of one word left over.
        return typeSize.isAccessibilitySize ? Text("Checked at \(date, style: .time).\nReads only.") : Text("Checked at \(date, style: .time). Reads only.")
    }

    private func row(_ finding: Finding, opens: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 14) {
                PictureLine(spacing: 14) {
                    FindingPicture(finding)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(finding.title).typeStyle(.headline).foregroundStyle(t.heroInk)
                        Tag(style: finding.evidenceTag, colour: t.heroInk2)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                if opens { Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(t.heroInk2).accessibilityHidden(true) }
            }
            Group {
                if let setting = finding.setting { Text(setting).typeStyle(.monoSmall) } else { Text(finding.reason).typeStyle(.note) }
            }
            .foregroundStyle(t.heroInk2).fixedSize(horizontal: false, vertical: true)
        }
        .multilineTextAlignment(.leading)
        .padding(16).frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    /// Looks like the field it opens.
    private var describe: some View {
        NavigationLink(value: LabRoute.diagnose) {
            HStack(spacing: 10) {
                Image(systemName: "text.magnifyingglass").font(.body.weight(.medium)).accessibilityHidden(true)
                Text("Diagnose a problem").typeStyle(.body)
                Spacer(minLength: 0)
                Chevron()
            }
            .foregroundStyle(t.ink)
            .padding(.leading, 18).padding(.trailing, 16).frame(minHeight: 52)
            .background { t.pill.fill(t.card) }.overlay { t.pill.stroke(t.cardBorder, lineWidth: 1).allowsHitTesting(false) }
            .contentShape(Rectangle())
        }
        .buttonStyle(CardButtonStyle())
        .accessibilityHint("Describe it, or pick from a list of known problems.")
    }

    // MARK: Tools

    private var tools: some View {
        VStack(alignment: .leading, spacing: Metrics.gap) {
            SectionTitle("Look closer")
            let columns = Array(repeating: GridItem(.flexible(), spacing: Metrics.gap, alignment: .top), count: typeSize >= .xxLarge ? 1 : 2)
            LazyVGrid(columns: columns, spacing: Metrics.gap) {
                NavigationLink(value: LabRoute.bluetooth) { ArtTile("Bluetooth", detail: "What is nearby", art: .bluetooth, hue: .sky) }
                NavigationLink(value: LabRoute.network) { ArtTile("Local network", detail: "What it announces", art: .network, hue: .mint) }
            }
            .buttonStyle(CardButtonStyle())
            Slab {
                RowLink("Clock & Lock Screen", glyph: .symbol("clock"), to: LabRoute.displayCheck)
                RowLink("Test bench", glyph: .symbol("checklist"), to: LabRoute.bench)
                RowLink("Read a crash report", glyph: .symbol("doc.text"), to: LabRoute.crashReview)
                RowLink("Analyse with Minis", glyph: .symbol("doc.text.magnifyingglass"), to: LabRoute.minis)
            }
        }
    }

    private func passport(_ snapshot: DeviceSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Slab("Device passport", demo: snapshot.isDemo) {
                ForEach(snapshot.facts) { ValueRow($0.label, $0.value, evidence: $0.evidence) }
            }
            EvidenceKey(facts: snapshot.facts)
            NoteText("Observed values come from the selected device. Unknown means the value isn’t available.")
        }
    }
}

/// Press feedback for a row on the featured card.
struct HeroRowStyle: ButtonStyle {
    @Environment(\.theme) private var t
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.background(t.heroInk.opacity(configuration.isPressed ? 0.09 : 0)).contentShape(Rectangle())
    }
}

private extension Finding {
    /// The one setting that was read for this, as "Name = value". Findings about the phone itself have none.
    var setting: String? {
        guard symptomID != nil, let fact = evidence.first, let key = fact.label.components(separatedBy: " › ").last else { return nil }
        return "\(key) = \(fact.value)"
    }
}
