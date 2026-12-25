import SwiftUI
import UniformTypeIdentifiers

private enum CardPalette: String, CaseIterable {
    case dune = "Dune", fjord = "Fjord", iris = "Iris"
    var colors: [Color] {
        switch self {
        case .dune: [Color(hex: 0xB4573F), Color(hex: 0x7A3B43), Color(hex: 0x302C41)]
        case .fjord: [Color(hex: 0x1C7F78), Color(hex: 0x18555F), Color(hex: 0x182C49)]
        case .iris: [Color(hex: 0x7550B8), Color(hex: 0x4B3485), Color(hex: 0x20213B)]
        }
    }
}

/// The artwork itself, at any size. Its type is part of the picture, so it scales with the card and not with the text size.
private struct StudioCardFace: View {
    let title: String, caption: String, palette: CardPalette, image: CGImage?, zoom: Double, x: Double, y: Double, motif: Bool

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width, h = proxy.size.height
            ZStack(alignment: .bottomLeading) {
                LinearGradient(colors: palette.colors, startPoint: .topLeading, endPoint: .bottomTrailing)
                if let image {
                    let scale = max(w / CGFloat(image.width), h / CGFloat(image.height)) * zoom
                    let iw = CGFloat(image.width) * scale, ih = CGFloat(image.height) * scale
                    Image(decorative: image, scale: 1).resizable().frame(width: iw, height: ih)
                        .position(x: w / 2 + (iw - w) / 2 * x, y: h / 2 + (ih - h) / 2 * y)
                }
                if motif { contours }
                LinearGradient(colors: [.clear, .black.opacity(image == nil ? 0.22 : 0.44)], startPoint: .center, endPoint: .bottom)
                VStack(alignment: .leading, spacing: h * 0.025) {
                    Text(verbatim: title).font(.system(size: w * 0.088, weight: .semibold, design: .rounded)).lineLimit(2).minimumScaleFactor(0.48)
                    Text(verbatim: caption).font(.system(size: w * 0.035, weight: .medium)).lineLimit(2).minimumScaleFactor(0.7)
                }
                .foregroundStyle(.white).padding(w * 0.065)
            }
            .frame(width: w, height: h).clipped()
        }
    }

    private var contours: some View {
        SwiftUI.Canvas { context, size in
            for i in 0..<15 {
                let k = CGFloat(i) / 14
                var line = Path()
                line.move(to: CGPoint(x: size.width * (0.05 + k * 0.8), y: 0))
                line.addQuadCurve(to: CGPoint(x: size.width * 1.08, y: size.height * (0.26 + k * 0.7)), control: CGPoint(x: size.width * (0.88 - k * 0.24), y: size.height * (0.06 + k * 0.56)))
                context.stroke(line, with: .color(.white.opacity(0.3)), lineWidth: size.width / 540)
            }
        }
        .accessibilityHidden(true)
    }
}

/// Artwork for a card, changing on the desk as it is edited.
@MainActor struct CardArtRootView: View {
    @Environment(\.theme) private var t
    @AppStorage("card-art.title") private var title = "Field Notes"
    @AppStorage("card-art.subtitle") private var caption = "No. 01  /  Dusk series"
    @AppStorage("card-art.palette") private var palette = CardPalette.iris
    @AppStorage("card-art.motif") private var motif = true
    @State private var image: CGImage?
    @State private var zoom = 1.0
    @State private var x = 0.0
    @State private var y = 0.0
    @State private var picking = false
    @State private var exporting = false
    @State private var busy = false
    @State private var exported = false
    @State private var pictureProblem: String?
    @State private var exportProblem: String?
    @State private var doc: StudioDataDocument?

    private static let size = CGSize(width: 1600, height: 1000)
    private var face: some View { StudioCardFace(title: String(title.prefix(64)), caption: String(caption.prefix(100)), palette: palette, image: image, zoom: zoom, x: x, y: y, motif: motif) }

    var body: some View {
        Page("Cards", second: "Artwork for a card, 1600 × 1000 pixels.", hue: .mint, desk: 112) {
            VStack(alignment: .leading, spacing: 14) {
                face.aspectRatio(1.6, contentMode: .fit).workSurface()
                    .accessibilityElement(children: .ignore).accessibilityLabel("Card artwork preview").accessibilityValue("\(title), \(caption)")
                NoteText("A design file only. This does not issue a Wallet pass or change an Apple Pay card.")
            }
            colours
            Slab("Words") {
                FieldRow("Title", hint: left(64, title)) {
                    TextField("Title", text: $title, prompt: Text("Title").foregroundStyle(t.ink2)).onChange(of: title) { _, value in if value.count > 64 { title = String(value.prefix(64)) } }
                }
                FieldRow("Caption", hint: left(100, caption)) {
                    TextField("Caption", text: $caption, prompt: Text("Caption").foregroundStyle(t.ink2)).onChange(of: caption) { _, value in if value.count > 100 { caption = String(value.prefix(100)) } }
                }
            }
            picture
        }
        .pinned {
            if let exportProblem { Notice(.problem, "Not exported", detail: exportProblem).outcome() }
            if exported { BarNote("Exported. Your phone’s cards haven’t changed.") }
            Button("Export PNG") { export() }.buttonStyle(PrimaryButtonStyle()).disabled(busy)
        }
        .animation(Motion.settle, value: image == nil)
        .animation(Motion.settle, value: exported)
        .fileImporter(isPresented: $picking, allowedContentTypes: [.image], onCompletion: open)
        .fileExporter(isPresented: $exporting, document: doc, contentType: .png, defaultFilename: "Assay-card-art.png") { result in
            doc = nil
            switch result {
            case .success: exported = true; exportProblem = nil
            case .failure(let error): if (error as NSError).code != NSUserCancelledError { exportProblem = "Export failed. Try another folder." }
            }
        }
        // Whatever was exported is no longer what is on the desk.
        .onChange(of: design) { exported = false; exportProblem = nil }
        .onAppear(perform: preview)
    }

