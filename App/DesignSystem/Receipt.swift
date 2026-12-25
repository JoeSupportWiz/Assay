import SwiftUI

/// The outline of a printed slip: rounded, bitten where the stub meets it, or torn.
struct SlipShape: Shape {
    enum Edge { case round, bitten, torn, teeth }
    var top = Edge.round, bottom = Edge.teeth
    var radius: CGFloat = 18

    func path(in r: CGRect) -> Path {
        let bite: CGFloat = 7
        var p = Path()
        if top == .round {
            p.move(to: CGPoint(x: r.minX, y: r.minY + radius))
            p.addArc(tangent1End: CGPoint(x: r.minX, y: r.minY), tangent2End: CGPoint(x: r.minX + radius, y: r.minY), radius: radius)
            p.addArc(tangent1End: CGPoint(x: r.maxX, y: r.minY), tangent2End: CGPoint(x: r.maxX, y: r.minY + radius), radius: radius)
        } else {
            p.move(to: CGPoint(x: r.minX, y: r.minY + bite))
            p.addArc(center: CGPoint(x: r.minX, y: r.minY), radius: bite, startAngle: .degrees(90), endAngle: .degrees(0), clockwise: true)
            p.addLine(to: CGPoint(x: r.maxX - bite, y: r.minY))
            p.addArc(center: CGPoint(x: r.maxX, y: r.minY), radius: bite, startAngle: .degrees(180), endAngle: .degrees(90), clockwise: true)
        }
        switch bottom {
        case .round:
            p.addArc(tangent1End: CGPoint(x: r.maxX, y: r.maxY), tangent2End: CGPoint(x: r.maxX - radius, y: r.maxY), radius: radius)
            p.addArc(tangent1End: CGPoint(x: r.minX, y: r.maxY), tangent2End: CGPoint(x: r.minX, y: r.maxY - radius), radius: radius)
        case .bitten, .torn:
            p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - bite))
            p.addArc(center: CGPoint(x: r.maxX, y: r.maxY), radius: bite, startAngle: .degrees(270), endAngle: .degrees(180), clockwise: true)
            if bottom == .torn {
                let count = max(Int((r.width - bite * 2) / 8), 1), step = (r.width - bite * 2) / CGFloat(count)
                for i in 0..<count {
                    let right = r.maxX - bite - CGFloat(i) * step
                    p.addLine(to: CGPoint(x: right - step * 0.28, y: r.maxY))
                    p.addQuadCurve(to: CGPoint(x: right - step * 0.72, y: r.maxY), control: CGPoint(x: right - step / 2, y: r.maxY - 4))
                }
            }
            p.addLine(to: CGPoint(x: r.minX + bite, y: r.maxY))
            p.addArc(center: CGPoint(x: r.minX, y: r.maxY), radius: bite, startAngle: .degrees(0), endAngle: .degrees(-90), clockwise: true)
        case .teeth:
            let count = max(Int(r.width / 9), 1), step = r.width / CGFloat(count)
            p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - 5))
            for i in 0..<count {
                let right = r.maxX - CGFloat(i) * step
                p.addLine(to: CGPoint(x: right - step / 2, y: r.maxY)); p.addLine(to: CGPoint(x: right - step, y: r.maxY - 5))
            }
        }
        p.closeSubpath()
        return p
    }
}

