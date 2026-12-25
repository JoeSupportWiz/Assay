import SwiftUI

/// One setting: what it does now, what it will do once reviewed, and how to get back.
struct TweakDetailView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var t
    let id: String

    private var ts: TweakState { model.tweaks }
    private var demo: Bool { model.engine.mode == .demo }
    private var applies: Bool { model.engine.canWritePreferences }

    var body: some View {
        if let tweak = TweakCatalog.tweak(id) {
            let support = tweak.availability(osVersion: model.snapshot?.osVersion ?? "0")
            Page("Setting", heading: false) {
                VStack(alignment: .leading, spacing: 18) {
                    pictures(tweak)
                    VStack(alignment: .leading, spacing: 6) {
                        PageHeading(tweak.title, role: .title)
                        Text(tweak.detail).typeStyle(.body).foregroundStyle(t.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                }
                Slab(note: support.reason ?? (applies ? "This stages a change. You’ll review it before anything is applied." : "This stages a change to preview. Nothing is applied.")) {
                    now(tweak)
                    control(tweak).disabled(!support.isSupported)
                }
                if let symptom = Knowledge.symptoms.first(where: { $0.id == tweak.symptomID }) { cause(symptom) }
                Slab("Risk and recovery") {
                    fact(tweak.tier.title, tweak.tier.explanation(applies: applies), mark: RiskMark(tweak.tier, base: 13))
                    fact("If it goes wrong", tweak.recovery)
                    if applies { fact("Checked by", tweak.verification) }
                    if tweak.respring { fact("Restart", "Restarts SpringBoard, the part of iOS that draws the Home Screen.") }
                    ValueRow("Works on", range(tweak))
                }
                if model.expertMode {
                    Slab("Expert") {
                        ValueRow("Domain", tweak.target.domain, mono: true)
                        ValueRow("Key", tweak.target.key, mono: true)
                    }
                }
            }
            .animation(Motion.settle, value: ts.staged[tweak.id])
            .reviewBar()
            .task {
                if !ts.loaded { await ts.load(engine: model.engine) }
                if AssayPreviewArguments.state("setting-staged") { ts.stage(tweak, value: ts.isOn(tweak) ? nil : tweak.onValue) }
            }
        } else {
            Page("Setting", heading: false) { EmptyPlate("Not in the catalogue.", detail: "This version of Assay doesn’t know that setting.") }
        }
    }

    // MARK: Pictures

    @ViewBuilder private func pictures(_ tweak: Tweak) -> some View {
        let read = model.engine.canRead, staged = ts.staged[tweak.id] != nil
        if staged {
            HStack(alignment: .top, spacing: 10) {
                picture(tweak, on: ts.isOn(tweak), value: ts.current[tweak.id], read: read, caption: "Now")
                Image(systemName: "arrow.right").font(.body.weight(.semibold)).foregroundStyle(t.ink2).frame(maxHeight: .infinity).padding(.bottom, 24).accessibilityLabel("becomes")
                picture(tweak, on: ts.effectiveOn(tweak), value: ts.effectiveValue(tweak), read: true, caption: "Once applied")
            }
            .fixedSize(horizontal: false, vertical: true)
        } else {
            SettingPicture(tweak, on: ts.isOn(tweak), value: ts.current[tweak.id], read: read, scale: 2.3).padding(read ? 0 : 3)
        }
    }
    private func picture(_ tweak: Tweak, on: Bool, value: PlistValue?, read: Bool, caption: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            SettingPicture(tweak, on: on, value: value, read: read, scale: nil)
            Text(caption).typeStyle(.sub).foregroundStyle(t.ink2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Setting

    @ViewBuilder private func now(_ tweak: Tweak) -> some View {
        let place = demo ? "Sample device" : "This iPhone"
        if !model.engine.canRead {
            ValueRow(place, "Can’t be read", evidence: .unknown)
        } else if ts.loaded {
            HStack(spacing: 8) {
                ValueRow(place, tweak.words(ts.current[tweak.id]), evidence: .observed)
                if demo { DemoStamp() }
            }
        } else {
            WorkingRow("Reading the setting")
        }
    }

    @ViewBuilder private func control(_ tweak: Tweak) -> some View {
        switch tweak.kind {
        case .toggle:
            onOff(tweak)
        case .number(let low, let high, let step, let unit):
            onOff(tweak)
            if ts.effectiveOn(tweak) {
                let n = number(ts.effectiveValue(tweak)) ?? low
                Stepper(value: Binding(get: { n }, set: { ts.stage(tweak, value: .int(Int($0))) }), in: low...high, step: step) {
                    Text("\(Int(n)) \(unit)").typeStyle(.body).foregroundStyle(t.ink).monospacedDigit().contentTransition(.numericText())
                }
                .accessibilityLabel(tweak.title).accessibilityValue("\(Int(n)) \(unit)")
            }
        case .text(let placeholder):
            FieldRow("Text", hint: "Leave it empty to remove the message.") {
                TextField(tweak.title, text: Binding(get: { text(ts.effectiveValue(tweak)) }, set: { ts.stage(tweak, value: $0.isEmpty ? nil : .string($0)) }),
                          prompt: Text(placeholder).foregroundStyle(t.ink2))
            }
        }
    }

    /// Where nothing could be read there is no position to show, so the two directions are offered by name.
    @ViewBuilder private func onOff(_ tweak: Tweak) -> some View {
        if model.engine.canRead {
            Toggle(isOn: Binding(get: { ts.effectiveOn(tweak) }, set: { ts.toggle(tweak, on: $0); Haptics.selection() })) {
                Text((ts.effectiveOn(tweak) ? "On" : "Off") + (ts.staged[tweak.id] == nil ? "" : " once applied")).accessibilityLabel(tweak.title)
            }
        } else {
            let staged = ts.staged[tweak.id] != nil, on = ts.effectiveOn(tweak)
            ChoiceRow("Leave it as it is", selected: !staged) { ts.staged.removeValue(forKey: tweak.id); Haptics.selection() }
            ChoiceRow("Turn it on", selected: staged && on) { if !on { ts.toggle(tweak, on: true) }; Haptics.selection() }
            ChoiceRow("Turn it off", detail: "Removes the key, so iOS uses its default", selected: staged && !on) { ts.toggle(tweak, on: false); Haptics.selection() }
        }
    }

    private func number(_ value: PlistValue?) -> Double? {
        switch value { case .int(let n)?: Double(n); case .double(let d)?: d; default: nil }
    }
    private func text(_ value: PlistValue?) -> String { if case .string(let s)? = value { s } else { "" } }

    // MARK: Facts

    private func cause(_ symptom: Symptom) -> some View {
        Slab("Can cause") {
            Button { model.selectedTab = .lab; model.labPath = [.diagnose, .symptom(symptom.id)] } label: {
                HStack(spacing: 14) {
                    SymptomPicture(symptom)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(symptom.title).typeStyle(.body)
                        Text("Opens in Lab").typeStyle(.sub).foregroundStyle(t.ink2)
                    }
                    .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    Chevron(symbol: "arrow.up.forward")
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func fact(_ title: String, _ detail: String, mark: RiskMark? = nil) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 7) { mark; Text(title).typeStyle(.body).foregroundStyle(t.ink) }
            Text(detail).typeStyle(.sub).foregroundStyle(t.ink2)
        }
        .fixedSize(horizontal: false, vertical: true).accessibilityElement(children: .combine)
    }

    private func range(_ tweak: Tweak) -> String {
        switch (tweak.minOS, tweak.maxOS) {
        case (nil, nil): "Any supported iOS"
        case (let low?, nil): "iOS \(low) or later"
        case (nil, let high?): "Up to iOS \(high)"
        case (let low?, let high?): "iOS \(low) to \(high)"
        }
    }
}

/// A preset is a hand of settings. This says what each one would become, and stages only those that aren't there yet.
struct PresetView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var t
    let id: String

    private var ts: TweakState { model.tweaks }

    var body: some View {
        if let preset = Preset.all.first(where: { $0.id == id }) {
            let left = preset.tweaks.filter { ts.effectiveValue($0) != $0.onValue }.count
            let staged = preset.tweaks.filter { ts.staged[$0.id] != nil && ts.effectiveValue($0) == $0.onValue }.count
            Page(preset.title, second: left > 0 ? (staged > 0 ? "\(staged) of \(preset.tweaks.count) staged." : "Not staged.") : staged > 0 ? "Staged for review." : "Already set.") {
                VStack(alignment: .leading, spacing: 14) {
                    Text(preset.detail).typeStyle(.body).foregroundStyle(t.ink).fixedSize(horizontal: false, vertical: true)
                    Slab(note: "Staging changes nothing on the device. You review everything first.") {
                        ForEach(preset.tweaks) { row($0) }
                    }
                }
                HStack(spacing: 8) {
                    if model.engine.mode == .demo { DemoStamp() }
                    Tag(style: preset.tier.tag, text: "Highest risk: \(preset.tier.title)")
                }
            }
            .animation(Motion.settle, value: left)
            // One bar at a time: stage first, then review.
            .pinned(when: left > 0) { Button("Stage \(left.of("setting"))") { stage(preset, left) }.buttonStyle(PrimaryButtonStyle()) }
            .reviewBar(when: left == 0)
            .task { if !ts.loaded { await ts.load(engine: model.engine) } }
        } else {
            Page("Preset", heading: false) { EmptyPlate("Preset not found.", detail: "This version of Assay doesn’t have it.") }
        }
    }

    private func row(_ tweak: Tweak) -> some View {
        NavigationLink(value: StudioRoute.gild(.tweak(tweak.id))) {
            HStack(spacing: 14) {
                SettingPicture(tweak, on: true, value: tweak.onValue)
                VStack(alignment: .leading, spacing: 2) {
                    Text(tweak.title).typeStyle(.body)
                    Text(state(tweak)).typeStyle(.sub).foregroundStyle(t.ink2)
                }
                .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Chevron()
            }
            .accessibilityElement(children: .combine)
        }
        .hairline(from: Metrics.rowH + TweakPicture.size.width + 14)
    }
    private func state(_ tweak: Tweak) -> String {
        let target = tweak.words(tweak.onValue)
        if ts.staged[tweak.id] != nil, ts.effectiveValue(tweak) == tweak.onValue { return "Staged: \(target)" }
        guard model.engine.canRead else { return "Unknown now, sets \(target)" }
        let now = ts.current[tweak.id]
        return now == tweak.onValue ? "Already \(target.lowercased())" : "\(tweak.words(now)) now, sets \(target)"
    }

    private func stage(_ preset: Preset, _ left: Int) {
        ts.apply(preset: preset)
        Haptics.selection()
        model.show(Toast(kind: .info, title: "\(left) staged", subtitle: model.engine.canWritePreferences ? "Review to apply." : "Review to see what would change.", symbol: "checklist"))
    }
}