    private struct Design: Equatable { let title: String, caption: String, palette: CardPalette, motif: Bool, picture: Bool, zoom: Double, x: Double, y: Double }
    private var design: Design { Design(title: title, caption: caption, palette: palette, motif: motif, picture: image != nil, zoom: zoom, x: x, y: y) }

    /// Counts down only near the end, when it matters.
    private func left(_ limit: Int, _ text: String) -> String? { text.count > limit - 12 ? "\(max(0, limit - text.count).of("character")) left" : nil }

    // MARK: Colours

    private var colours: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle("Colours")
            let covered = image.map { !$0.hasClearParts } ?? false
            HStack(alignment: .top, spacing: 12) { ForEach(CardPalette.allCases, id: \.self) { choice($0) } }
                .disabled(covered).opacity(covered ? 0.45 : 1)
            Slab(note: image == nil ? nil : covered ? "Your picture covers the colours. Remove it to see them." : "The colours show wherever your picture is clear.") { Toggle("Contour lines", isOn: $motif) }
        }
    }

    private func choice(_ option: CardPalette) -> some View {
        let selected = palette == option, shape = RoundedRectangle(cornerRadius: min(12, t.tileRadius), style: .continuous)
        return Button { withAnimation(Motion.settle) { palette = option }; Haptics.selection() } label: {
            VStack(spacing: 7) {
                StudioCardFace(title: "", caption: "", palette: option, image: nil, zoom: 1, x: 0, y: 0, motif: motif).aspectRatio(1.6, contentMode: .fit)
                    .clipShape(shape).padding(4)
                    .overlay { RoundedRectangle(cornerRadius: min(12, t.tileRadius) + 4, style: .continuous).strokeBorder(selected ? t.ink : .clear, lineWidth: 2) }
                HStack(spacing: 4) {
                    if selected { Image(systemName: "checkmark").font(.footnote.weight(.bold)) }
                    Text(option.rawValue).typeStyle(.sub).fontWeight(selected ? .semibold : nil)
                }
                .foregroundStyle(t.ink)
            }
        }
        .buttonStyle(CardButtonStyle())
        .accessibilityElement(children: .ignore).accessibilityLabel("\(option.rawValue) colours").accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }

    // MARK: Picture

    private var picture: some View {
        Slab("Picture", note: "Selected artwork is downsampled locally and used only in this editing session.") {
            if busy {
                WorkingRow("Opening the picture")
            } else if let image {
                RowAction("Your picture", detail: "Fills the card. Anything outside is cropped.", verb: "Replace") { picking = true }
                // How far the picture can travel depends on its shape and the zoom.
                let card = Self.size.width / Self.size.height, shape = CGFloat(image.width) / CGFloat(image.height)
                slider("Zoom", "\(zoom.formatted(.number.precision(.fractionLength(1))))×", $zoom, 1...3)
                slider("Left and right", nil, $x, -1...1, moves: zoom * max(1, shape / card) > 1.005)
                slider("Up and down", nil, $y, -1...1, moves: zoom * max(1, card / shape) > 1.005)
                RowAction("Go back to the colours", verb: "Remove") { withAnimation(Motion.settle) { self.image = nil }; reframe() }
            } else {
                RowAction("Use a picture", detail: "From Files, up to 20 MB", glyph: .symbol("photo"), verb: "Choose") { picking = true }
            }
            if let pictureProblem { Notice(.problem, "Picture not opened", detail: pictureProblem).outcome() }
        }
    }

    private func slider(_ name: String, _ value: String?, _ amount: Binding<Double>, _ range: ClosedRange<Double>, moves: Bool = true) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(name).typeStyle(.body).foregroundStyle(moves ? t.ink : t.ink2)
                Spacer(minLength: 8)
                if let shown = moves ? value : "Zoom in first" { Text(shown).typeStyle(.sub).foregroundStyle(t.ink2).monospacedDigit() }
            }
            .accessibilityHidden(true)
            Slider(value: amount, in: range).tint(t.ink).disabled(!moves).accessibilityLabel(name).accessibilityHint(moves ? "" : "Zoom in first")
        }
    }

    private func reframe() { zoom = 1; x = 0; y = 0 }

    private func open(_ result: Result<URL, Error>) {
        pictureProblem = result.refusal
        guard case .success(let url) = result else { return }
        busy = true
        Task {
            defer { busy = false }
            do {
                image = try await Task.detached(priority: .userInitiated) { try StudioArtwork.readImage(url) }.value
                reframe(); exported = false
            } catch { pictureProblem = "Pick a supported image of up to 20 MB." }
        }
    }

    private func export() {
        exportProblem = nil; exported = false
        let renderer = ImageRenderer(content: face.frame(width: Self.size.width, height: Self.size.height).environment(\.layoutDirection, .leftToRight))
        renderer.scale = 1; renderer.isOpaque = true
        guard let rendered = renderer.cgImage, let png = try? StudioArtwork.png(rendered) else { exportProblem = "Assay couldn’t draw the artwork. Try again."; return }
        doc = StudioDataDocument(png); exporting = true
    }

    /// CI only: a picture on the card, from the bundled sample.
    private func preview() {
        guard AssayPreviewArguments.state("card-picture"), image == nil, let url = Bundle.main.url(forResource: "AssayCanvasSample", withExtension: "zip"),
              let index = try? CanvasArchive.inspect(url), let name = index.images.last, let data = try? CanvasArchive.asset(url, name) else { return }
        image = try? StudioArtwork.readBytes(data); zoom = 1.4
    }
}
