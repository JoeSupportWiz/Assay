import SwiftUI

// MARK: - Providers

struct AISettingsView: View {
    @State private var sample = false
    private var ai: AIService { AIService.shared }

    var body: some View {
        let chosen = ai.defaultProvider
        Page("AI settings", second: second) {
            Slab(note: "AI is optional. Assay works without it.") {
                DemoToggle(detail: "Canned, clearly labelled samples. No key needed and nothing is sent.")
            }
            Slab(ai.demoMode ? "In use when Demo is off" : "In use") {
                AIProviderRow(kind: chosen)
                PickerRow("Default provider", selection: Binding(get: { ai.settings.defaultProvider }, set: { kind in withAnimation(Motion.settle) { ai.settings.defaultProvider = kind } })) {
                    ForEach(AIProviderKind.allCases) { Text($0.displayName).tag($0) }
                }
            }
            Slab("Other providers", note: "Keys are kept in the iOS Keychain on this phone only, and are shown as the last four characters.") {
                ForEach(AIProviderKind.allCases.filter { $0 != chosen }) { AIProviderRow(kind: $0) }
            }
            // Only the tasks that ask a model something. Others are stored in AITask but nothing uses them.
            Slab("Model for each task", note: "Economy models are cheaper and quicker. Diagnose starts on one.") {
                AITaskRow(task: .chat)
                AITaskRow(task: .diagnose)
            }
            NoteText("Before your first question to a hosted provider, you read the exact text it gets. Later ones go as soon as you send them. Assay takes out what looks like an identifier or a key, but it can miss some.")
        }
        .navigationDestination(isPresented: $sample) { AIProviderDetailView(kind: .custom) }
        .task { if AssayPreviewArguments.state("ai-provider") { sample = true } }
    }

    private var second: String {
        if ai.demoMode { return "Demo is on. Nothing is sent." }
        let kind = ai.defaultProvider
        switch ai.state(of: kind).standing {
        case .ready: return "\(kind.displayName) is ready."
        case .needsKey: return "\(kind.displayName) needs a key."
        case .unavailable: return "\(kind.displayName) is not available."
        }
    }
}

struct AIProviderRow: View {
    let kind: AIProviderKind

    var body: some View {
        let state = AIService.shared.state(of: kind)
        RowPush(kind.displayName, detail: state.reason ?? state.place?.title, trailing: state.word) { AIProviderDetailView(kind: kind) }
    }
}

private struct AITaskRow: View {
    @Environment(\.theme) private var t
    let task: AITask
    private var ai: AIService { AIService.shared }

