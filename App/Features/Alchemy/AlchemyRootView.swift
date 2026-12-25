import SwiftUI

/// Alchemy: a plain advice chat. It cannot change the device. Place inside a NavigationStack.
struct AlchemyRootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var t
    @Environment(\.accessibilityReduceMotion) private var still

    @State private var chat = AIChatModel.current
    @State private var settingUp = false
    @State private var clearing = false
    @State private var arrived = false

    private var ai: AIService { chat.ai }
    private var snapshot: DeviceSnapshot? { model.snapshot }
    private var talking: Bool { !chat.messages.isEmpty }

    /// Anything that puts something new at the end of the page.
    private struct Moment: Equatable { let count: Int, sending: Bool, error: String? }
    private var moment: Moment { Moment(count: chat.messages.count, sending: chat.sending, error: chat.errorText) }

    var body: some View {
        ScrollViewReader { proxy in
            Page("Alchemy", second: ai.whoAnswers.joined(separator: "\n"), hue: .lilac, art: .alchemy, heading: !talking) {
                if talking { conversation } else { opening }
            }
            .toolbar { tools }
            .pinned { composer }
            // Back in a chat: the page opens at its newest question.
            .onAppear {
                guard !arrived else { return }
                arrived = true
                // The reason may be gone by now: a key was added, or a device connected.
                if !chat.canRetry { chat.errorText = nil }
                if talking { Task { reveal(proxy, moving: false) } }
            }
            .onChange(of: moment) { old, new in
                announce(old, new)
                Task { reveal(proxy) }
            }
            .onChange(of: ai.whoAnswers) {
                // A setting changed, so the reason the question wasn't sent may be gone.
                if !chat.canRetry { chat.errorText = nil }
            }
            .previewAsk($clearing)
            .sheet(isPresented: $settingUp) { ChatSetupSheet(chat: chat, snapshot: snapshot).environment(\.theme, t) }
        }
        .sheet(item: $chat.pending) { p in
            AIConsentSheet(pending: p, onConfirm: { chat.confirm() }, onCancel: { chat.cancelPending() }).environment(\.theme, t)
        }
        .task { await preview() }
    }

    @ToolbarContentBuilder private var tools: some ToolbarContent {
        ToolbarItemGroup(placement: .topBarTrailing) {
            if talking {
                Button { clearing = true } label: { Image(systemName: "square.and.pencil") }.accessibilityLabel("New chat")
                    .confirmationDialog("Start a new chat?", isPresented: $clearing, titleVisibility: .visible) {
                        Button("Clear this chat", role: .destructive) { chat.reset() }
                        Button("Keep it", role: .cancel) {}
                    } message: { Text("Assay does not keep a copy of this conversation.") }
                Button { settingUp = true } label: { Image(systemName: "slider.horizontal.3") }.accessibilityLabel("What goes with each question")
            } else {
                NavigationLink { AISettingsView() } label: { Image(systemName: "gearshape") }.accessibilityLabel("AI settings")
            }
        }
    }

    // MARK: Before the first question

    @ViewBuilder private var opening: some View {
        // The heading says why it can't answer.
        if !ai.demoMode, !ai.state(of: ai.defaultProvider).ready { Slab { ProviderSetupRows() } }
        VStack(alignment: .leading, spacing: 9) {
            Slab("Try asking") {
                ForEach(AIPrompts.starters, id: \.self) { question in
                    Button { chat.useStarter(question, snapshot: snapshot) } label: {
                        HStack(spacing: Metrics.gap) {
                            Text(question).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 4)
                            Chevron(symbol: "arrow.up")
                        }
                    }
                    .accessibilityHint("Sends this question.")
                }
            }
            promise
        }
        Slab {
            Button { settingUp = true } label: {
                RowLabel("With each question", detail: ChatSetupSheet.summary(chat, snapshot: snapshot), accessory: .chevron)
            }
            RowPush("Analyse with Minis", detail: "A separate handoff for a device report, not part of this chat") { MinisReviewView() }
        }
    }

    private var promise: some View { NoteText("Replies are advice only. This chat cannot read or change your device.") }

    // MARK: The conversation

    private var conversation: some View {
        VStack(alignment: .leading, spacing: 20) {
            promise
            ForEach(chat.messages) { message in
                VStack(alignment: .leading, spacing: 8) {
                    AIBubble(message: message)
                    if message.id == answered?.id, let reply = chat.lastReply { source(reply) }
                }
                .id(message.id)
            }
            if let kind = chat.waitingFor { AwaitedReply(provider: kind.displayName).transition(.makesWay) }
            if chat.canRetry, let error = chat.errorText {
                Slab {
                    VStack(alignment: .leading, spacing: 12) {
                        Notice(.problem, "Could not get a reply", detail: error)
                        HStack(spacing: 10) {
                            Button("Try again") { chat.retry(snapshot: snapshot) }.buttonStyle(SmallButtonStyle(tone: .strong))
                            settingsButton
                        }
                    }
                    .padding(.vertical, 4)
                }
                .padding(.trailing, 36)
            }
        }
        .animation(Motion.settle, value: moment)
        .padding(.top, 6)
    }

    /// The message that `lastReply` describes: only the newest real reply.
    private var answered: AIMessage? {
        guard !chat.sending, let last = chat.messages.last, last.role == .assistant, !last.isDemo else { return nil }
        return last
    }

    private func source(_ reply: AIReply) -> some View {
        Text("\(reply.provider.displayName) · \(reply.model) · \(Int((reply.latency * 1000).rounded())) ms")
            .typeStyle(.note).foregroundStyle(t.ink2).monospacedDigit().fixedSize(horizontal: false, vertical: true)
    }

    private var settingsButton: some View {
        NavigationLink("AI settings") { AISettingsView() }.buttonStyle(SmallButtonStyle())
    }

    // MARK: Composer

    @ViewBuilder private var composer: some View {
        if let error = chat.errorText, !chat.canRetry { unsent(error) }
        if talking {
            Text(ai.whoAnswers.joined(separator: " · ")).typeStyle(.note).foregroundStyle(t.ink2)
                .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
        }
        ChatComposer(chat: chat, snapshot: snapshot)
    }

    /// The question never left the composer, so the reason stands right above it.
    private func unsent(_ error: String) -> some View {
        Slab {
            VStack(alignment: .leading, spacing: 12) {
                Notice(.problem, "Not sent", detail: error)
                if chat.includeContext, snapshot == nil {
                    Button("Turn off device context") { chat.includeContext = false; chat.errorText = nil }.buttonStyle(SmallButtonStyle())
                } else {
                    settingsButton
                }
            }
            .padding(.vertical, 4)
        }
        .background { RoundedRectangle(cornerRadius: t.listCorner, style: .continuous).fill(t.bg) }
        .padding(.bottom, 4)
    }

    // MARK: Following along

    /// Puts the newest question at the top of the page, with its answer below it. A long question gives way to the answer.
    private func reveal(_ proxy: ScrollViewProxy, moving: Bool = true) {
        guard let last = chat.messages.last, let question = chat.messages.last(where: { $0.role == .user }) else { return }
        let target = last.role == .assistant && question.content.count > 280 ? last.id : question.id
        withAnimation(still || !moving ? nil : Motion.settle) { proxy.scrollTo(target, anchor: .top) }
    }

    private func announce(_ old: Moment, _ new: Moment) {
        var news: String?
        if let error = new.error, error != old.error { news = "No reply. " + error }
        else if new.count > old.count, chat.messages.last?.role == .assistant { news = "Alchemy replied." }
        if let news { Voice.say(news) }
    }

    // MARK: Screenshots

    private func preview() async {
        guard !talking else { return }
        if AssayPreviewArguments.state("alchemy-live") {
            ai.demoMode = false
            try? await Task.sleep(for: .milliseconds(300))
        }
        if AssayPreviewArguments.state("alchemy-late") {
            // As with a provider that takes its time, so that the answer's arrival can be filmed.
            try? await Task.sleep(for: .seconds(4))
            chat.messages.append(AIMessage(role: .user, content: AIPrompts.starters[0], isDemo: true)); chat.waitingFor = ai.defaultProvider
            try? await Task.sleep(for: .seconds(3))
            chat.messages.append(AIMessage(role: .assistant, content: AIDemo.reply(to: AIPrompts.starters[0]), isDemo: true)); chat.waitingFor = nil
        }
        if AssayPreviewArguments.state("alchemy-ask") { chat.useStarter(AIPrompts.starters[0], snapshot: snapshot) }
        if AssayPreviewArguments.state("alchemy-setup") { chat.includeContext = true; settingUp = true }
        if AssayPreviewArguments.state("alchemy-consent") {
            let sample = AIMessage(role: .user, content: "Demo question: my clock is stuck at 9:41. The serial number is F2LXK0ABCD12. Is that a fault?")
            chat.pending = AIPendingSend(provider: .openAI, model: ai.settings.model(for: .openAI, task: .chat), baseURL: ai.settings.baseURL(for: .openAI),
                                         outgoing: AIRedactor.prepare(system: AIPrompts.chatSystem, messages: [sample]), withContext: false)
        }
    }
}
