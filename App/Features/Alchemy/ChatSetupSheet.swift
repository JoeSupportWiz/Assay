import SwiftUI

/// Everything that travels with a question, in one place: who answers, what is said about this iPhone, and Assay's own instructions.
struct ChatSetupSheet: View {
    @State private var finished = false
    @Environment(\.theme) private var t
    let chat: AIChatModel
    let snapshot: DeviceSnapshot?
    @State private var showPrompt = false

    private var ai: AIService { chat.ai }
    private var context: String? { AIPrompts.deviceContext(snapshot: snapshot) }

    var body: some View {
        SheetPage {
            Page("With each question", second: ai.demoMode ? "In Demo, nothing is sent." : Self.summary(chat, snapshot: snapshot)) {
                Slab("Who answers") {
                    DemoToggle(detail: "Canned samples from Assay’s own symptom list. No AI model is contacted and no key is needed.")
                    RowPush("AI settings", detail: provider) { AISettingsView() }
                }
                Slab("What goes along", note: ai.demoMode ? "Neither is used while Demo is on." : "The first time your words would leave the phone, you see exactly what is sent and confirm it.") {
                    deviceContext
                    DisclosureGroup("System prompt", isExpanded: $showPrompt) {
                        Text(AIPrompts.chatSystem(deviceContext: chat.includeContext ? context : nil))
                            .typeStyle(.sub).foregroundStyle(t.ink2).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
                    }
                }
                NoteText("AI proposes, you approve. A change you choose to make goes through Assay’s own review, where you can preview, apply and undo it.")
            }
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { finished = true } } }
        }
        .leaves(when: finished)
    }

    private var provider: String {
        let kind = ai.defaultProvider, state = ai.state(of: kind)
        let parts = [kind.displayName, state.reason ?? state.word, state.place?.title].compactMap { $0 }
        return (ai.demoMode ? "When Demo is off: " : "") + parts.joined(separator: ", ")
    }

    private var deviceContext: some View {
        @Bindable var chat = chat
        return VStack(alignment: .leading, spacing: 8) {
            Toggle("Device context", isOn: $chat.includeContext).disabled(ai.demoMode)
            Group {
                if !chat.includeContext {
                    Text("Off. Nothing about your device is added to your questions.")
                } else if let context {
                    Text(context).foregroundStyle(t.ink).textSelection(.enabled)
                    Text("Model and iOS version only. Never the UDID, serial number or ECID.")
                } else {
                    Text("Not available: no device is connected.")
                }
            }
            .typeStyle(.sub).foregroundStyle(t.ink2).fixedSize(horizontal: false, vertical: true)
        }
    }

    /// The state in one line, for the row that opens this sheet.
    static func summary(_ chat: AIChatModel, snapshot: DeviceSnapshot?) -> String {
        if chat.ai.demoMode { return "Demo is on, so nothing is sent." }
        if !chat.includeContext { return "Assay’s instructions. Nothing about your device." }
        if snapshot == nil { return "Device context is on, but no device is connected." }
        return "Assay’s instructions, your model and iOS version."
    }
}

/// The Demo switch, saved once and shared by the chat, Diagnose and AI settings.
struct DemoToggle: View {
    @Environment(\.theme) private var t
    let detail: String
    private var ai: AIService { AIService.shared }

    var body: some View {
        Toggle(isOn: Binding(get: { ai.demoMode }, set: { ai.demoMode = $0 })) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Demo replies")
                Text(detail).typeStyle(.sub).foregroundStyle(t.ink2)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }
}