    var body: some View {
        let kind = ai.defaultProvider
        let model = ai.settings.model(for: kind, task: task)
        VStack(alignment: .leading, spacing: 4) {
            PickerRow(task.title, selection: choice.tier) { ForEach(AIModelTier.allCases) { Text($0.title).tag($0) } }
            if ai.settings.choice(for: task).tier == .custom {
                FieldRow("Model id") {
                    TextField("Model id for \(task.title)", text: choice.customModel, prompt: Text("Model id"))
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                }
            }
            Text(model.isEmpty ? "Uses: not set for \(kind.displayName)" : "Uses: \(model)").typeStyle(.sub).foregroundStyle(t.ink2)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var choice: Binding<AITaskChoice> {
        Binding(get: { ai.settings.choice(for: task) }, set: { ai.settings.tasks[task.rawValue] = $0 })
    }
}

// MARK: - One provider

/// In the order a person sets one up: where it is, which model, the key, then a test.
struct AIProviderDetailView: View {
    @Environment(\.theme) private var t
    let kind: AIProviderKind
    private var ai: AIService { AIService.shared }

    @State private var keyDraft = ""
    @State private var keyError: String?
    @State private var testing = false
    @State private var testResult: AITestResult?
    @State private var owEmail = ""
    @State private var owPassword = ""
    @State private var owBusy = false
    @State private var owMessage: String?
    @State private var owModels: [String] = []

    /// What the test result is about. It stops being true when any of this changes.
    private struct Target: Equatable { let base: String, model: String }
    private var target: Target { Target(base: ai.settings.baseURL(for: kind), model: ai.settings.model(for: kind)) }

    var body: some View {
        Page(kind.displayName, second: second) {
            if kind == .minis {
                Slab(note: "Use Analyse with Minis for the native report handoff. No API key is needed. The optional local chat address below is separate; it does not connect to your Minis account.") {
                    RowPush("Analyse with Minis") { MinisReviewView() }
                }
            }
            address
            openWebUISignIn
            models
            key
            test
            if ai.settings.hasConsent(kind, withContext: false) {
                Slab(note: "You confirmed sending to \(kind.displayName). This asks again on the next message.") {
                    Button("Ask me again before sending") { withAnimation(Motion.settle) { ai.revokeConsent(for: kind) } }
                }
            }
        }
        .onChange(of: target) { testResult = nil; keyError = nil }
    }

    private var second: String {
        let state = ai.state(of: kind)
        return state.reason.map { "\(state.word). \($0)." } ?? "\(state.word)."
    }

    private func words(_ text: String) -> some View {
        Text(text).typeStyle(.sub).foregroundStyle(t.ink2).fixedSize(horizontal: false, vertical: true)
    }

    // MARK: Address

    private var address: some View {
        let current = ai.settings.baseURL(for: kind)
        return Slab("Address", note: addressNote) {
            if kind.baseURLEditable {
                FieldRow("Base URL") {
                    TextField("Base URL", text: Binding(get: { ai.settings.baseURLs[kind.rawValue] ?? "" }, set: { ai.settings.baseURLs[kind.rawValue] = $0 }),
                              prompt: Text(kind == .ollama ? "Default: \(kind.defaultBaseURL)" : "Not set").foregroundStyle(t.ink2), axis: .vertical)
                        .keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                }
            }
            if current.isEmpty {
                words("Nothing can be sent until an address is set.")
            } else {
                destination(current)
            }
            if !kind.defaultBaseURL.isEmpty, !(ai.settings.baseURLs[kind.rawValue] ?? "").isEmpty, kind.baseURLEditable {
                RowAction("Use the default address", detail: kind.defaultBaseURL, verb: "Use") { ai.settings.baseURLs[kind.rawValue] = nil }
            }
        }
    }

    @ViewBuilder private func destination(_ current: String) -> some View {
        if AIHost.parse(current) == nil {
            Notice(.caution, "Not a valid address", detail: "Start with http:// or https://.")
        } else {
            let label = AIPrivacyLabel.forProvider(kind, baseURL: current)
            VStack(alignment: .leading, spacing: 4) {
                Label(label.title, systemImage: label.symbol).typeStyle(.body).foregroundStyle(t.ink)
                words("Requests go to \(current). Classified as: \(label.title).").textSelection(.enabled)
                if ai.state(of: kind).place != nil { words(label.detail) }
            }
            if let refusal { Notice(.caution, "Assay will not send there", detail: refusal) }
        }
    }

    /// Why requests to a readable address would be refused.
    private var refusal: String? {
        let state = ai.state(of: kind)
        return state.place == nil ? state.reason.map { $0 + "." } : nil
    }

    private var addressNote: String? {
        switch kind {
        case .ollama: "Use localhost for Ollama on this phone, or a LAN address such as http://192.168.1.20:11434 for a computer on your network. iOS asks for Local Network access the first time. Unencrypted http is only allowed for localhost, private addresses and .local names."
        case .minis: "A local OpenAI-compatible endpoint, for example http://localhost:1234/v1. Public addresses are not accepted here."
        case .custom: "Any OpenAI-compatible endpoint, for example https://example.com/v1. Assay adds /chat/completions. Public addresses must use https."
        case .openWebUI: "Your Open WebUI address, for example https://chat.example.com. Assay uses its /api endpoints. Sign-in and keys need https."
        default: nil
        }
    }

    // MARK: Model

    private var models: some View {
        Slab("Model", note: "Providers rename and retire models, so change these if a test says the model was not found.") {
            modelField("Standard model", text: Binding(get: { ai.settings.models[kind.rawValue] ?? "" }, set: { ai.settings.models[kind.rawValue] = $0 }),
                       blank: kind.defaultModel.isEmpty ? "Not set" : "Default: \(kind.defaultModel)")
            modelField("Economy model, optional", text: Binding(get: { ai.settings.economyModels[kind.rawValue] ?? "" }, set: { ai.settings.economyModels[kind.rawValue] = $0 }),
                       blank: kind.economyModel.isEmpty ? "Same as standard" : "Default: \(kind.economyModel)")
            if kind == .openWebUI { openWebUIModelPicker }
        }
    }

    private func modelField(_ label: String, text: Binding<String>, blank: String) -> some View {
        FieldRow(label) {
            TextField(label, text: text, prompt: Text(blank).foregroundStyle(t.ink2))
                .textInputAutocapitalization(.never).autocorrectionDisabled()
        }
    }

    // MARK: Key

    private var key: some View {
        let base = ai.settings.baseURL(for: kind)
        let masked = ai.maskedKey(for: kind)
        return Slab("API key", note: kind.usesKeychainKey ? "Stored only in the iOS Keychain on this phone (this device only, after first unlock). Never put in settings, URLs, prompts or logs." : nil) {
            if !kind.usesKeychainKey {
                words("\(kind.displayName) needs no key.")
            } else {
                ValueRow("Saved key", masked ?? (kind.needsKey(baseURL: base) || base.isEmpty ? "None" : "None (optional)"), mono: masked != nil)
                ValueRow("Sent as", kind.authStyle.summary)
                if let blocked = keyBlocked {
                    words(blocked)
                } else {
                    VStack(alignment: .leading, spacing: 12) {
                        FieldRow(masked == nil ? "Paste API key" : "Paste a new key to replace it") {
                            SecureField(masked == nil ? "Paste API key" : "Paste a new key to replace it", text: $keyDraft, prompt: Text("Key").foregroundStyle(t.ink2))
                                .textInputAutocapitalization(.never).autocorrectionDisabled()
                        }
                        if let keyError { Notice(.problem, "Key not saved", detail: keyError).outcome() }
                        Button("Save key") { saveKey() }.buttonStyle(SmallButtonStyle(tone: .strong)).disabled(trimmedDraft.isEmpty)
                    }
                    .padding(.vertical, 4)
                }
                if masked != nil {
                    RowRemove("Delete key", asking: RowQuestion(title: "Delete the saved key?", message: "Assay has no other copy of it.", verb: "Delete key")) {
                        ai.deleteKey(for: kind); testResult = nil
                    }
                }
            }
        }
    }

    private var trimmedDraft: String { keyDraft.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// A key belongs to one https address, so there is nowhere to save it before that address exists.
    private var keyBlocked: String? {
        let base = ai.settings.baseURL(for: kind)
        guard let url = AIHost.parse(base) else { return "Set the address first. A key is saved for that address only." }
        if url.scheme?.lowercased() != "https" { return "Assay only sends a key over https, so none can be saved for this address." }
        return nil
    }

    private func saveKey() {
        do {
            try ai.saveKey(keyDraft, for: kind)
            keyDraft = ""
            keyError = nil
            testResult = nil
        } catch {
            keyError = (error as? LocalizedError)?.errorDescription ?? "The key could not be saved."
        }
    }

    // MARK: Test

    private var test: some View {
        let status = ai.status(for: kind)
        return Slab("Test", note: "Sends one tiny request (“Reply with the single word OK”) with a 10 second limit. None of your messages or device facts are included.") {
            RowAction("Test connection", detail: testBlocked(status), verb: "Test") { run() }.disabled(testing || !status.isReady || refusal != nil)
            if testing {
                WorkingRow("Waiting for \(kind.displayName)")
            } else if let result = testResult {
                if result.ok { Notice(.success, "Connected", detail: result.latencyMS.map { "Answered in \($0) ms." } ?? result.message).outcome() }
                else { Notice(.problem, "Test failed", detail: result.message).outcome() }
            }
        }
    }

    private func testBlocked(_ status: AIProviderStatus) -> String? {
        // A key can't be saved for an address that would be refused.
        if let refusal { return refusal }
        return switch status {
        case .configured: nil
        case .needsKey: "Save a key first."
        case .notAvailable: "\(ai.state(of: kind).reason ?? "Not available")."
        }
    }

    private func run() {
        testing = true
        testResult = nil
        let tested = target
        Task {
            let result = await ai.test(kind)
            // An answer from an address or model that has since been changed says nothing about the new one.
            if tested == target { testResult = result }
            testing = false
        }
    }

    // MARK: Open WebUI sign-in

    @ViewBuilder private var openWebUISignIn: some View {
        if kind == .openWebUI {
            let base = ai.settings.baseURL(for: kind)
            Slab("Sign in", note: "Sign in to your Open WebUI account to fetch a long-lived API key. Your password is used once and never stored.") {
                if AIHost.parse(base)?.scheme?.lowercased() != "https" {
                    words("Set an https address above first. Sign-in and keys need https.")
                } else {
                    FieldRow("Email") {
                        TextField("Email", text: $owEmail, prompt: Text("you@example.com").foregroundStyle(t.ink2))
                            .keyboardType(.emailAddress).textInputAutocapitalization(.never).autocorrectionDisabled()
                    }
                    FieldRow("Password") {
                        SecureField("Password", text: $owPassword, prompt: Text("Password").foregroundStyle(t.ink2))
                            .textInputAutocapitalization(.never).autocorrectionDisabled()
                    }
                    Button("Sign in") { signInOpenWebUI() }
                        .buttonStyle(SmallButtonStyle(tone: .strong))
                        .disabled(owBusy || owEmail.trimmingCharacters(in: .whitespaces).isEmpty || owPassword.isEmpty)
                    if owBusy { WorkingRow("Signing in") }
                    else if let owMessage { words(owMessage) }
                }
            }
        }
    }

    @ViewBuilder private var openWebUIModelPicker: some View {
        if !owModels.isEmpty {
            words("Models your instance offers \u{2014} tap to use one:")
            ForEach(owModels.prefix(40), id: \.self) { id in
                RowAction(id, verb: ai.settings.model(for: kind) == id ? "Chosen" : "Use") {
                    ai.settings.models[kind.rawValue] = id
                }
            }
        } else if ai.maskedKey(for: kind) != nil {
            RowAction("Load models from your instance", verb: "Load") { loadOpenWebUIModels() }
        }
    }

    private func signInOpenWebUI() {
        owBusy = true; owMessage = nil
        let email = owEmail, password = owPassword
        Task {
            do {
                try await ai.openWebUISignIn(email: email, password: password)
                owPassword = ""
                let list = try await ai.openWebUIModels()
                owModels = list
                owMessage = list.isEmpty ? "Signed in. No models were returned." : "Signed in and a key is saved. \(list.count) models \u{2014} choose one under Model."
                testResult = nil
            } catch {
                owMessage = (error as? LocalizedError)?.errorDescription ?? "Sign-in failed."
            }
            owBusy = false
        }
    }

    private func loadOpenWebUIModels() {
        owBusy = true; owMessage = nil
        Task {
            do { owModels = try await ai.openWebUIModels() }
            catch { owMessage = (error as? LocalizedError)?.errorDescription ?? "Could not load models." }
            owBusy = false
        }
    }
}
