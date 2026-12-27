import SwiftUI
import Observation

// MARK: - Status

enum AIProviderStatus: Equatable {
    case configured
    case needsKey
    case notAvailable(String)

    var title: String {
        switch self {
        case .configured: return "Configured"
        case .needsKey: return "Needs key"
        case .notAvailable: return "Not available"
        }
    }

    var detail: String? {
        if case .notAvailable(let why) = self { return why }
        return nil
    }

    var isReady: Bool { self == .configured }
}

// MARK: - Prompts (the exact text shown in the "System prompt" disclosure is the text that is sent)

enum AIPrompts {
    static let chatSystem = """
    You are Alchemy, the help assistant inside Assay, an iPhone app for inspecting a device and reviewing small settings changes. \
    You give advice only. You cannot read, change or fix anything on the device, and you must never say or imply that you have. \
    When a change might help, explain what to look at and leave the decision to the user. Assay can preview a settings change on a real iPhone but cannot apply one, so never promise that it can. \
    Be honest about uncertainty and say when you do not know. Do not ask for, repeat or guess identifiers such as a UDID, serial number, ECID or pairing data, and do not ask for API keys or passwords. \
    Use UK English. Keep answers short and plain.
    """

    static func chatSystem(deviceContext: String?) -> String {
        guard let ctx = deviceContext, !ctx.isEmpty else { return chatSystem }
        return chatSystem + "\n\n" + ctx
    }

    /// Model and iOS version only. Never the device name, UDID, serial, ECID or any other fact.
    static func deviceContext(snapshot: DeviceSnapshot?) -> String? {
        guard let s = snapshot else { return nil }
        var lines = ["Device context supplied by the user:", "- Model: \(s.model)", "- iOS: \(s.osVersion)"]
        if s.isDemo { lines.append("- Note: this is a demonstration device, not a real one.") }
        return lines.joined(separator: "\n")
    }

    static let starters: [String] = [
        "Why is my clock stuck at 9:41?",
        "There is a green line across my Lock Screen. What is it?",
        "White dots follow my finger. How do I get rid of them?",
        "My backups keep stalling. What usually causes that?"
    ]
}

// MARK: - Demo replies

enum AIDemo {
    static let label = "Demo reply: sample text from Assay’s built-in knowledge list. No AI model was contacted."

    /// Canned, clearly labelled. Uses Knowledge.symptoms so the sample is at least accurate to what Assay knows.
    static func reply(to text: String) -> String {
        if let (symptom, _) = Knowledge.match(text).first {
            var s = label + "\n\n" + symptom.title + ": " + symptom.cause
            if symptom.culprit != nil {
                s += "\n\nDiagnose explains this one and shows what a fix would change. I can’t change anything myself."
            } else {
                s += "\n\nThere is no settings change for this one, so it is advice only."
            }
            return s
        }
        return label + "\n\nI don’t recognise that from Assay’s list of known symptoms. In a real reply I would ask what you see, when it started and what you changed just before. I can’t change anything on your device."
    }
}

// MARK: - Service

/// App-wide AI settings and key state. Settings are saved to UserDefaults (never keys). Keys live in AIKeychain.
@Observable
@MainActor
final class AIService {
    static let shared = AIService()

    var settings: AIStoredSettings { didSet { settings.save() } }
    /// Bumped when a key is saved or deleted so views re-read Keychain presence.
    private(set) var keyRevision = 0

    init() {
        var s = AIStoredSettings.load()
        if AssayPreviewArguments.values.contains("-uiDemo") { s.demoMode = true }   // screenshots: not saved
        settings = s
    }

    // MARK: Status