/// Who printed the slip, and what it is called.
struct SlipHead: View {
    @Environment(\.theme) private var t
    @Environment(\.dynamicTypeSize) private var typeSize
    let name: String, demo: Bool
    init(_ name: String, demo: Bool) { self.name = name; self.demo = demo }
    var body: some View {
        let large = typeSize.isAccessibilitySize
        let layout = large ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
        layout {
            FoldMark().fill(t.ink).frame(width: 15, height: 21).accessibilityHidden(true)
            if !large { Spacer(minLength: 0) }
            if demo { DemoStamp() }
            Text(name).typeStyle(.headline).monospacedDigit().foregroundStyle(t.ink).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// One operation, printed. The stub at the bottom is the way back: it tears off once it has been used,
/// and it is never printed when there is no way back.
struct Slip<Content: View, Stub: View>: View {
    enum Tail { case stub, torn, none }
    @Environment(\.theme) private var t
    @Environment(\.accessibilityReduceMotion) private var still
    let tail: Tail
    /// A dry run: nothing happened, so the slip is only an outline.
    let draft: Bool
    let content: Content, stub: Stub

    init(tail: Tail, draft: Bool = false, @ViewBuilder content: () -> Content, @ViewBuilder stub: () -> Stub) {
        self.tail = tail; self.draft = draft; self.content = content(); self.stub = stub()
    }

    var body: some View {
        VStack(spacing: 0) {
            content
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 20).padding(.top, 20).padding(.bottom, tail == .none ? 26 : 22)
                .modifier(SlipPaper(shape: SlipShape(bottom: tail == .stub ? .bitten : tail == .torn ? .torn : .teeth, radius: corner), draft: draft))
            if tail == .stub {
                stub
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .modifier(SlipPaper(shape: SlipShape(top: .bitten, bottom: .teeth, radius: corner), draft: draft))
                    .overlay(alignment: .top) { Perforation().padding(.horizontal, 14) }
                    .transition(still ? .opacity : .asymmetric(insertion: .identity, removal: .offset(x: 26, y: 90).combined(with: .opacity)))
            }
        }
        .padding(.trailing, t.plane == nil || draft ? 0 : 5).padding(.bottom, t.plane == nil || draft ? 0 : 6)
    }
    private var corner: CGFloat { min(t.listCorner, 18) }
}

private struct SlipPaper: ViewModifier {
    @Environment(\.theme) private var t
    let shape: SlipShape, draft: Bool
    func body(content: Content) -> some View {
        content
            .background { if !draft { shape.fill(t.palette == nil ? t.card : Color(hex: t.palette.map { WallpaperPalette.mix($0.ground, 0xFFFFFF, 0.13) } ?? 0)) } }
            .overlay {
                shape.stroke(draft ? t.ink2 : t.cardBorder, style: StrokeStyle(lineWidth: draft ? 1.3 : 1, dash: draft ? [5, 4] : [])).allowsHitTesting(false)
            }
            .background { if let plane = t.plane, !draft { shape.fill(plane).offset(x: 5, y: 6) } }
    }
}

private struct Perforation: View {
    @Environment(\.theme) private var t
    var body: some View {
        Canvas { context, size in
            var line = Path()
            line.move(to: CGPoint(x: 0, y: 1)); line.addLine(to: CGPoint(x: size.width, y: 1))
            context.stroke(line, with: .color(t.ink3), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [0.1, 7]))
        }
        .frame(height: 2).offset(y: -1).accessibilityHidden(true)
    }
}

/// Plain text on a slip, line by line, exactly as it will be shared. Nothing is added, left out or reworded.
struct SlipText: View {
    @Environment(\.theme) private var t
    private let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        let lines = text.trimmingCharacters(in: .newlines).components(separatedBy: "\n")
        VStack(alignment: .leading, spacing: 9) {
            ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
                if line.isEmpty { Hairline().padding(.vertical, 6) }
                else if index == 0 { Text(line).typeStyle(.section).foregroundStyle(t.ink).padding(.bottom, 2).accessibilityAddTraits(.isHeader) }
                else { row(line) }
            }
        }
        .textSelection(.enabled)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// "Name: value" becomes a small name beside its value, or over it. Anything else is a sentence. Two spaces in the text are one step in.
    @ViewBuilder private func row(_ line: String) -> some View {
        let target = line.hasPrefix("- "), indent = CGFloat(line.prefix { $0 == " " }.count / 2) * 14
        if let cut = line.range(of: ": ") {
            let name = String(line[..<cut.lowerBound]) + ":", value = String(line[cut.upperBound...])
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 12) { label(name).lineLimit(1); Spacer(minLength: 8); figure(value).lineLimit(1) }
                VStack(alignment: .leading, spacing: 2) { label(name); figure(value) }
            }
            .padding(.leading, indent).padding(.top, target ? 6 : 0)
            .accessibilityElement(children: .combine)
        } else {
            Text(line.trimmingCharacters(in: .whitespaces)).typeStyle(.sub).fontWeight(indent > 0 ? nil : .semibold).foregroundStyle(t.ink)
                .fixedSize(horizontal: false, vertical: true).padding(.leading, indent)
        }
    }
    private func label(_ text: String) -> some View {
        Text(text.trimmingCharacters(in: .whitespaces)).typeStyle(.note).foregroundStyle(t.ink2).fixedSize(horizontal: false, vertical: true)
    }
    /// Values are set like code. A whole sentence isn't.
    private func figure(_ text: String) -> some View {
        Text(text).typeStyle(text.filter { $0 == " " }.count > 6 ? .sub : .monoSmall).foregroundStyle(t.ink).fixedSize(horizontal: false, vertical: true)
    }
}

/// A short printed message at the top of the screen. VoiceOver reads it as it arrives.
struct ToastHost: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var t
    @Environment(\.accessibilityReduceMotion) private var still
    var body: some View {
        VStack {
            if let toast = model.toast {
                HStack(alignment: toast.subtitle == nil ? .center : .top, spacing: 12) {
                    NoticeMark(kind: toast.kind == .warning ? .caution : toast.kind == .success ? .success : .info)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(toast.title).typeStyle(.headline).foregroundStyle(t.ink)
                        if let detail = toast.subtitle { Text(detail).typeStyle(.sub).foregroundStyle(t.ink2) }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 19)
                .modifier(SlipPaper(shape: SlipShape(radius: min(t.listCorner, 16)), draft: false))
                .padding(.horizontal, Metrics.margin).padding(.top, 6)
                .transition(still ? .opacity : .move(edge: .top).combined(with: .opacity))
                .onTapGesture { model.toast = nil }
                .accessibilityElement(children: .combine).accessibilityHint("Double-tap to dismiss.")
                .task(id: toast.id) {
                    Voice.say([toast.title, toast.subtitle].compactMap { $0 }.joined(separator: ". "))
                    try? await Task.sleep(for: .seconds(4))
                    if model.toast?.id == toast.id { model.toast = nil }
                }
            }
            Spacer()
        }
        .animation(Motion.settle, value: model.toast)
        .allowsHitTesting(model.toast != nil)
    }
}
