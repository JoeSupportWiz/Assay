import SwiftUI
import UIKit
import UniformTypeIdentifiers

// The card designer: build a design out of layers — words, symbols, shapes and pictures — arrange and
// restyle each one, bring in a picture (an AirCard crop fits exactly), then export a PNG or save the
// design to reopen later. A design file only: Assay never installs anything to Wallet or Apple Pay.
@MainActor struct CardArtRootView: View {
    @Environment(\.theme) private var t
    @State private var doc = CardDocument.starter()
    @State private var images: [UUID: CGImage] = [:]
    @State private var selected: UUID?
    @State private var dragBase: CardTransform?

    @State private var pickingPicture = false
    @State private var pictureTarget: UUID?
    @State private var pictureFill = true
    @State private var exportingPNG = false
    @State private var savingDesign = false
    @State private var openingDesign = false
    @State private var pngDoc: StudioDataDocument?
    @State private var designDoc: StudioDataDocument?
    @State private var busy = false
    @State private var exported = false
    @State private var problem: String?

    private var aspect: Double { doc.canvas.aspect }
    private var selectedLayer: CardLayer? { selected.flatMap { id in doc.layers.first { $0.id == id } } }

    var body: some View {
        Page("Cards", second: second, hue: .mint, desk: 112) {
            preview
            NoteText("A design file only. This does not issue a Wallet pass or change an Apple Pay card.")
            CardLayerList(doc: $doc, selected: $selected, busy: busy,
                          add: addLayer, addPicture: { startPicture(fill: true, target: nil) }, move: move, hide: toggleHidden)
            if let layer = selectedLayer {
                CardLayerEditor(doc: $doc, images: images, layerID: layer.id,
                                replacePicture: { startPicture(fill: layer.image?.fill ?? false, target: layer.id) },
                                duplicate: { duplicate(layer.id) }, remove: { deleteLayer(layer.id) })
            } else {
                Slab(note: "Tap a layer above to edit it, then drag it on the card to move it.") { EmptyRowHint() }
            }
            CardBackgroundEditor(background: $doc.background)
            CardCanvasEditor(canvas: $doc.canvas)
            fileSection
            if let problem { Slab { Notice(.problem, "Something went wrong", detail: problem).outcome() } }
        }
        .pinned {
            if exported { BarNote("Exported. Your phone’s cards haven’t changed.") }
            Button(busy ? "Working…" : "Export PNG") { exportPNG() }.buttonStyle(PrimaryButtonStyle()).disabled(busy)
        }
        .animation(Motion.settle, value: selected)
        .animation(Motion.settle, value: exported)
        .fileImporter(isPresented: $pickingPicture, allowedContentTypes: [.image], onCompletion: picturePicked)
        .fileImporter(isPresented: $openingDesign, allowedContentTypes: [.json], onCompletion: designPicked)
        .fileExporter(isPresented: $exportingPNG, document: pngDoc, contentType: .png, defaultFilename: fileStem + ".png") { result in
            pngDoc = nil
            if case .failure(let e) = result, (e as NSError).code != NSUserCancelledError { problem = "Export failed. Try another folder." }
            else if case .success = result { exported = true }
        }
        .fileExporter(isPresented: $savingDesign, document: designDoc, contentType: .json, defaultFilename: fileStem + ".assaycard.json") { result in
            designDoc = nil
            if case .failure(let e) = result, (e as NSError).code != NSUserCancelledError { problem = "The design couldn’t be saved there. Try another folder." }
        }
        .onChange(of: doc.structure) { exported = false }
        .onAppear(perform: previewSetup)
    }

    private var second: String {
        let n = doc.layers.count
        return "\(doc.canvas.width) × \(doc.canvas.height) pixels, \(n == 0 ? "no layers" : n.of("layer"))."
    }

    private var fileStem: String {
        let base = doc.meta.title.trimmingCharacters(in: .whitespacesAndNewlines)
        return base.isEmpty ? "Assay-card" : base
    }

    // MARK: Preview