    func status(for kind: AIProviderKind) -> AIProviderStatus {
        _ = keyRevision
        let base = settings.baseURL(for: kind)
        switch kind {
        case .minis:
            if !settings.minisHasEndpoint() { return .notAvailable("Add an address") }
            if settings.model(for: kind).isEmpty { return .notAvailable("Add a model name") }
            return .configured
        case .custom:
            if base.isEmpty { return .notAvailable("Add a base URL") }
            if AIHost.parse(base) == nil { return .notAvailable("That base URL is not valid") }
            if settings.model(for: kind).isEmpty { return .notAvailable("Add a model name") }
            if kind.needsKey(baseURL: base) && !AIKeychain.has(for: kind) { return .needsKey }
            return .configured
        case .ollama:
            if AIHost.parse(base) == nil { return .notAvailable("That base URL is not valid") }
            if settings.model(for: kind).isEmpty { return .notAvailable("Add a model name") }
            return .configured
        case .openWebUI:
            if base.isEmpty { return .notAvailable("Add your Open WebUI address") }
            if AIHost.parse(base) == nil { return .notAvailable("That address is not valid") }
            if settings.model(for: kind).isEmpty { return .notAvailable("Sign in and choose a model") }
            if kind.needsKey(baseURL: base) && !AIKeychain.has(for: kind) { return .needsKey }
            return .configured
        case .openAI, .anthropic, .google, .openRouter:
            if settings.model(for: kind).isEmpty { return .notAvailable("Add a model name") }
            return AIKeychain.has(for: kind) ? .configured : .needsKey
        }
    }

    func privacyLabel(for kind: AIProviderKind) -> AIPrivacyLabel { settings.label(for: kind) }

    var defaultProvider: AIProviderKind { settings.defaultProvider }
    var demoMode: Bool {
        get { settings.demoMode }
        set { settings.demoMode = newValue }
    }


    // MARK: Keys

    func saveKey(_ raw: String, for kind: AIProviderKind) throws {
        let base = settings.baseURL(for: kind)
        guard AIHost.parse(base)?.scheme?.lowercased() == "https" else { throw AIError.insecureEndpoint }
        try AIKeychain.save(raw, for: kind)
        revokeConsent(for: kind)
        keyRevision += 1
    }

    func deleteKey(for kind: AIProviderKind) {
        AIKeychain.delete(for: kind)
        // Forget consent too: a new key is a new account.
        settings.consented.removeAll { $0 == kind.rawValue || $0.hasPrefix(kind.rawValue + "|") }
        settings.consentedWithContext.removeAll { $0 == kind.rawValue || $0.hasPrefix(kind.rawValue + "|") }
        keyRevision += 1
    }

    func maskedKey(for kind: AIProviderKind) -> String? {
        _ = keyRevision
        return AIKeychain.masked(for: kind)
    }

    // MARK: Open WebUI account

    /// Signs in to the saved Open WebUI address and stores the resulting key in the Keychain for that address.
    func openWebUISignIn(email: String, password: String) async throws {
        let base = settings.baseURL(for: .openWebUI)
        let key = try await AIClient.shared.openWebUISignIn(base: base, email: email, password: password)
        try saveKey(key, for: .openWebUI)
    }

    /// The model ids the saved Open WebUI instance offers. A read-back proof the key works.
    func openWebUIModels() async throws -> [String] {
        try await AIClient.shared.openWebUIModels(base: settings.baseURL(for: .openWebUI))
    }

    // MARK: Consent

    func needsConsent(provider kind: AIProviderKind, withContext: Bool) -> Bool {
        guard settings.label(for: kind).needsConsent else { return false }
        return !settings.hasConsent(kind, withContext: withContext)
    }

    func recordConsent(provider kind: AIProviderKind, withContext: Bool) {
        let scope = settings.consentKey(kind)
        if !settings.consented.contains(scope) { settings.consented.append(scope) }
        if withContext && !settings.consentedWithContext.contains(scope) { settings.consentedWithContext.append(scope) }
    }

    func revokeConsent(for kind: AIProviderKind) {
        settings.consented.removeAll { $0 == kind.rawValue || $0.hasPrefix(kind.rawValue + "|") }
        settings.consentedWithContext.removeAll { $0 == kind.rawValue || $0.hasPrefix(kind.rawValue + "|") }
    }

    // MARK: Test

    func test(_ kind: AIProviderKind) async -> AITestResult {
        let s = settings
        return await AIClient.shared.test(provider: kind, model: s.model(for: kind), baseURL: s.baseURL(for: kind))
    }
}
