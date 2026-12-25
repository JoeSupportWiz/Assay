import SwiftUI

/// What a provider's settings add up to, in the words every AI screen uses.
struct AIProviderState: Equatable {
    enum Standing: Equatable { case ready, needsKey, unavailable(String) }
    let standing: Standing
    /// Where the words would go. nil while there is no address that Assay would send to.
    let place: AIPrivacyLabel?

    var ready: Bool { standing == .ready }
    var word: String {
        switch standing { case .ready: "Ready"; case .needsKey: "Needs key"; case .unavailable: "Not available" }
    }
    var reason: String? { if case .unavailable(let why) = standing { why } else { nil } }
}

extension AIService {
    func state(of kind: AIProviderKind) -> AIProviderState {
        let base = settings.baseURL(for: kind)
        guard AIHost.parse(base) != nil else {
            return AIProviderState(standing: .unavailable(base.isEmpty ? "No address set" : "The address is not valid"), place: nil)
        }
        // The same check the request goes through, so an address that would be refused is never called ready.
        guard (try? AIHost.endpoint(provider: kind, base: base)) != nil else {
            return AIProviderState(standing: .unavailable(kind == .minis ? "Public addresses are not accepted here" : "Public addresses must use https"), place: nil)
        }
        let place = privacyLabel(for: kind)
        switch status(for: kind) {
        case .configured: return AIProviderState(standing: .ready, place: place)
        case .needsKey: return AIProviderState(standing: .needsKey, place: place)
        case .notAvailable(let why): return AIProviderState(standing: .unavailable(why), place: place)
        }
    }

    /// Who would answer the next question, and where it would go.
    var whoAnswers: [String] {
        if demoMode { return ["Demo replies", "Nothing is sent"] }
        let kind = defaultProvider, state = self.state(of: kind)
        let first: String
        switch state.standing {
        case .ready: first = "\(kind.displayName), \(settings.model(for: kind, task: .chat))"
        case .needsKey: first = "\(kind.displayName) needs a key"
        case .unavailable(let why): first = "\(kind.displayName): \(why)"
        }
        return [first] + (state.place.map { [$0.title] } ?? [])
    }
}

/// The two ways on while the chosen provider can't answer. Goes in a slab, in place of a button that couldn't work.
struct ProviderSetupRows: View {
    private var ai: AIService { AIService.shared }
    var body: some View {
        let kind = ai.defaultProvider
        RowPush(ai.state(of: kind).standing == .needsKey ? "Add a key for \(kind.displayName)" : "Set up \(kind.displayName)") { AIProviderDetailView(kind: kind) }
        RowAction("Try Demo replies", detail: "Canned samples, nothing is sent", verb: "Turn on") { withAnimation(Motion.settle) { ai.demoMode = true } }
    }
}