    private var preview: some View {
        VStack(alignment: .leading, spacing: 10) {
            GeometryReader { proxy in
                CardFace(document: doc, images: images)
                    .frame(width: proxy.size.width, height: proxy.size.height)
                    .workSurface()
                    .contentShape(Rectangle())
                    .gesture(dragGesture(size: proxy.size), including: selected == nil ? .subviews : .all)
                    .opacity(busy ? 0.6 : 1)
            }
            .aspectRatio(aspect, contentMode: .fit).frame(maxWidth: .infinity)
            .accessibilityElement(children: .ignore).accessibilityLabel("Card preview").accessibilityValue(doc.meta.title)
            if selected != nil { Text("Drag the card to move the selected layer.").typeStyle(.sub).foregroundStyle(t.ink2) }
        }
    }

    private func dragGesture(size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 4)
            .onChanged { v in
                guard let id = selected, let i = doc.layers.firstIndex(where: { $0.id == id }), size.width > 0, size.height > 0 else { return }
                if dragBase == nil { dragBase = doc.layers[i].transform }
                guard let base = dragBase else { return }
                doc.layers[i].transform.x = min(1, max(0, base.x + v.translation.width / size.width))
                doc.layers[i].transform.y = min(1, max(0, base.y + v.translation.height / size.height))
            }
            .onEnded { _ in if dragBase != nil { dragBase = nil; Haptics.selection() } }
    }

    // MARK: File actions

    private var fileSection: some View {
        Slab("This design", note: "A saved design is a single file holding its words, layers and pictures. Export turns the current design into a PNG you keep in Files.") {
            FieldRow("Name") {
                TextField("Name", text: $doc.meta.title, prompt: Text("Untitled card").foregroundStyle(t.ink2))
                    .onChange(of: doc.meta.title) { _, v in if v.count > 60 { doc.meta.title = String(v.prefix(60)) } }
            }
            RowAction("Save design", detail: "To reopen and keep editing", verb: "Save") { saveDesign() }.disabled(busy)
            RowAction("Open a design", detail: "An .assaycard.json you saved before", verb: "Open") { openingDesign = true }.disabled(busy)
            RowRemove("Start a new design", asking: RowQuestion(title: "Start over?", message: "This clears the current design. Save it first if you want to keep it.", verb: "New design")) { newDesign() }
        }
    }

    private func newDesign() { doc = .starter(); images = [:]; selected = nil; exported = false; problem = nil }

    private func addLayer(_ type: CardLayerType) {
        var layer: CardLayer
        switch type {
        case .text: layer = .text(CardText(string: "New text", fontSize: 0.06, align: .centre), name: "Text")
        case .symbol: layer = .symbol(CardSymbol(name: "star.fill", size: 0.16))
        case .shape: layer = .shape(CardShapeLayer(fill: CardPalettes.option("slate")!.fill))
        case .image: startPicture(fill: false, target: nil); return
        }
        layer.transform = CardTransform(x: 0.5, y: 0.5)
        doc.layers.append(layer); selected = layer.id; Haptics.selection()
    }

    private func duplicate(_ id: UUID) {
        guard let layer = doc.layers.first(where: { $0.id == id }) else { return }
        var copy = layer; copy.id = UUID(); copy.name += " copy"
        copy.transform.x = min(1, copy.transform.x + 0.04); copy.transform.y = min(1, copy.transform.y + 0.04)
        if let i = doc.layers.firstIndex(where: { $0.id == id }) { doc.layers.insert(copy, at: i + 1) }
        selected = copy.id
    }

    private func deleteLayer(_ id: UUID) {
        doc.layers.removeAll { $0.id == id }; doc.pruneAssets()
        images = images.filter { key, _ in doc.assets[key.uuidString] != nil }
        if selected == id { selected = nil }
    }

    private func move(_ id: UUID, up: Bool) {
        guard let i = doc.layers.firstIndex(where: { $0.id == id }) else { return }
        let j = up ? i + 1 : i - 1   // up in the stack = later in the array = drawn in front
        guard doc.layers.indices.contains(j) else { return }
        doc.layers.swapAt(i, j); Haptics.selection()
    }

    private func toggleHidden(_ id: UUID) {
        guard let i = doc.layers.firstIndex(where: { $0.id == id }) else { return }
        doc.layers[i].visible.toggle()
    }

    // MARK: Pictures

    private func startPicture(fill: Bool, target: UUID?) { pictureFill = fill; pictureTarget = target; pickingPicture = true }

    private func picturePicked(_ result: Result<URL, Error>) {
        if let refusal = result.refusal { problem = refusal }
        guard case .success(let url) = result else { return }
        busy = true; problem = nil
        let target = pictureTarget, fill = pictureFill
        Task {
            defer { busy = false }
            do {
                let cg = try await Task.detached(priority: .userInitiated) { try StudioArtwork.readImage(url, pixels: 2304) }.value
                let png = try StudioArtwork.png(cg)
                if let target, let i = doc.layers.firstIndex(where: { $0.id == target }), let im = doc.layers[i].image {
                    images[im.assetID] = cg; doc.assets[im.assetID.uuidString] = png
                } else {
                    let id = UUID()
                    let layer = CardLayer.image(CardImageLayer(assetID: id, fill: fill), name: fileName(url))
                    images[id] = cg; doc.assets[id.uuidString] = png
                    if fill { doc.layers.insert(layer, at: 0) } else { doc.layers.append(layer) }
                    selected = layer.id
                }
                doc.pruneAssets(); exported = false
            } catch { problem = "Pick a supported image of up to 20 MB." }
        }
    }

    private func fileName(_ url: URL) -> String { String(url.deletingPathExtension().lastPathComponent.prefix(24)) }

    private func exportPNG() {
        problem = nil; exported = false
        let canvas = doc.canvas
        let content = CardFace(document: doc, images: images)
            .frame(width: CGFloat(canvas.width), height: CGFloat(canvas.height)).environment(\.layoutDirection, .leftToRight)
        let renderer = ImageRenderer(content: content); renderer.scale = 1; renderer.isOpaque = true
        guard let cg = renderer.cgImage, let png = try? StudioArtwork.png(cg) else { problem = "Assay couldn’t draw the artwork. Try again."; return }
        pngDoc = StudioDataDocument(png); exportingPNG = true
    }

    private func saveDesign() {
        problem = nil
        var d = doc; d.pruneAssets()
        guard let data = try? JSONEncoder().encode(d) else { problem = "The design couldn’t be prepared."; return }
        designDoc = StudioDataDocument(data); savingDesign = true
    }

    private func designPicked(_ result: Result<URL, Error>) {
        if let refusal = result.refusal { problem = refusal }
        guard case .success(let url) = result else { return }
        busy = true; problem = nil
        Task {
            defer { busy = false }
            do {
                let (loaded, imgs) = try await Task.detached(priority: .userInitiated) { () -> (CardDocument, [UUID: CGImage]) in
                    let scoped = url.startAccessingSecurityScopedResource(); defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                    let data = try Data(contentsOf: url)
                    guard data.count < 40_000_000 else { throw CardOpenError.tooBig }
                    let doc = try JSONDecoder().decode(CardDocument.self, from: data)
                    var imgs: [UUID: CGImage] = [:]
                    for (key, bytes) in doc.assets { if let id = UUID(uuidString: key), let cg = try? StudioArtwork.readBytes(bytes, pixels: 2304) { imgs[id] = cg } }
                    return (doc, imgs)
                }.value
                doc = loaded; images = imgs; selected = nil; exported = false
            } catch { problem = "That is not an Assay card design, or it could not be read." }
        }
    }

    /// CI only: a richer card for the screenshot — a full-bleed picture and a symbol on the starter.
    private func previewSetup() {
        guard AssayPreviewArguments.state("card-picture"), doc.layers.count == 2,
              let url = Bundle.main.url(forResource: "AssayCanvasSample", withExtension: "zip"),
              let index = try? CanvasArchive.inspect(url), let name = index.images.last,
              let data = try? CanvasArchive.asset(url, name), let cg = try? StudioArtwork.readBytes(data, pixels: 1600) else { return }
        let id = UUID()
        images[id] = cg; doc.assets[id.uuidString] = (try? StudioArtwork.png(cg)) ?? Data()
        doc.layers.insert(.image(CardImageLayer(assetID: id, fill: true, zoom: 1.1), name: "Picture"), at: 0)
        var badge = CardLayer.symbol(CardSymbol(name: "leaf.fill", size: 0.12, color: RGBA(hex: 0xFFE08A)))
        badge.transform = CardTransform(x: 0.12, y: 0.14)
        doc.layers.append(badge)
    }
}

