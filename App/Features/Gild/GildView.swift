import SwiftUI

enum GildRoute: Hashable { case tweak(String), preset(String) }

/// The catalogue. Every setting is a picture of what it does to the screen, and the picture changes with its switch.
struct GildView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var t
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver

    private var demo: Bool { model.engine.mode == .demo }
    private var system: String { model.snapshot?.osVersion ?? "0" }

    var body: some View {
        @Bindable var ts = model.tweaks
        let list = ts.filtered(osVersion: system)
        Page("Gild", second: second, hue: .lilac, art: .gild) {
            VStack(alignment: .leading, spacing: Metrics.gap) {
                SearchField("Search settings", text: $ts.search)
                ChipRow {
                    chip("All", nil)
                    ForEach(Tweak.Category.allCases) { chip($0.rawValue, $0) }
                }
                rule
            }
            if ts.search.isEmpty, ts.category == nil { presets }
            if list.isEmpty { nothing } else {
                ForEach(Tier.allCases, id: \.self) { tier in
                    let group = list.filter { $0.tier == tier }
                    if !group.isEmpty { section(tier, group) }
                }
            }
        }
        .reviewBar()
        .task { await model.tweaks.load(engine: model.engine) }
    }

    private var second: String {
        let all = TweakCatalog.all.count, on = TweakCatalog.all.filter { model.tweaks.isOn($0) }.count
        guard model.engine.canRead else { return "\(all) settings. None can be read." }
        guard model.tweaks.loaded else { return "\(all) settings." }
        return demo ? "\(on) of \(all) settings are on, on the sample device." : "\(on) of \(all) settings are on."
    }

    /// What a switch does here, and what Assay can't know.
    private var rule: some View {
        let line = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 8))
        return line {
            if demo { DemoStamp() }
            NoteText(model.engine.canRead
                ? "Checked for iOS \(system). Switches stage a change. Nothing is applied until you review."
                : "iOS doesn’t let apps read these settings, so Assay doesn’t know which are on. You can still stage changes and review them.")
        }
    }

    private func chip(_ title: String, _ category: Tweak.Category?) -> some View {
        Button(title) { Haptics.selection(); withAnimation(Motion.settle) { model.tweaks.category = category } }
            .buttonStyle(ChipStyle(selected: model.tweaks.category == category))
    }

    // MARK: Presets

    private var presets: some View {
        VStack(alignment: .leading, spacing: 10) {
            let line = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(alignment: .firstTextBaseline))
            line {
                SectionTitle("Presets")
                if !typeSize.isAccessibilitySize { Spacer() }
                NavigationLink("Import or export", value: StudioRoute.presetFiles).buttonStyle(SmallButtonStyle())
            }
            ScrollView(.horizontal) {
                HStack(spacing: Metrics.gap) {
                    ForEach(Preset.all) { preset in
                        NavigationLink(value: StudioRoute.gild(.preset(preset.id))) { card(preset) }.buttonStyle(CardButtonStyle())
                    }
                }
                .padding(.horizontal, Metrics.margin)
            }
            .scrollIndicators(.hidden).padding(.horizontal, -Metrics.margin)
        }
    }

    private func card(_ preset: Preset) -> some View {
        HStack(spacing: 14) {
            PictureHand(tweaks: preset.tweaks)
            VStack(alignment: .leading, spacing: 2) {
                Text(preset.title).typeStyle(.headline).foregroundStyle(t.ink)
                Tag(style: preset.tier.tag, text: "\(preset.tweaks.count.of("setting")), \(preset.tier.title.lowercased())", colour: t.ink2)
            }
            .fixedSize()
        }
        .padding(12).padding(.trailing, 8).slabSurface()
        .accessibilityElement(children: .combine)
    }

    // MARK: Settings

    private func section(_ tier: Tier, _ tweaks: [Tweak]) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 9) { RiskMark(tier, base: 17); SectionTitle(tier.title) }
                NoteText(tier.explanation(applies: model.engine.canWritePreferences))
            }
            let columns = typeSize >= .xxLarge ? 1 : 2
            let rows = ForEach(Array(stride(from: 0, to: tweaks.count, by: columns)), id: \.self) { start in
                // Tiles side by side are as tall as the taller of the two.
                HStack(alignment: .top, spacing: Metrics.gap) {
                    ForEach(tweaks[start..<min(start + columns, tweaks.count)]) { SettingTile(tweak: $0) }
                    if columns == 2, start + 1 == tweaks.count { Color.clear.frame(maxWidth: .infinity, maxHeight: 0) }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            // The longest page there is. Rows are built as they come near, so it opens as quickly as the others. VoiceOver goes from one to the next, so for VoiceOver they are all there.
            if voiceOver { VStack(spacing: Metrics.gap) { rows } } else { LazyVStack(spacing: Metrics.gap) { rows } }
        }
    }

    private var nothing: some View {
        let ts = model.tweaks
        let elsewhere = ts.category == nil ? 0 : TweakCatalog.all.filter(ts.matches).count
        return EmptyPlate("No match.", detail: elsewhere == 0 ? "No setting has “\(ts.search)” in its name, description or key."
                          : "Nothing under \(ts.category?.rawValue ?? "All") matches “\(ts.search)”, but \(elsewhere) in the whole catalogue \(elsewhere == 1 ? "does" : "do").") {
            if elsewhere > 0 { Button("Search everything") { withAnimation(Motion.settle) { ts.category = nil } }.buttonStyle(SmallButtonStyle()) }
        }
    }
}

