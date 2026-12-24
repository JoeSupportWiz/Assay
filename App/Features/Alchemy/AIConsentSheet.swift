import SwiftUI

/// What the first-message sheet is asking permission for. Built from the already-redacted outgoing text.
struct AIPendingSend: Identifiable {
    let id = UUID()
    var provider: AIProviderKind
    var model: String
    var baseURL: String
    var outgoing: AIOutgoing
    var withContext: Bool
}

/// Shown before the first message to a hosted provider (and again if device context is added later).
/// Lists exactly what will be sent. Nothing leaves the phone until the switch is on and Send is tapped.
struct AIConsentSheet: View {
    @Environment(\.theme) private var t
    let pending: AIPendingSend
    var onConfirm: () -> Void
    var onCancel: () -> Void
    @State private var agreed = false

    private var providerName: String { pending.provider.displayName }
    private var out: AIOutgoing { pending.outgoing }
    private var destination: AIPrivacyLabel { AIPrivacyLabel.forProvider(pending.provider, baseURL: pending.baseURL) }

    var body: some View {
        SheetPage {
            Page("Before this is sent", heading: false) {
                receiver
                words
                removed
                Slab(note: "Asked once per provider. You can withdraw it in AI settings.") {
                    Toggle("I have read what will be sent", isOn: $agreed)
                }
            }
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { onCancel() } } }
            .pinned {
                if !agreed {
                    Text("Read the words, then turn on the switch at the end.").typeStyle(.note).foregroundStyle(t.ink2)
                        .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                }
                Button("Send to \(providerName)") { onConfirm() }.buttonStyle(PrimaryButtonStyle()).disabled(!agreed)
            }
        }
        .interactiveDismissDisabled()
    }

    // MARK: Who receives it

    private var receiver: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label(destination.title, systemImage: destination.symbol).typeStyle(.headline).foregroundStyle(t.heroInk)
            VStack(alignment: .leading, spacing: 4) {
                Text("To \(providerName)").typeStyle(.title).foregroundStyle(t.heroInk)
                Text(verbatim: pending.baseURL).typeStyle(.mono).foregroundStyle(t.heroInk).textSelection(.enabled)
            }
            Text("Model \(pending.model)").typeStyle(.sub).foregroundStyle(t.heroInk2)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(22).frame(maxWidth: .infinity, alignment: .leading)
        .featureSurface()
        .padding(.top, 8)
        .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
    }

    // MARK: The exact words

    private var words: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle("The exact words")
            VStack(alignment: .leading, spacing: 18) {
                ForEach(out.messages) { message in
                    passage(message.role == .user ? "You" : "Earlier reply", message.content, role: .body)
                }
                Rectangle().fill(t.inferredInk.opacity(0.18)).frame(height: 1).accessibilityHidden(true)
                passage("System prompt, sent first", out.system, role: .sub)
            }
            .foregroundStyle(t.inferredInk)
            .padding(18).frame(maxWidth: .infinity, alignment: .leading)
            .background(t.inferredPaper, in: RoundedRectangle(cornerRadius: t.listCorner, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: t.listCorner, style: .continuous).strokeBorder(t.cardBorder, lineWidth: 1).allowsHitTesting(false) }
        }
    }

    private func passage(_ speaker: String, _ text: String, role: TypeRole) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(speaker).typeStyle(.note).fontWeight(.semibold)
            Text(ReplyText.marked(text, ink: t.inferredInk, paper: t.inferredPaper)).typeStyle(role).textSelection(.enabled)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: What was removed

    private var removed: some View {
        Slab("What was removed") {
            if out.redactedCount > 0 {
                line("\(out.redactedCount) item\(out.redactedCount == 1 ? "" : "s") redacted: \(out.categories.joined(separator: ", "))",
                     "Each is replaced with a marked placeholder in the text above. Assay can miss things, so read the text above.")
            } else {
                line("0 items redacted", "Assay looks for UDID-, serial-, ECID- and key-like strings. It can miss things, so read the text above.")
            }
            if pending.withContext { line("Device context is included", "Model and iOS version only.") }
            line("Assay does not send anything else", "No UDID, serial number, ECID or pairing data." + keyWords)
        }
    }

    private var keyWords: String {
        pending.provider.usesKeychainKey ? " Your API key goes as a header, so \(providerName) can bill you." : ""
    }

    private func line(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).typeStyle(.body).foregroundStyle(t.ink)
            Text(detail).typeStyle(.sub).foregroundStyle(t.ink2)
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }
}