private enum CardOpenError: Error { case tooBig }

// MARK: - Layer list

private struct CardLayerList: View {
    @Environment(\.theme) private var t
    @Binding var doc: CardDocument
    @Binding var selected: UUID?
    let busy: Bool
    let add: (CardLayerType) -> Void, addPicture: () -> Void, move: (UUID, Bool) -> Void, hide: (UUID) -> Void

    var body: some View {
        Slab("Layers", note: doc.layers.isEmpty ? "Add a layer to begin." : "Front to back. Tap one to edit it.") {
            ForEach(doc.layers.reversed()) { layer in row(layer) }
            Divider().overlay(t.edge(0.1)).padding(.vertical, 2)
            Menu {
                Button { add(.text) } label: { Label("Text", systemImage: "textformat") }
                Button { add(.symbol) } label: { Label("Symbol", systemImage: "star") }
                Button { add(.shape) } label: { Label("Shape", systemImage: "square.on.circle") }
                Button { addPicture() } label: { Label("Picture", systemImage: "photo") }
            } label: {
                HStack(spacing: 8) { Image(systemName: "plus.circle.fill"); Text("Add a layer").fontWeight(.semibold) }
                    .typeStyle(.body).foregroundStyle(t.ink)
            }
            .disabled(busy).padding(.vertical, 2)
        }
    }

