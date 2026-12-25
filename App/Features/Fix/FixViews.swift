import SwiftUI

// MARK: - Diagnose

struct DiagnoseView: View {
    @Environment(\.theme) private var t
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var text = ""
    @State private var pending: AIPendingSend?
    @State private var requesting = false
    @State private var advice: AIDiagnosisResult?
    @State private var requestError: String?
    @FocusState private var focused: Bool

    private var ai: AIService { AIService.shared }
    private var destination: AIResolved { ai.settings.resolve(task: .diagnose) }
    private var prompt: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var busy: Bool { pending != nil || requesting }
    /// Matching needs two characters, so one letter is not yet a miss.
    private var searching: Bool { prompt.count >= 2 }

    var body: some View {
        let found = Array(Knowledge.match(text).map(\.0).prefix(4))
        let others = Knowledge.symptoms.filter { !found.contains($0) }
        Page("Diagnose", second: "Describe it, or pick one.") {
            VStack(alignment: .leading, spacing: 9) {
                field
                NoteText("Catalogue matching stays on your phone. Asking for a second opinion is optional.")
            }
            if searching {
                if found.isEmpty {
                    Slab { Notice(.info, "No match", detail: "Nothing in the catalogue matches that. Try different words, or pick from the list below.") }
                } else {
                    Slab(found.count == 1 ? "Best match" : "Best matches") { ForEach(found) { row($0) } }
                }
            }
            if !prompt.isEmpty { secondOpinion }
            if !others.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    SectionTitle(searching && !found.isEmpty ? "Other problems" : "Common problems")
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Metrics.gap, alignment: .top), count: typeSize.isAccessibilitySize ? 1 : 2), spacing: Metrics.gap) {
                        ForEach(others) { card($0) }
                    }
                }
            }
        }
        .onChange(of: text) { old, new in
            // The Search key ends typing instead of adding a line.
            if new.count == old.count + 1, new.hasSuffix("\n") { text = old; focused = false; return }
            advice = nil; requestError = nil
        }
        // Back from AI settings, the reason may be gone.
        .onChange(of: ai.whoAnswers) { requestError = nil }
        .task { if let typed = AssayPreviewArguments.value("-typed") { text = typed } }
        .sheet(item: $pending) { preview in
            AIConsentSheet(pending: preview, onConfirm: { confirm(preview) }, onCancel: { pending = nil }).environment(\.theme, t)
        }
    }

    private var field: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("What’s happening?").typeStyle(.note).foregroundStyle(t.ink2).accessibilityHidden(true)
            TextField("What’s happening?", text: $text, prompt: Text("Clock stuck at 9:41").foregroundStyle(t.ink2), axis: .vertical)
                .typeStyle(.body).foregroundStyle(t.ink)
                .focused($focused).submitLabel(.search).disabled(busy)
        }
        .padding(.horizontal, 16).padding(.vertical, 12).frame(minHeight: 72, alignment: .topLeading)
        .frame(maxWidth: .infinity, alignment: .leading)
        .slabSurface()
        .overlay {
            RoundedRectangle(cornerRadius: t.listCorner, style: .continuous).strokeBorder(focused ? t.focusEdge : .clear, lineWidth: 1).allowsHitTesting(false)
        }
        .contentShape(Rectangle()).onTapGesture { focused = true }
    }

    /// What it looks like, then its name. People recognise the picture before they have read the words.
    private func card(_ s: Symptom) -> some View {
        NavigationLink(value: LabRoute.symptom(s.id)) {
            VStack(alignment: .leading, spacing: 10) {
                SymptomPicture(s, scale: nil)
                Text(s.title).typeStyle(.sub).fontWeight(.semibold).foregroundStyle(t.ink).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
            }
            .padding(12).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).slabSurface()
        }
        .buttonStyle(CardButtonStyle())
        .accessibilityElement(children: .ignore).accessibilityLabel(s.title).accessibilityValue(s.detail).accessibilityAddTraits(.isButton)
    }

    private func row(_ s: Symptom) -> some View {
        NavigationLink(value: LabRoute.symptom(s.id)) {
            HStack(spacing: 14) {
                PictureLine(spacing: 14) {
                    SymptomPicture(s)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(s.title).typeStyle(.body)
                        Text(s.detail).typeStyle(.sub).foregroundStyle(t.ink2)
                    }
                    .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Chevron()
            }
            .accessibilityElement(children: .combine)
        }
        .hairline(from: Metrics.rowH + TweakPicture.size.width + 14)
    }

    // MARK: Second opinion

    /// Above the line: what would be sent, and where. Below it, on its own paper: what came back.
    private var secondOpinion: some View {
        let state = ai.state(of: destination.provider)
        return Slab("Second opinion", note: "Advice only. This does not read or change device settings.", demo: ai.demoMode) {
            VStack(alignment: .leading, spacing: 3) {
                if ai.demoMode {
                    Text("Demo uses local keywords. No model is contacted.").typeStyle(.body).foregroundStyle(t.ink)
                } else {
                    Text(state.standing == .needsKey ? "\(destination.provider.displayName) needs a key" : destination.provider.displayName).typeStyle(.body).foregroundStyle(t.ink)
                    if let reason = state.reason { Text(reason + ".").typeStyle(.sub).foregroundStyle(t.ink2) }
                    if !destination.model.isEmpty { Text(destination.model).typeStyle(.sub).foregroundStyle(t.ink2) }
                    if let label = state.place { Label(label.title, systemImage: label.symbol).typeStyle(.sub).foregroundStyle(t.ink2) }
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            if requesting {
                WorkingRow("Checking for a known symptom")
            } else if let requestError {
                VStack(alignment: .leading, spacing: 12) {
                    Notice(.problem, "No second opinion", detail: requestError).outcome()
                    HStack(spacing: 10) {
                        Button("Try again", action: ask).buttonStyle(SmallButtonStyle(tone: .strong)).disabled(busy)
                        NavigationLink("AI settings") { AISettingsView() }.buttonStyle(SmallButtonStyle())
                    }
                }
                .padding(.vertical, 4)
            } else if let advice {
                answer(advice).flushRow()
            } else if ai.demoMode || state.ready {
                RowAction("Ask for a second opinion", verb: "Ask", action: ask).disabled(busy)
            } else {
                ProviderSetupRows()
            }
        }
    }

    private func answer(_ advice: AIDiagnosisResult) -> some View {
        let symptom = advice.symptomID.flatMap { id in Knowledge.symptoms.first { $0.id == id } }
        return VStack(alignment: .leading, spacing: 8) {
            Text(symptom?.title ?? "No known symptom identified").typeStyle(.headline)
            Text(verbatim: advice.explanation).typeStyle(.body)
            if let provider = advice.provider, let model = advice.model {
                Text("Reply from \(provider.displayName) · \(model)").typeStyle(.note)
            }
            if let symptom {
                NavigationLink(value: LabRoute.symptom(symptom.id)) {
                    HStack(spacing: 6) { Text("Open this problem"); Image(systemName: "chevron.right").font(.footnote.weight(.semibold)) }
                }
                .buttonStyle(CardButtonStyle()).typeStyle(.headline).padding(.vertical, 8).contentShape(Rectangle())
            }
        }
        .foregroundStyle(t.inferredInk)
        .fixedSize(horizontal: false, vertical: true)
        .padding(16).frame(maxWidth: .infinity, alignment: .leading)
        .background(t.inferredPaper)
    }

    private func ask() {
        guard !busy, !prompt.isEmpty else { return }
        focused = false
        advice = nil
        requestError = nil
        let target = destination
        if !ai.demoMode {
            switch ai.status(for: target.provider) {
            case .needsKey: requestError = AIError.noKey.errorDescription; return
            case .notAvailable(let reason): requestError = reason; return
            case .configured: break
            }
        }
        if AIDiagnosis.needsConsent() {
            pending = AIPendingSend(provider: target.provider, model: target.model, baseURL: target.baseURL,
                                    outgoing: AIDiagnosis.outgoing(for: prompt), withContext: false)
        } else {
            requestAdvice(for: prompt)
        }
    }

    private func confirm(_ preview: AIPendingSend) {
        guard pending?.id == preview.id else { return }
        pending = nil
        guard !ai.demoMode, preview.provider == destination.provider,
              preview.model == destination.model, preview.baseURL == destination.baseURL else {
            requestError = "AI settings changed. Check the provider and model before asking again."
            return
        }
        ai.recordConsent(provider: preview.provider, withContext: false)
        requestAdvice(for: prompt)
    }

    private func requestAdvice(for description: String) {
        requesting = true
        Task { @MainActor in
            defer { requesting = false }
            do { advice = try await AIDiagnosis.suggest(text: description) }
            catch let error as AIError { requestError = error.errorDescription }
            catch { requestError = "Could not get a second opinion. Try again." }
        }
    }
}

// MARK: - Problem: the evidence first, then the explanation, then the way out

struct SymptomView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var t
    let id: String
    @State private var current: PlistValue?
    @State private var loaded = false

    private var demo: Bool { model.engine.mode == .demo }
    /// Problems a display preset can cause. On a real iPhone the way out is a corrected copy of that preset.
    private var fromPreset: Bool { id == "clock-941" || id == "green-line" }
    private var usesCopy: Bool { !demo && fromPreset }

    var body: some View {
        if let s = Knowledge.symptoms.first(where: { $0.id == id }) {
            Page("Problem", heading: false) {
                heading(s)
                if let key = s.culprit { evidence(s, key) }
                Slab(s.culprit == nil ? "What we think is happening" : "The likely cause") {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(s.cause).typeStyle(.body).foregroundStyle(t.ink).fixedSize(horizontal: false, vertical: true)
                        Tag(style: .inferred(nil), text: "Known explanation; not confirmed on this phone.", colour: t.ink2)
                    }
                    .padding(.vertical, 3)
                }
                more(s)
            }
            .pinned(when: usesCopy || canFix(s)) { action(s) }
            .task(id: "\(model.receipts.receipts.count) \(model.lastCheck?.timeIntervalSince1970 ?? 0)") {
                let value = if let key = s.culprit { await model.engine.read(key) } else { PlistValue?.none }
                withAnimation(Motion.settle) { current = value; loaded = true }
            }
        } else {
            Page("Problem", heading: false) { EmptyPlate("Unknown problem", detail: "This one isn’t in the catalogue.") }
        }
    }

    private func heading(_ s: Symptom) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            SymptomPicture(s, scale: 1.6)
            VStack(alignment: .leading, spacing: 5) {
                Text(s.title).typeStyle(.display).foregroundStyle(t.ink).engraved(t)
                Text(s.detail).typeStyle(.body).foregroundStyle(t.ink2)
            }
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
        }
    }

    // MARK: Evidence

    private func evidence(_ s: Symptom, _ key: PrefKey) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Text(demo ? "On the sample device" : "On this device").typeStyle(.headline).foregroundStyle(t.heroInk)
                if demo { DemoStamp(onDark: true) }
            }
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(value).typeStyle(.title).foregroundStyle(t.heroInk).contentTransition(.opacity)
                if loaded { Tag(style: model.engine.canRead ? .observed : .unknown, colour: t.heroInk2) }
            }
            Text(verdict(s)).typeStyle(.sub).foregroundStyle(t.heroInk).fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: 2) {
                Text(key.key).foregroundStyle(t.heroInk2)
                Text(key.domain).foregroundStyle(t.heroInk2)
            }
            .typeStyle(.monoSmall).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine).accessibilityLabel("Setting \(key.key), in \(key.domain)")
        }
        .multilineTextAlignment(.leading)
        .padding(18).frame(maxWidth: .infinity, alignment: .leading)
        .featureSurface()
    }

    private var value: String {
        guard loaded else { return "Reading" }
        guard model.engine.canRead else { return "Can’t be read" }
        return current?.display ?? "Not set"
    }
    private func verdict(_ s: Symptom) -> String {
        guard loaded else { return "Reads only. Changes nothing." }
        guard model.engine.canRead else {
            return "iOS doesn’t let apps read or reset this setting. "
                + (fromPreset ? "If a display preset turned it on, you can take it out of a copy of that preset." : "You can still preview what the fix would change.")
        }
        return current == s.culpritValue ? "The setting is on. You’ll see exactly what changes, and can do a dry run first." : "This setting isn’t on, so it isn’t the cause here."
    }

    // MARK: Elsewhere

    @ViewBuilder private func more(_ s: Symptom) -> some View {
        if let key = s.culprit {
            let tweak = TweakCatalog.all.first { $0.target == key }
            if fromPreset || tweak != nil {
                Slab("Look further") {
                    if fromPreset { RowLink("Check the clock and preset evidence", glyph: .symbol("clock"), to: LabRoute.displayCheck) }
                    if let tweak {
                        Button { model.selectedTab = .studio; model.studioPath = [.module(.gild), .gild(.tweak(tweak.id))] } label: {
                            RowLabel("Open in Gild", glyph: .fold("gild"), accessory: .external)
                        }
                    }
                }
            }
        } else {
            Slab("What helps", note: "File Vault backs up selected files. For a standard device backup, use the Mac handoff or Finder over USB. Neither can establish why an earlier transfer stopped.") {
                if !demo { RowLink("USB backup with a Mac", glyph: .symbol("externaldrive"), to: LabRoute.usbHandoff) }
                RowLink("File Vault", glyph: .fold("vault"), to: LabRoute.fileVault)
            }
        }
    }

    private func canFix(_ s: Symptom) -> Bool {
        guard s.culprit != nil else { return false }
        return !model.engine.canRead || (loaded && current == s.culpritValue)
    }

    @ViewBuilder private func action(_ s: Symptom) -> some View {
        if usesCopy {
            NavigationLink(value: LabRoute.displayPreset) { Text("Review the exported preset") }.buttonStyle(PrimaryButtonStyle())
        } else {
            Button(model.engine.canWritePreferences ? "Review the fix" : "Preview the fix") { model.activePlan = s.plan(current: current) }
                .buttonStyle(PrimaryButtonStyle())
        }
    }
}

