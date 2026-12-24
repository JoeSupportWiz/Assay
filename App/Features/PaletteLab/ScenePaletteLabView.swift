import SwiftUI
import UniformTypeIdentifiers

/// Five colours out of a picture, laid out as paint chips to check and change before a scene uses them.
@MainActor struct ScenePaletteLabView: View {
    @Environment(\.theme) private var t
    @Environment(\.dynamicTypeSize) private var typeSize
    let current: WallpaperPalette
    let onUse: (WallpaperPalette) -> Void
    @State private var picking = false
    @State private var pending: URL?
    @State private var problem: String?
    @State private var slots: [LabSwatch] = []
    @State private var selected = 0
    /// Only for this page. It is never written anywhere.
    @State private var picture: CGImage?
    @State private var used = false

    init(current: WallpaperPalette, onUse: @escaping (WallpaperPalette) -> Void) { self.current = current; self.onUse = onUse }

    /// Lightest first, the order a scene keeps them in. A slot's own place decides what a new picture may replace, so it stays put.
    private var order: [Int] { slots.indices.sorted { PaletteLabCore.luminance(slots[$0].hex) > PaletteLabCore.luminance(slots[$1].hex) } }
    private var distinct: Bool { Set(slots.map(\.hex)).count == PaletteLabCore.count }

    var body: some View {
        Page("Palette Lab", second: slots.isEmpty ? "Five colours from a picture." : "Lightest first.") {
            // An upright picture leaves room beside it for the colours that came out of it.
            let beside = picture.map { $0.height > $0.width } == true && !typeSize.isAccessibilitySize
            if let picture, !beside { print(picture).frame(maxWidth: .infinity, maxHeight: 220, alignment: .leading) }
            if let problem { Slab { Notice(.problem, "No colours taken", detail: problem).outcome() } }
            if slots.indices.contains(selected) {
                VStack(alignment: .leading, spacing: 10) {
                    if let picture, beside {
                        HStack(alignment: .top, spacing: 16) {
                            print(picture)
                            VStack(spacing: 6) { ForEach(order, id: \.self) { chip($0, sideways: true) } }
                        }
                        .frame(height: 248)
                    } else {
                        HStack(alignment: .top, spacing: 6) { ForEach(order, id: \.self) { chip($0, sideways: false) } }
                    }
                    NoteText("Pull one out to check or change it. Derived tones fill gaps when a picture has fewer than five distinct colours.")
                }
                .animation(Motion.settle, value: selected)
                ChipEditor(swatch: $slots[selected]).id(selected)
            } else {
                Slab("In the draft now", note: "Colours from a picture replace these in the draft. The scene is saved separately.") { SwatchCard(current, height: 64) }
            }
            NoteText("JPEG, PNG or HEIC, up to 20 MB. The picture is read on this phone and isn’t saved by Palette Lab.")
        }
        .disabled(pending != nil)
        .animation(Motion.settle, value: slots)
        .toolbar { ToolbarItem(placement: .primaryAction) { if !slots.isEmpty { Button("New picture", systemImage: "photo") { picking = true } } } }
        .modifier(PaletteBar(ready: !slots.isEmpty, reading: pending != nil, distinct: distinct, pick: { picking = true }, use: {
            onUse(WallpaperPalette(hex: order.map { slots[$0].hex })); used = true
        }))
        .leaves(when: used)
        .fileImporter(isPresented: $picking, allowedContentTypes: [.jpeg, .png, .heic]) { result in
            do { pending = try result.get(); problem = nil }
            catch { if (error as NSError).code != NSUserCancelledError { problem = error.localizedDescription } }
        }
        .task(id: pending) {
            guard let url = pending else { return }
            do {
                let next = try await PaletteLabReader.shared.read(url, keeping: slots)
                let shown = try? await PaletteLabReader.shared.preview(url)
                try Task.checkCancellation()
                slots = next; picture = shown
                selected = order.first ?? 0
            } catch { if !Task.isCancelled { problem = error.localizedDescription } }
            if !Task.isCancelled { pending = nil }
        }
        .onAppear(perform: sample)
    }

    /// CI only: a picture from the bundled sample project.
    private func sample() {
        guard AssayPreviewArguments.state("palette-lab"), slots.isEmpty, pending == nil, let project = Bundle.main.url(forResource: "AssayCanvasSample", withExtension: "zip"),
              let name = try? CanvasArchive.inspect(project).images.last, let data = try? CanvasArchive.asset(project, name) else { return }
        let copy = FileManager.default.temporaryDirectory.appendingPathComponent("palette-sample.png")
        do { try data.write(to: copy); pending = copy } catch { }
    }

    private func print(_ picture: CGImage) -> some View { Image(decorative: picture, scale: 1).resizable().scaledToFit().workSurface(radius: 16) }