/// The first few settings of a preset, held like a hand of cards.
struct PictureHand: View {
    @Environment(\.theme) private var t
    let tweaks: [Tweak]
    var body: some View {
        HStack(spacing: -46) {
            ForEach(Array(tweaks.prefix(3).enumerated()), id: \.element.id) { index, tweak in
                SettingPicture(tweak, on: true, value: tweak.onValue)
                    .padding(2).background(t.card, in: RoundedRectangle(cornerRadius: 13 * t.picture(tweak.tier).corner, style: .continuous))
                    .zIndex(Double(index))
            }
        }
    }
}

/// One setting: its picture and name open it, its switch stages a change. A staged tile turns to the colour of unfinished work.
struct SettingTile: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var t
    let tweak: Tweak

    private var ts: TweakState { model.tweaks }
    private var staged: Bool { ts.staged[tweak.id] != nil }
    private var support: Tweak.Availability { tweak.availability(osVersion: model.snapshot?.osVersion ?? "0") }
    private var ink: Color { staged ? t.accentInk : t.ink }
    private var ink2: Color { staged ? t.accentInk.opacity(0.8) : t.ink2 }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            NavigationLink(value: StudioRoute.gild(.tweak(tweak.id))) {
                VStack(alignment: .leading, spacing: 10) {
                    SettingPicture(tweak, on: ts.effectiveOn(tweak), value: ts.effectiveValue(tweak), read: known, scale: nil)
                        .opacity(support.isSupported ? 1 : 0.45)
                    Text(tweak.title).typeStyle(.sub).fontWeight(.semibold).foregroundStyle(ink)
                        .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    // Without a switch of its own the whole tile opens the setting, its arrow included.
                    if !tweak.isToggle { Spacer(minLength: 0); foot }
                }
                .frame(maxWidth: .infinity, maxHeight: tweak.isToggle ? nil : .infinity, alignment: .topLeading).contentShape(Rectangle())
            }
            .buttonStyle(CardButtonStyle())
            if tweak.isToggle { Spacer(minLength: 0); foot }
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .modifier(StagedSurface(staged: staged))
        .animation(Motion.settle, value: ts.staged[tweak.id])
    }

    private var foot: some View {
        HStack(spacing: 6) {
            Text(state).typeStyle(.note).fontWeight(staged ? .semibold : nil).foregroundStyle(ink2)
                .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true).contentTransition(.opacity)
            Spacer(minLength: 0)
            if tweak.isToggle { SettingSwitch(tweak: tweak).disabled(!support.isSupported) } else { Chevron() }
        }
        .frame(minHeight: 32)
    }

    /// True once the value is staged, or was read, or is about to be.
    private var known: Bool { staged || model.engine.canRead }
    private var state: String {
        if let reason = support.reason { return reason }
        if staged { return tweak.isToggle ? (ts.effectiveOn(tweak) ? "Staged on" : "Staged off") : "Staged: \(tweak.words(ts.effectiveValue(tweak)))" }
        if !model.engine.canRead { return "Not read" }
        return ts.loaded ? tweak.words(ts.current[tweak.id]) : ""
    }
}

/// Paper, then butter once it is staged. One view for both, so the switch inside finishes its own slide.
private struct StagedSurface: ViewModifier {
    @Environment(\.theme) private var t
    let staged: Bool
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: t.listCorner, style: .continuous)
        content
            .background { ZStack { t.card; Rectangle().fill(t.accent).opacity(staged ? 1 : 0) } }
            .clipShape(shape)
            .overlay { shape.strokeBorder(staged ? t.accentEdge : t.cardBorder, lineWidth: 1).allowsHitTesting(false) }
            .background { if t.id == .pinstripe { shape.fill(.white.opacity(0.8)).offset(y: 1) } }
    }
}

