import SwiftUI

// MARK: - Words

/// One message. The speaker is named in text, not only by side or colour.
struct AIBubble: View {
    @Environment(\.theme) private var t
    let message: AIMessage

    private var mine: Bool { message.role == .user }
    /// Wallpaper match uses one light colour for both the main action and AI paper, so there your words sit on the card instead.
    private var plain: Bool { t.palette != nil }

    var body: some View {
        VStack(alignment: mine ? .trailing : .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text(mine ? "You" : "Alchemy").fontWeight(.semibold)
                if message.isDemo { DemoStamp() }
                if mine && message.redactedCount > 0 { Text("\(message.redactedCount) item\(message.redactedCount == 1 ? "" : "s") redacted") }
            }
            .typeStyle(.note).foregroundStyle(t.ink2)
            words.typeStyle(.body).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 16).padding(.vertical, 12)
                .background { paper }
        }
        .padding(mine ? .leading : .trailing, 36)
        .frame(maxWidth: .infinity, alignment: mine ? .trailing : .leading)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var words: some View {
        if mine {
            Text(verbatim: message.content).foregroundStyle(plain ? t.ink : t.onPrimary)
        } else {
            Text(ReplyText.styled(message.content)).foregroundStyle(t.inferredInk)
        }
    }

    private var paper: some View {
        let shape = RoundedRectangle(cornerRadius: t.tileRadius, style: .continuous)
        let fill: AnyShapeStyle = !mine ? AnyShapeStyle(t.inferredPaper) : plain ? AnyShapeStyle(t.card) : t.primary
        return shape.fill(fill).overlay { shape.strokeBorder(mine && !plain ? .clear : t.cardBorder, lineWidth: 1) }
    }
}

/// The reply's place before there is a reply: an outline, like the empty sheet in the heading's drawing.
struct AwaitedReply: View {
    @Environment(\.theme) private var t
    let provider: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Alchemy").typeStyle(.note).fontWeight(.semibold).foregroundStyle(t.ink2)
            Text("Waiting for \(provider)").typeStyle(.body).foregroundStyle(t.ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 16).padding(.vertical, 12)
                .overlay {
                    RoundedRectangle(cornerRadius: t.tileRadius, style: .continuous)
                        .strokeBorder(t.ink2, style: StrokeStyle(lineWidth: 1.3, dash: [5, 4]))
                }
        }
        .padding(.trailing, 36)
        .accessibilityElement(children: .combine)
    }
}

/// Models answer in Markdown. This shows its emphasis, lists and headings, and keeps links as plain text: a reply is never something to tap.
enum ReplyText {
    static func styled(_ raw: String) -> AttributedString {
        var out = AttributedString()
        var code = false
        for (index, line) in raw.components(separatedBy: "\n").enumerated() {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            // A fence stands alone. A line with more backticks after it holds the code itself, so it is shown.
            if trimmed.hasPrefix("```"), !trimmed.drop(while: { $0 == "`" }).contains("`") { code.toggle(); continue }
            if index > 0, !out.characters.isEmpty { out += AttributedString("\n") }
            out += code ? literal(line) : prose(line)
        }
        return out
    }

    private static func literal(_ line: String) -> AttributedString {
        var text = AttributedString(line)
        text.inlinePresentationIntent = .code
        return text
    }

    private static func prose(_ line: String) -> AttributedString {
        if let mark = line.range(of: #"^\s{0,3}#{1,6}\s+"#, options: .regularExpression) {
            var text = inline(String(line[mark.upperBound...]))
            text.inlinePresentationIntent = .stronglyEmphasized
            return text
        }
        if let mark = line.range(of: #"^\s*[-*+]\s+"#, options: .regularExpression) {
            let indent = line.prefix { $0 == " " }
            return AttributedString(indent + "• ") + inline(String(line[mark.upperBound...]))
        }
        return inline(line)
    }

    private static func inline(_ line: String) -> AttributedString {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        guard let parsed = try? AttributedString(markdown: line, options: options) else { return AttributedString(line) }
        var out = AttributedString()
        for run in parsed.runs {
            var piece = AttributedString(parsed[run.range])
            if let link = run.link {
                piece.link = nil
                if String(piece.characters) != link.absoluteString { piece += AttributedString(" (\(link.absoluteString))") }
            }
            out += piece
        }
        return out
    }

    /// Text about to be sent, with every placeholder struck out in reverse so it is easy to find.
    static func marked(_ raw: String, ink: Color, paper: Color) -> AttributedString {
        var out = AttributedString()
        var rest = raw
        while let hit = rest.range(of: #"\[redacted [^\]\n]+\]"#, options: .regularExpression) {
            out += AttributedString(String(rest[..<hit.lowerBound]))
            var mark = AttributedString(String(rest[hit]))
            mark.foregroundColor = paper
            mark.backgroundColor = ink
            out += mark
            rest = String(rest[hit.upperBound...])
        }
        return out + AttributedString(rest)
    }
}

// MARK: - Composer

/// Its own view, so typing doesn't redraw the conversation.
struct ChatComposer: View {
    @Environment(\.theme) private var t
    let chat: AIChatModel
    let snapshot: DeviceSnapshot?
    @FocusState private var focused: Bool

    private var ready: Bool { !chat.sending && !chat.input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        @Bindable var chat = chat
        HStack(alignment: .bottom, spacing: 8) {
            TextField("Ask about a symptom", text: $chat.input, prompt: Text("Ask about a symptom").foregroundStyle(t.ink2), axis: .vertical)
                .lineLimit(1...5)
                .typeStyle(.body).foregroundStyle(t.ink)
                .focused($focused)
                .padding(.horizontal, 16).padding(.vertical, 12).frame(minHeight: 48)
                .background { shape.fill(t.bg); shape.fill(t.card) }
                .overlay { shape.strokeBorder(focused ? t.ink.opacity(0.5) : t.id == .light || t.id == .dark ? t.ink.opacity(0.16) : t.cardBorder, lineWidth: 1).allowsHitTesting(false) }
                .contentShape(Rectangle()).onTapGesture { focused = true }
            Button {
                focused = false
                chat.send(snapshot: snapshot)
            } label: { Image(systemName: "arrow.up") }
                .buttonStyle(SendButtonStyle())
                .disabled(!ready)
                .accessibilityLabel("Send")
        }
    }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: min(t.listCorner, 24), style: .continuous) }
}

private struct SendButtonStyle: ButtonStyle {
    @Environment(\.theme) private var t
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 18, weight: .bold))
            .foregroundStyle(enabled ? t.onPrimary : t.ink2)
            .frame(width: 48, height: 48)
            .background { t.pill.fill(enabled ? t.primary : AnyShapeStyle(t.soft)) }
            .overlay { t.pill.stroke(enabled ? .clear : t.ink.opacity(0.12), lineWidth: 1).allowsHitTesting(false) }
            .contentShape(Rectangle())
            .pressed(configuration.isPressed)
    }
}