    /// One colour as a paint chip. The chosen one is pulled out of the pile: down from a row, sideways from a stack.
    private func chip(_ index: Int, sideways: Bool) -> some View {
        let swatch = slots[index], on = index == selected, hex = String(format: "#%06X", swatch.hex)
        let shape = RoundedRectangle(cornerRadius: min(t.tileRadius, sideways ? 11 : 14), style: .continuous)
        return Button { selected = index; Haptics.selection() } label: {
            shape.fill(Color(hex: swatch.hex)).overlay { shape.strokeBorder(t.ink.opacity(0.18), lineWidth: 1) }
                .overlay(alignment: sideways ? .leading : .bottom) {
                    HStack(spacing: 7) {
                        if sideways { Text(hex).typeStyle(.monoSmall).lineLimit(1) }
                        if swatch.locked { Image(systemName: "lock.fill").font(.footnote) }
                    }
                    .foregroundStyle(PaletteLabCore.suggestsBlack(on: swatch.hex) ? Color.black : .white).padding(sideways ? .leading : .bottom, 12)
                }
                .frame(height: sideways ? nil : 128)
                .padding(sideways ? .trailing : .top, on == sideways ? 0 : 14).padding(.bottom, sideways || on ? 0 : 14)
        }
        .buttonStyle(CardButtonStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(hex).accessibilityValue(swatch.origin.rawValue + (swatch.locked ? ", locked" : ""))
        .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
    }
}

private struct PaletteBar: ViewModifier {
    @Environment(\.theme) private var t
    let ready: Bool, reading: Bool, distinct: Bool, pick: () -> Void, use: () -> Void
    func body(content: Content) -> some View {
        content.pinned {
            if reading {
                WorkingRow("Reading the colours").frame(minHeight: 52)
            } else if ready {
                if !distinct { Text("Choose five different colours to use them.").typeStyle(.sub).foregroundStyle(t.ink2) }
                Button("Use these colours", action: use).buttonStyle(PrimaryButtonStyle()).disabled(!distinct)
            } else {
                Button("Choose a picture from Files", action: pick).buttonStyle(PrimaryButtonStyle())
            }
        }
    }
}

private struct ChipEditor: View {
    @Environment(\.theme) private var t
    @Environment(\.self) private var environment
    @Binding var swatch: LabSwatch

    var body: some View {
        Slab(note: "Changing a colour locks it. Locked colours stay when you choose another picture.") {
            ValueRow(String(format: "#%06X", swatch.hex), swatch.origin.rawValue)
            ColorPicker("Adjust colour", selection: colour, supportsOpacity: false).typeStyle(.body).foregroundStyle(t.ink)
            Toggle("Keep for the next picture", isOn: $swatch.locked)
        }
        Slab("Text on this colour", note: "WCAG normal text needs at least 4.5:1. This compares opaque text with this solid colour, not the whole picture. The suggestion doesn’t change your scene’s text.") {
            let black = PaletteLabCore.suggestsBlack(on: swatch.hex)
            sample("Black", foreground: 0, suggested: black)
            sample("White", foreground: 0xFFFFFF, suggested: !black)
        }
    }

    private func sample(_ name: String, foreground: UInt32, suggested: Bool) -> some View {
        let ratio = PaletteLabCore.contrast(swatch.hex, foreground), shape = RoundedRectangle(cornerRadius: min(t.tileRadius, 10), style: .continuous)
        return HStack(spacing: 14) {
            Text("Aa").typeStyle(.headline).foregroundStyle(Color(hex: foreground)).frame(width: 64, height: 44)
                .background(Color(hex: swatch.hex), in: shape).overlay { shape.strokeBorder(t.ink.opacity(0.18), lineWidth: 1) }.accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(suggested ? "\(name) text, suggested" : "\(name) text").typeStyle(.body).foregroundStyle(t.ink)
                Text(ratio >= 4.5 ? "Meets the target" : "Below the target").typeStyle(.sub).foregroundStyle(t.ink2)
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            // Rounded down, so 4.499 never reads as the 4.5 it falls short of.
            Text("\(ratio, format: .number.precision(.fractionLength(2)).rounded(rule: .down)):1").typeStyle(.headline).monospacedDigit().foregroundStyle(t.ink)
        }
        .accessibilityElement(children: .combine)
    }

    private var colour: Binding<Color> {
        Binding(get: { Color(hex: swatch.hex) }, set: { newValue in
            let c = newValue.resolve(in: environment)
            func byte(_ value: Float) -> UInt32 { UInt32((min(1, max(0, value)) * 255).rounded()) }
            let hex = byte(c.red) << 16 | byte(c.green) << 8 | byte(c.blue)
            if hex != swatch.hex { swatch = LabSwatch(hex: hex, origin: .adjusted, locked: true) }
        })
    }
}