    private func row(_ layer: CardLayer) -> some View {
        let isSel = layer.id == selected
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        return HStack(spacing: 10) {
            Button { selected = isSel ? nil : layer.id; Haptics.selection() } label: {
                HStack(spacing: 10) {
                    Image(systemName: layer.glyph).font(.footnote.weight(.semibold)).foregroundStyle(t.ink).frame(width: 22)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(verbatim: layer.name).typeStyle(.body).foregroundStyle(layer.visible ? t.ink : t.ink2).lineLimit(1)
                        Text(subtitle(layer)).typeStyle(.note).foregroundStyle(t.ink2).lineLimit(1)
                    }
                    Spacer(minLength: 4)
                }.contentShape(Rectangle())
            }.buttonStyle(.plain)
            iconButton(layer.visible ? "eye" : "eye.slash", label: layer.visible ? "Hide" : "Show") { hide(layer.id) }
            iconButton("chevron.up", label: "Bring forward", dim: layer.id == doc.layers.last?.id) { move(layer.id, true) }
            iconButton("chevron.down", label: "Send back", dim: layer.id == doc.layers.first?.id) { move(layer.id, false) }
        }
        .padding(8)
        .background(isSel ? t.ink.opacity(0.06) : .clear, in: shape)
        .overlay { shape.strokeBorder(isSel ? t.ink.opacity(0.4) : .clear, lineWidth: 1.5) }
    }

    private func iconButton(_ name: String, label: String, dim: Bool = false, _ action: @escaping () -> Void) -> some View {
        Button(action: { action() }) { Image(systemName: name).font(.footnote.weight(.semibold)).frame(width: 30, height: 30) }
            .buttonStyle(.plain).foregroundStyle(dim ? t.ink2.opacity(0.4) : t.ink2).disabled(dim).accessibilityLabel("\(label), \(name)")
    }

    private func subtitle(_ layer: CardLayer) -> String {
        switch layer.type {
        case .text: return "Text" + (layer.visible ? "" : " · hidden")
        case .symbol: return (layer.symbol?.name ?? "Symbol") + (layer.visible ? "" : " · hidden")
        case .shape: return (layer.shape?.form.title ?? "Shape") + (layer.visible ? "" : " · hidden")
        case .image: return ((layer.image?.fill ?? false) ? "Picture, full bleed" : "Picture") + (layer.visible ? "" : " · hidden")
        }
    }
}

