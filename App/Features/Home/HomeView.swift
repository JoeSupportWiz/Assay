import SwiftUI

struct HomeView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var t
    @Environment(\.dynamicTypeSize) private var typeSize

    private var demo: Bool { model.engine.mode == .demo }
    /// Everything the last check turned up, except the standing limits of this build. Those are explained in Lab.
    private var findings: [Finding] { model.findings.filter { $0.id != "prefs-unreadable" } }
    private func go(_ route: LabRoute) { model.selectedTab = .lab; model.labPath = [route] }
    private func open(_ module: StudioModule) { model.selectedTab = .studio; model.studioPath = [.module(module)] }

    var body: some View {
        Page("Assay", root: true, heading: false) {
            VStack(alignment: .leading, spacing: 14) {
                masthead
                PageHeading(model.userName.isEmpty ? "Your workbench." : "Hey \(model.userName),", second: "What are we making?")
            }
            VStack(spacing: Metrics.gap) {
                check
                if let finding = findings.first { attention(finding) }
                carryOn
            }
            VStack(alignment: .leading, spacing: Metrics.gap) {
                HStack(alignment: .firstTextBaseline) {
                    SectionTitle("Studio")
                    Spacer()
                    Button("See all") { model.selectedTab = .studio; model.studioPath = [] }.buttonStyle(SmallButtonStyle())
                        .accessibilityLabel("See all of Studio")
                }
                let columns = Array(repeating: GridItem(.flexible(), spacing: Metrics.gap, alignment: .top), count: typeSize >= .xxLarge ? 1 : 2)
                LazyVGrid(columns: columns, spacing: Metrics.gap) {
                    ForEach([StudioModule.canvas, .gild], id: \.self) { module in
                        Button { open(module) } label: { StudioTile(module) }.buttonStyle(CardButtonStyle())
                    }
                }
            }
            Slab {
                Button { go(.diagnose) } label: { RowLabel("Diagnose a problem", glyph: .symbol("text.magnifyingglass"), accessory: .chevron) }.hairline(from: Metrics.glyphInset)
                Button { go(.history) } label: { RowLabel("Undo history", glyph: .symbol("clock.arrow.circlepath"), value: "\(model.receipts.receipts.count)", accessory: .chevron) }
            }
        }
        .task { if model.lastCheck == nil { await model.runCheck() } }
        .refreshable { await model.runCheck() }
    }

    // MARK: Masthead

    private var masthead: some View {
        let stacked = typeSize.isAccessibilitySize
        let row = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
        return row {
            if !t.isHomage {
                HStack(spacing: 8) {
                    FoldMark().fill(t.ink).frame(width: 17, height: 24)
                    Text("Assay").typeStyle(.headline)
                }
            }
            if !stacked { Spacer(minLength: 8) }
            HStack(spacing: 8) {
                if demo { DemoStamp() }
                Text(device).typeStyle(.sub).foregroundStyle(t.ink2).multilineTextAlignment(stacked ? .leading : .trailing)
            }
        }
        .foregroundStyle(t.ink)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(demo ? "Assay. Demo, sample device" : "Assay. \(device)")
    }

    private var device: String {
        let system = model.snapshot.map { "iOS \($0.osVersion)" }
        switch model.engine.mode {
        case .demo: return "Sample device"
        case .mac: return ["Mac companion", system].compactMap { $0 }.joined(separator: " · ")
        case .iphone: return ["This iPhone", system].compactMap { $0 }.joined(separator: " · ")
        }
    }

    // MARK: Device check

    private var check: some View {
        VStack(alignment: .leading, spacing: 6) {
            DeviceFigure(facts: model.snapshot?.facts ?? [], open: model.lastCheck != nil && !model.checking)
                .padding(.leading, typeSize >= .xxLarge ? 14 : 6)
            HStack(alignment: .center, spacing: 0) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(summary).typeStyle(.headline).foregroundStyle(t.heroInk)
                    checked.typeStyle(.note).foregroundStyle(t.heroInk2)
                }
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
                Spacer(minLength: 10)
                Button(model.checking ? "Checking" : "Run check") { Task { await model.runCheck() } }
                    .buttonStyle(SmallButtonStyle(tone: .onHero)).disabled(model.checking)
                    .accessibilityHint("Reads only. Changes nothing.")
            }
            .padding(.leading, 14)
        }
        .padding(.leading, 6).padding(.trailing, 12).padding(.top, 14).padding(.bottom, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .featureSurface()
    }

    /// Stays as it is while a check runs, so nothing below jumps. The button says that one is running.
    private var summary: String {
        guard model.lastCheck != nil, let facts = model.snapshot?.facts else { return "Not checked yet" }
        return demo ? "Sample device check" : DeviceSnapshot.tally(facts)
    }
    private var checked: Text {
        guard let date = model.lastCheck else { return Text("Reads only. Changes nothing.") }
        return Text("Checked at \(date, style: .time)")
    }

    private func attention(_ finding: Finding) -> some View {
        Button {
            if let id = finding.symptomID { model.selectedTab = .lab; model.labPath = [.diagnose, .symptom(id)] }
            else { model.selectedTab = .lab; model.labPath = [] }
        } label: {
            HStack(spacing: 14) {
                PictureLine(spacing: 14) {
                    FindingPicture(finding)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(finding.title).typeStyle(.headline).foregroundStyle(t.ink)
                        Text(context).typeStyle(.sub).foregroundStyle(t.ink2)
                    }
                    .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Chevron()
            }
            .padding(12).padding(.trailing, 4).slabSurface()
            .accessibilityElement(children: .combine)
        }
        .buttonStyle(CardButtonStyle())
    }
    private var context: String {
        let more = findings.count - 1, kind = demo ? "Sample finding" : "From the last check"
        return more > 0 ? "\(kind), \(more) more" : kind
    }

    /// File Vault works on the sample device. A real iPhone is offered the backup that covers everything.
    private var carryOn: some View {
        Button { go(demo ? .fileVault : .usbHandoff) } label: {
            HStack(spacing: 14) {
                GlyphView(.fold("vault"))
                VStack(alignment: .leading, spacing: 1) {
                    Text(demo ? "File Vault" : "USB backup").typeStyle(.headline)
                    Text(demo ? "Save a file checkpoint" : "With your Mac").typeStyle(.sub).opacity(0.8)
                }
                .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).accessibilityHidden(true)
            }
            .foregroundStyle(t.accentInk)
            .padding(.leading, 18).padding(.trailing, 16).padding(.vertical, 13)
            .accentSurface()
            .accessibilityElement(children: .combine)
        }
        .buttonStyle(CardButtonStyle())
    }
}

extension DeviceSnapshot {
    /// "8 observed, 1 unknown"
    static func tally(_ facts: [Fact]) -> String {
        var observed = 0, inferred = 0, unknown = 0
        for fact in facts { switch fact.evidence { case .observed: observed += 1; case .inferred: inferred += 1; case .unknown: unknown += 1 } }
        return [(observed, "observed"), (inferred, "inferred"), (unknown, "unknown")].filter { $0.0 > 0 }.map { "\($0.0) \($0.1)" }.joined(separator: ", ")
    }
}