/// A switch always claims a position. Where nothing could be read, this is a menu that names what it will do instead.
struct SettingSwitch: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var t
    let tweak: Tweak

    var body: some View {
        let ts = model.tweaks, staged = ts.staged[tweak.id] != nil
        if model.engine.canRead {
            Toggle(tweak.title, isOn: Binding(get: { ts.effectiveOn(tweak) }, set: { ts.toggle(tweak, on: $0); Haptics.selection() })).bareSwitch()
        } else {
            Menu {
                Button("Turn on") { ts.toggle(tweak, on: true) }
                Button("Turn off") { ts.toggle(tweak, on: false) }
                if staged { Button("Leave as it is") { ts.staged.removeValue(forKey: tweak.id) } }
            } label: {
                HStack(spacing: 5) {
                    Text(staged ? "Change" : "Set").typeStyle(.sub).fontWeight(.semibold)
                    Image(systemName: "chevron.up.chevron.down").font(.caption2.weight(.semibold)).accessibilityHidden(true)
                }
                // One short word: whatever stands beside it makes room.
                .fixedSize()
                .foregroundStyle(staged ? t.accentInk : t.ink)
                .padding(.horizontal, 12).frame(minHeight: 32)
                .background { t.pill.fill((staged ? t.accentInk : t.ink).opacity(0.1)) }
                .overlay { t.pill.stroke(staged && t.clear ? t.accentEdge : t.edge(0), lineWidth: 1) }
                .padding(.vertical, 6).contentShape(Rectangle()).padding(.vertical, -6)
            }
            .accessibilityLabel("Set \(tweak.title)")
        }
    }
}

extension Tweak {
    /// A value the way this setting would say it. Nil means the key isn't there.
    func words(_ value: PlistValue?) -> String {
        guard let value else { return isToggle ? "Off" : "Not set" }
        switch (kind, value) {
        case (.toggle, _): return "On"
        case (.number(_, _, _, let unit), .int(let n)): return "\(n) \(unit)"
        case (_, .string(let text)): return text.isEmpty ? "Empty" : "“\(text)”"
        default: return value.display
        }
    }
}

// MARK: - Staged changes

/// Stays above the tab bar while anything is staged. Nothing has been applied yet, and it says how risky the riskiest change is.
struct ReviewBar: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var t
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var asking = false

    var body: some View {
        let ts = model.tweaks, shape = RoundedRectangle(cornerRadius: min(t.cardRadius, 26), style: .continuous)
        let line = typeSize >= .xxLarge ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12)) : AnyLayout(HStackLayout(spacing: 6))
        line {
            VStack(alignment: .leading, spacing: 1) {
                Text("\(ts.stagedCount) staged").typeStyle(.headline).foregroundStyle(t.heroInk).monospacedDigit()
                // Without the first word if they don't fit on one line.
                ViewThatFits(in: .horizontal) {
                    Tag(style: ts.stagedTier.tag, text: "Highest: \(ts.stagedTier.title)", colour: t.heroInk2)
                    Tag(style: ts.stagedTier.tag, text: ts.stagedTier.title, colour: t.heroInk2)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine).accessibilityLabel("\(ts.stagedCount.of("change")) staged. Highest risk: \(ts.stagedTier.title)")
            if typeSize < .xxLarge { Spacer(minLength: 0) }
            // The buttons keep their words whole. The line beside them wraps instead.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 4) { discardButton; reviewButton }
                VStack(alignment: .leading, spacing: 4) { reviewButton; discardButton }
            }
            .layoutPriority(1)
        }
        .padding(.leading, 18).padding(.trailing, 14).padding(.vertical, 11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { shape.fill(t.hero) }.overlay { shape.strokeBorder(t.heroEdge, lineWidth: 1).allowsHitTesting(false) }
        .previewAsk($asking)
    }
    private var discardButton: some View {
        Button("Discard") { if model.tweaks.stagedCount > 1 { asking = true } else { discard() } }
            .buttonStyle(CardButtonStyle()).typeStyle(.sub).foregroundStyle(t.heroInk)
            .padding(.horizontal, 10).frame(minHeight: 44).contentShape(Rectangle())
            .confirmationDialog("Discard \(model.tweaks.stagedCount) staged changes?", isPresented: $asking, titleVisibility: .visible) {
                Button("Discard changes", role: .destructive, action: discard)
            } message: { Text("Nothing has been applied, so nothing needs undoing.") }
    }
    private var reviewButton: some View {
        Button("Review") { model.activePlan = model.tweaks.plan() }.buttonStyle(SmallButtonStyle(tone: .onHero))
    }
    private func discard() { withAnimation(Motion.settle) { model.tweaks.discard() } }
}

private struct ReviewBarInset: ViewModifier {
    @Environment(AppModel.self) private var model
    let allowed: Bool
    func body(content: Content) -> some View {
        let shown = allowed && model.tweaks.stagedCount > 0
        content.safeAreaInset(edge: .bottom, spacing: 0) {
            if shown { PinnedBar { ReviewBar() }.transition(.move(edge: .bottom).combined(with: .opacity)) }
        }
        .animation(Motion.settle, value: shown)
    }
}
extension View { func reviewBar(when allowed: Bool = true) -> some View { modifier(ReviewBarInset(allowed: allowed)) } }