private struct EmptyRowHint: View {
    @Environment(\.theme) private var t
    var body: some View { Text("No layer selected.").typeStyle(.body).foregroundStyle(t.ink2) }
}

// MARK: - Layer editor

private struct CardLayerEditor: View {
    @Binding var doc: CardDocument
    let images: [UUID: CGImage]
    let layerID: UUID
    let replacePicture: () -> Void, duplicate: () -> Void, remove: () -> Void

    private var index: Int? { doc.layers.firstIndex { $0.id == layerID } }

    var body: some View {
        if let i = index {
            let bind = $doc.layers[i]
            Slab(bind.wrappedValue.name.isEmpty ? "Layer" : bind.wrappedValue.name) {
                FieldRow("Layer name") { TextField("Layer name", text: bind.name) }
                switch bind.wrappedValue.type {
                case .text: if bind.wrappedValue.text != nil { CardTextControls(text: Binding(bind.text)!) }
                case .symbol: if bind.wrappedValue.symbol != nil { CardSymbolControls(symbol: Binding(bind.symbol)!) }
                case .shape: if bind.wrappedValue.shape != nil { CardShapeControls(shape: Binding(bind.shape)!) }
                case .image: if bind.wrappedValue.image != nil { CardImageControls(image: Binding(bind.image)!, present: images[bind.wrappedValue.image!.assetID] != nil, replace: replacePicture) }
                }
                CardPlacement(transform: bind.transform, showPosition: !(bind.wrappedValue.image?.fill ?? false))
                HStack(spacing: 10) {
                    Button("Duplicate", action: duplicate).buttonStyle(SmallButtonStyle())
                    Button("Delete", role: .destructive, action: remove).buttonStyle(SmallButtonStyle(tone: .quiet))
                }.padding(.top, 4)
            }
        }
    }
}

private struct CardTextControls: View {
    @Environment(\.theme) private var t
    @Binding var text: CardText
    var body: some View {
        FieldRow("Words") {
            TextField("Words", text: $text.string, prompt: Text("Words").foregroundStyle(t.ink2), axis: .vertical).lineLimit(1...4)
        }
        CardSlider(title: "Size", value: $text.fontSize, range: 0.02...0.2, display: { "\(Int($0 * 1000))" })
        PickerRow("Weight", selection: $text.weight) { ForEach(CardFontWeight.allCases) { Text($0.title).tag($0) } }
        PickerRow("Typeface", selection: $text.design) { ForEach(CardFontDesign.allCases) { Text($0.title).tag($0) } }
        PickerRow("Alignment", selection: $text.align) { ForEach(CardAlign.allCases) { Text($0.title).tag($0) } }
        CardColorRow(title: "Colour", rgba: $text.color)
        CardSlider(title: "Text width", value: $text.boxWidth, range: 0.2...1, display: { "\(Int($0 * 100))%" })
        Stepper("Lines: \(text.lineLimit)", value: $text.lineLimit, in: 1...6).typeStyle(.body)
        Toggle("Shadow", isOn: $text.shadow)
    }
}

private struct CardSymbolControls: View {
    @Binding var symbol: CardSymbol
    var body: some View {
        CardSymbolPicker(name: $symbol.name)
        CardSlider(title: "Size", value: $symbol.size, range: 0.04...0.6, display: { "\(Int($0 * 100))%" })
        PickerRow("Weight", selection: $symbol.weight) { ForEach(CardFontWeight.allCases) { Text($0.title).tag($0) } }
        CardColorRow(title: "Colour", rgba: $symbol.color)
        Toggle("Shadow", isOn: $symbol.shadow)
    }
}