// MARK: - Fix sheet: review → run → result

/// One object from start to finish: the part is lifted out, changed, put back, and a receipt is printed.
struct FixSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var t
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var still
    let plan: OperationPlan

    enum Phase: Equatable { case review, running(OperationRunner.Stage), result(Int) }
    @State private var phase: Phase = .review
    @State private var dryRun = false
    @State private var understood = false
    @State private var receipt: Receipt?

    private var demo: Bool { model.engine.mode == .demo }
    private var writes: Bool { model.engine.canWritePreferences }
    private var undoing: Bool { plan.kind == .undo || plan.kind == .restoreAll }
    private var policy: OperationWritePolicy { OperationWritePolicy(plan: plan, requestedDryRun: dryRun, canWrite: writes) }
    private var applyLabel: String { demo ? "Apply in Demo" : "Apply changes" }
    private var running: Bool { if case .running = phase { true } else { false } }
    /// The receipt as saved, so an answer given here shows at once.
    private var saved: Receipt? { receipt.map { r in model.receipts.receipts.first { $0.id == r.id } ?? r } }

    var body: some View {
        SheetPage {
            Page(receipt == nil ? running ? "Working" : "Review" : "Receipt", heading: false) {
                if let saved {
                    result(saved).transition(still ? .opacity : .move(edge: .top).combined(with: .opacity))
                } else {
                    // One drawing from the review to the last step, so it doesn't shut and open again in between.
                    object.transition(.makesWay)
                    if case .running(let stage) = phase { steps(stage).transition(.makesWay) } else { review.transition(.makesWay) }
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { if receipt == nil, !running { Button("Cancel") { dismiss() } } }
                ToolbarItem(placement: .confirmationAction) { if receipt != nil { Button("Done") { dismiss() } } }
            }
            .pinned(docked: saved.map(asks) == true && !typeSize.isAccessibilitySize) { bar }
        }
        .interactiveDismissDisabled(running)
        .task {
            if AssayPreviewArguments.state("fix-running") { phase = .running(.writing(1, plan.changes.count)) }
            if AssayPreviewArguments.state("fix-dry") { dryRun = true; await run() }
            if AssayPreviewArguments.state("fix-result") { understood = true; await run() }
            if AssayPreviewArguments.state("fix-later") { understood = true; try? await Task.sleep(for: .seconds(4)); await run() }
        }
    }

    // MARK: The part being changed

    private var object: some View {
        let compact = typeSize >= .xxLarge
        return VStack(alignment: .leading, spacing: compact ? 12 : -38) {
            VStack(alignment: .leading, spacing: 4) {
                if plan.changes.count != 1 || plan.changes[0].label != plan.title { Text(plan.title).typeStyle(.sub).foregroundStyle(t.ink2) }
                Text(plan.changes.count == 1 ? plan.changes[0].label : "\(plan.changes.count) changes").typeStyle(.title).foregroundStyle(t.ink).engraved(t)
            }
            .fixedSize(horizontal: false, vertical: true)
            // Kept narrow and at least three lines tall, so the title never runs under the phone's corner.
            .frame(maxWidth: compact ? .infinity : 196, minHeight: compact ? 0 : 122, alignment: .topLeading)
            .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
            ChangeFigure(items: pictures, top: DeviceReading(model.snapshot?.facts ?? []).top, lifted: true)
                .frame(maxWidth: 286).frame(maxWidth: .infinity, alignment: .trailing)
            device.frame(maxWidth: .infinity, alignment: .trailing).padding(.top, compact ? 0 : 2)
        }
    }

    private var device: some View {
        VStack(alignment: .trailing, spacing: 1) {
            HStack(spacing: 8) { if demo { DemoStamp() }; Text(demo ? "Sample device" : model.engine.displayName).typeStyle(.headline).foregroundStyle(t.ink) }
            Text(demo ? "Nothing real is touched" : writes ? "Changes are real" : "Preview only").typeStyle(.sub).foregroundStyle(t.ink2)
        }
        .accessibilityElement(children: .combine)
    }

    /// Every change this plan makes, drawn as it will look afterwards. A fix shows the thing that is about to go.
    private var pictures: [ChangeDrawing.Item] {
        plan.changes.prefix(3).map { change in
            let id = TweakCatalog.all.first { $0.target == change.target }?.id ?? change.target.key
            let number: Int? = if case .int(let n) = change.after { n } else { nil }
            return .init(id: id, on: plan.kind == .fix ? true : change.after != nil, tier: change.tier, number: number)
        }
    }

    // MARK: Review

    @ViewBuilder private var review: some View {
        Slab(plan.changes.count == 1 ? nil : "What will change") {
            ForEach(plan.changes) { ChangeLines(change: $0, named: plan.changes.count > 1) }
        }
        VStack(alignment: .leading, spacing: 13) { ForEach(promises, id: \.text) { promise($0) } }.padding(.horizontal, 2)
        if let issue = model.receipts.storageIssue {
            Slab { Notice(.problem, "Undo history is paused", detail: issue.message + " Open Undo history to continue.") }
        }
        if writes {
            Slab {
                Toggle(isOn: $dryRun.animation(Motion.settle)) { switchLabel("Dry run", "Write nothing, and see what would change") }
                if policy.requiresAcknowledgement {
                    Toggle(isOn: $understood) { switchLabel("I understand the risk", plan.tier.explanation) }
                }
            }
        }
    }

    private struct Promise { let symbol: String, text: String }
    /// Only what holds for this engine and this kind of plan.
    private var promises: [Promise] {
        var all: [Promise] = []
        if !writes {
            all.append(.init(symbol: "eye", text: "Preview only. Assay can’t change settings on a real iPhone."))
        } else if undoing {
            all.append(.init(symbol: "arrow.uturn.backward", text: plan.undoOf.count == 1 ? "Puts back what receipt #\(plan.undoOf[0]) saved. An undo can’t itself be undone." : "Puts back what \(plan.undoOf.count) receipts saved. This can’t itself be undone."))
            all.append(.init(symbol: "arrow.triangle.2.circlepath", text: "Current values are read again first. If any has changed since, nothing is written."))
        } else {
            all.append(plan.changes.allSatisfy(\.beforeKnown) ? .init(symbol: "arrow.uturn.backward", text: "Every change can be undone from Undo history.")
                       : .init(symbol: "exclamationmark.triangle", text: "Some values can’t be read first, so those can’t be undone."))
            all.append(.init(symbol: "arrow.triangle.2.circlepath", text: "Current values are read again right before writing."))
        }
        if plan.needsRespring { all.append(.init(symbol: "arrow.clockwise", text: (demo ? "On a real iPhone this" : "This") + " normally needs SpringBoard to restart. Assay won’t restart it.")) }
        return all
    }
    private func promise(_ p: Promise) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: p.symbol).font(.subheadline.weight(.medium)).frame(width: 22).accessibilityHidden(true)
            Text(p.text).typeStyle(.sub).fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(t.ink).accessibilityElement(children: .combine)
    }
    private func switchLabel(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 2) { Text(title); Text(detail).typeStyle(.sub).foregroundStyle(t.ink2) }
            .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
    }

    // MARK: Running

    /// The steps the runner really reports.
    private func steps(_ stage: OperationRunner.Stage) -> some View {
        let dry = policy.effectiveDryRun
        let at: Int = switch stage { case .snapshot: 0; case .previewing(let i, _), .writing(let i, _): i; case .done: plan.changes.count + 1 }
        func state(_ n: Int) -> StepRow.Stage { n < at ? .passed : n == at ? .working : .waiting }
        return VStack(alignment: .leading, spacing: 10) {
            Slab {
                StepRow(first.step, state(0))
                ForEach(Array(plan.changes.enumerated()), id: \.offset) { i, change in
                    StepRow(dry ? "Preview" : "Write and read back", detail: plan.changes.count > 1 ? change.label : nil, state(i + 1))
                }
                StepRow("Print the receipt", state(plan.changes.count + 1))
            }
            NoteText("Please keep Assay open. You can close this once it finishes.")
        }
        .onChange(of: stage, initial: true) { _, now in Voice.say(spoken(now)) }
    }
    /// Only some engines can read what is there now, and only a real run saves it.
    private var first: (step: String, spoken: String) {
        !model.engine.canRead ? ("Prepare the preview", "Preparing the preview")
            : policy.effectiveDryRun ? ("Read current values", "Reading current values") : ("Save current values", "Saving current values")
    }
    private func spoken(_ s: OperationRunner.Stage) -> String {
        switch s {
        case .snapshot: first.spoken
        case .previewing(let i, let n): "Previewing \(i) of \(n)"
        case .writing(let i, let n): "Writing and checking \(i) of \(n)"
        case .done: "Printing the receipt"
        }
    }

    // MARK: Result

    @ViewBuilder private func result(_ r: Receipt) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            ReceiptSlip(receipt: r)
            if typeSize.isAccessibilitySize, asks(r), let question = plan.userCheck { ask(question, r).padding(.top, 8) }
            if let issue = model.receipts.storageIssue {
                Slab { Notice(.problem, "History update not saved", detail: issue.message).outcome() }
            }
            if r.userConfirmed == false {
                Slab {
                    Notice(.caution, undoing ? "You said it isn’t back" : "You said it’s still wrong", detail: "Assay read the setting back correctly, so something else may be the cause.").outcome()
                    Button { dismiss(); model.selectedTab = .lab; model.labPath = [.diagnose] } label: { RowLabel("Look at other problems", accessory: .chevron) }
                }
            }
        }
    }
    private func asks(_ r: Receipt) -> Bool {
        model.receipts.storageIssue == nil && !r.dryRun && plan.userCheck != nil && r.status != .failed && r.userConfirmed == nil
    }

    // MARK: The action, always in the same place

    @ViewBuilder private var bar: some View {
        switch phase {
        case .review:
            if model.receipts.storageIssue != nil { reason("Undo history is paused, so nothing can be applied.") }
            else if !policy.permitsRun(acknowledged: understood) { reason("Turn on “I understand the risk” first.") }
            Button(policy.effectiveDryRun ? "Run preview" : undoing ? (demo ? "Undo in Demo" : "Undo") : applyLabel) { Task { await run() } }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(!policy.permitsRun(acknowledged: understood) || model.receipts.storageIssue != nil)
        case .running:
            EmptyView()
        case .result:
            if let saved, asks(saved), let question = plan.userCheck {
                // At the largest text sizes the question would fill the sheet, so there it scrolls with the receipt.
                if typeSize.isAccessibilitySize { Button("Done") { dismiss() }.buttonStyle(SecondaryButtonStyle()) } else { ask(question, saved) }
            } else if let saved, saved.dryRun, writes {
                Button(undoing ? (demo ? "Undo in Demo" : "Undo") : applyLabel) {
                    withAnimation(Motion.settle) { receipt = nil; dryRun = false; understood = false; phase = .review }
                }
                .buttonStyle(PrimaryButtonStyle())
            } else {
                Button("Done") { dismiss() }.buttonStyle(PrimaryButtonStyle())
            }
        }
    }
    private func ask(_ question: String, _ r: Receipt) -> some View {
        let answers = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))
        return VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(question).typeStyle(.section).foregroundStyle(t.ink).accessibilityAddTraits(.isHeader)
                Text(demo ? "This was the sample device, so your own screen hasn’t changed." : "Assay can read the setting back, but only you can see whether the screen looks right.")
                    .typeStyle(.note).foregroundStyle(t.ink2)
            }
            .fixedSize(horizontal: false, vertical: true)
            answers {
                Button(yes) { answer(r, true) }.buttonStyle(PrimaryButtonStyle())
                Button(no) { answer(r, false) }.buttonStyle(SecondaryButtonStyle())
            }
        }
    }
    private var yes: String { undoing ? "Yes, it’s back" : plan.kind == .fix ? "Yes, that’s fixed" : "Yes, it does" }
    private var no: String { undoing ? "No, it isn’t" : plan.kind == .fix ? "No, still wrong" : "No, it doesn’t" }
    private func reason(_ text: String) -> some View {
        Text(text).typeStyle(.sub).foregroundStyle(t.ink).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
    }
    private func answer(_ r: Receipt, _ ok: Bool) {
        withAnimation(Motion.settle) { model.receipts.confirm(r.id, ok: ok) }
        if ok { Haptics.success() }
    }

    private func run() async {
        guard case .review = phase, model.receipts.storageIssue == nil, policy.permitsRun(acknowledged: understood) else { return }
        var reviewed = plan
        reviewed.riskAcknowledged = understood
        withAnimation(Motion.settle) { phase = .running(.snapshot) }
        let r = await model.execute(reviewed, dryRun: policy.effectiveDryRun) { stage in withAnimation(Motion.settle) { phase = .running(stage) } }
        withAnimation(Motion.open) { receipt = r; phase = .result(r.id) }
        if r.status == .complete { Haptics.success() } else if r.status == .failed { Haptics.error() }
    }
}