private struct CardShapeControls: View {
    @Binding var shape: CardShapeLayer
    var body: some View {
        PickerRow("Form", selection: $shape.form) { ForEach(CardShapeLayer.Form.allCases) { Text($0.title).tag($0) } }
        CardFillControls(fill: $shape.fill)
        CardSlider(title: "Width", value: $shape.width, range: 0.05...1, display: { "\(Int($0 * 100))%" })
        if shape.form != .line { CardSlider(title: "Height", value: $shape.height, range: 0.03...1, display: { "\(Int($0 * 100))%" }) }
        if shape.form == .rectangle { CardSlider(title: "Corner", value: $shape.corner, range: 0...0.5, display: { "\(Int($0 * 100))%" }) }
        Toggle("Outline only", isOn: $shape.strokeOnly)
        if shape.strokeOnly || shape.form == .line { CardSlider(title: "Line width", value: $shape.strokeWidth, range: 0.002...0.06, display: { "\(Int($0 * 1000))" }) }
    }
}

private struct CardImageControls: View {
    @Environment(\.theme) private var t
    @Binding var image: CardImageLayer
    let present: Bool
    let replace: () -> Void
    var body: some View {
        if !present { Text("The picture isn’t loaded. Replace it to bring it back.").typeStyle(.sub).foregroundStyle(t.ink2) }
        Toggle("Fill the card", isOn: $image.fill)
        if image.fill {
            CardSlider(title: "Zoom", value: $image.zoom, range: 1...3, display: { "\($0.formatted(.number.precision(.fractionLength(1))))×" })
            CardSlider(title: "Left and right", value: $image.offsetX, range: -1...1)
            CardSlider(title: "Up and down", value: $image.offsetY, range: -1...1)
        } else {
            CardSlider(title: "Width", value: $image.width, range: 0.1...1, display: { "\(Int($0 * 100))%" })
            CardSlider(title: "Corner", value: $image.corner, range: 0...0.5, display: { "\(Int($0 * 100))%" })
        }
        RowAction("Your picture", detail: "Fills from the chosen image. Anything outside is cropped.", verb: "Replace") { replace() }
    }
}

// MARK: - Background and canvas

private struct CardBackgroundEditor: View {
    @Binding var background: CardFill
    var body: some View {
        Slab("Background") {
            CardPaletteGrid(fill: $background)
            CardFillControls(fill: $background, title: nil)
        }
    }
}

private struct CardCanvasEditor: View {
    @Environment(\.theme) private var t
    @Binding var canvas: CardCanvas
    var body: some View {
        Slab("Size", note: "Fractions keep every layer in place when the size changes. AirCard crops to 1536 × 969.") {
            PickerRow("Preset", selection: Binding(get: { canvas.matchedPreset ?? .airCard }, set: { canvas = CardCanvas($0) })) {
                ForEach(CardCanvas.Preset.allCases) { p in Text("\(p.title) · \(p.size.width)×\(p.size.height)").tag(p) }
            }
            ValueRow("Current", "\(canvas.width) × \(canvas.height) pixels")
        }
    }
}

// MARK: - Fill controls (shared by shapes and the background)

private struct CardFillControls: View {
    @Binding var fill: CardFill
    var title: String? = "Fill"
    var body: some View {
        if let title { SectionTitle(title) }
        Toggle("Gradient", isOn: Binding(get: { fill.kind == .gradient }, set: { fill.kind = $0 ? .gradient : .solid; if $0 && fill.colors.count < 2 { fill.colors.append(fill.primary.clamped) } }))
        CardColorRow(title: fill.kind == .gradient ? "Top colour" : "Colour", rgba: colour(0))
        if fill.kind == .gradient {
            CardColorRow(title: "Bottom colour", rgba: colour(1))
            CardSlider(title: "Angle", value: $fill.angle, range: 0...360, display: { "\(Int($0))°" })
        }
    }

    private func colour(_ i: Int) -> Binding<RGBA> {
        Binding(get: { fill.colors.indices.contains(i) ? fill.colors[i] : fill.primary },
                set: { v in while fill.colors.count <= i { fill.colors.append(fill.primary) }; fill.colors[i] = v })
    }
}

private struct CardPaletteGrid: View {
    @Environment(\.theme) private var t
    @Binding var fill: CardFill
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 5)
    var body: some View {
        LazyVGrid(columns: columns, spacing: 10) {
            ForEach(CardPalettes.all) { option in
                Button { withAnimation(Motion.settle) { fill = option.fill }; Haptics.selection() } label: {
                    VStack(spacing: 5) {
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(CardFillStyle.style(option.fill)).frame(height: 34)
                            .overlay { RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(t.edge(0.14), lineWidth: 1) }
                        Text(option.name).typeStyle(.note).foregroundStyle(t.ink2).lineLimit(1)
                    }
                }.buttonStyle(.plain).accessibilityLabel("\(option.name) background")
            }
        }
    }
}

// MARK: - Small controls

private struct CardSlider: View {
    @Environment(\.theme) private var t
    let title: String
    @Binding var value: Double
    var range: ClosedRange<Double> = 0...1
    var display: ((Double) -> String)? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title).typeStyle(.body).foregroundStyle(t.ink)
                Spacer(minLength: 8)
                if let display { Text(display(value)).typeStyle(.sub).foregroundStyle(t.ink2).monospacedDigit() }
            }.accessibilityHidden(true)
            Slider(value: $value, in: range).tint(t.ink).accessibilityLabel(title).accessibilityValue(display?(value) ?? "\(Int(value * 100)) percent")
        }
    }
}

private struct CardPlacement: View {
    @Binding var transform: CardTransform
    var showPosition = true
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if showPosition {
                CardSlider(title: "Left and right", value: $transform.x, range: 0...1)
                CardSlider(title: "Up and down", value: $transform.y, range: 0...1)
            }
            CardSlider(title: "Rotation", value: $transform.rotation, range: -180...180, display: { "\(Int($0))°" })
            CardSlider(title: "Opacity", value: $transform.opacity, range: 0...1, display: { "\(Int($0 * 100))%" })
        }
    }
}

private struct CardColorRow: View {
    let title: String
    @Binding var rgba: RGBA
    var body: some View {
        ColorPicker(title, selection: Binding(get: { rgba.color }, set: { rgba = $0.rgba }), supportsOpacity: true)
            .typeStyle(.body)
    }
}

private struct CardSymbolPicker: View {
    @Environment(\.theme) private var t
    @Binding var name: String
    private static let choices = ["star.fill", "heart.fill", "bolt.fill", "sparkles", "moon.fill", "sun.max.fill",
        "cloud.fill", "leaf.fill", "flame.fill", "drop.fill", "crown.fill", "flag.fill", "bookmark.fill", "tag.fill",
        "gift.fill", "camera.fill", "music.note", "airplane", "car.fill", "pawprint.fill", "globe", "map.fill",
        "location.fill", "checkmark.seal.fill", "hexagon.fill", "circle.fill", "square.fill", "suit.heart.fill",
        "wand.and.stars", "mountain.2.fill"]
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 6)
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(Self.choices, id: \.self) { sym in
                    Button { name = sym; Haptics.selection() } label: {
                        Image(systemName: sym).font(.body).frame(maxWidth: .infinity, minHeight: 36)
                            .foregroundStyle(t.ink).background(name == sym ? t.ink.opacity(0.1) : t.card, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                            .overlay { RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(name == sym ? t.ink.opacity(0.5) : t.edge(0.1), lineWidth: name == sym ? 1.5 : 1) }
                    }.buttonStyle(.plain).accessibilityLabel(sym)
                }
            }
            FieldRow("Symbol name") {
                TextField("Symbol name", text: $name, prompt: Text("SF Symbol name").foregroundStyle(t.ink2)).textInputAutocapitalization(.never).autocorrectionDisabled()
            }
        }
    }
}

// MARK: - Colour bridge

extension Color {
    var rgba: RGBA {
        let ui = UIColor(self)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        ui.getRed(&r, green: &g, blue: &b, alpha: &a)
        return RGBA(Double(r), Double(g), Double(b), Double(a))
    }
}
