import Foundation

// A card design: a canvas, a background fill, and layers drawn back to front.
// A design file only. Assay exports a PNG you keep in Files; it never installs anything to
// Apple Wallet or changes an Apple Pay card. The model is plain data so a check can read it
// without a screen, and so a saved design is a single portable file.

// MARK: - Colour

/// A straight-sided colour, 0…1 per channel, so a design saves and reopens the same everywhere.
struct RGBA: Codable, Equatable, Hashable {
    var r: Double, g: Double, b: Double, a: Double
    init(_ r: Double, _ g: Double, _ b: Double, _ a: Double = 1) { self.r = r; self.g = g; self.b = b; self.a = a }
    init(hex: Int, a: Double = 1) {
        self.init(Double((hex >> 16) & 0xFF) / 255, Double((hex >> 8) & 0xFF) / 255, Double(hex & 0xFF) / 255, a)
    }
    var clamped: RGBA { RGBA(min(max(r, 0), 1), min(max(g, 0), 1), min(max(b, 0), 1), min(max(a, 0), 1)) }
}

// MARK: - Shared enums

enum CardAlign: String, Codable, CaseIterable, Identifiable { case leading, centre, trailing; var id: String { rawValue }
    var title: String { self == .leading ? "Left" : self == .centre ? "Centre" : "Right" } }
enum CardFontDesign: String, Codable, CaseIterable, Identifiable { case standard, rounded, serif, monospaced; var id: String { rawValue }
    var title: String { self == .standard ? "Standard" : self == .monospaced ? "Monospaced" : rawValue.capitalized } }
enum CardFontWeight: String, Codable, CaseIterable, Identifiable { case light, regular, medium, semibold, bold, heavy; var id: String { rawValue }
    var title: String { rawValue.capitalized } }

// MARK: - Fill

/// A solid colour, or a linear gradient between stops at an angle (degrees, 0 = left → right).
struct CardFill: Codable, Equatable {
    enum Kind: String, Codable { case solid, gradient }
    var kind: Kind
    var colors: [RGBA]
    var angle: Double
    init(kind: Kind = .solid, colors: [RGBA], angle: Double = 135) {
        self.kind = kind; self.colors = colors.isEmpty ? [RGBA(hex: 0x1F2430)] : colors; self.angle = angle
    }
    static func solid(_ c: RGBA) -> CardFill { CardFill(kind: .solid, colors: [c]) }
    static func gradient(_ cs: [RGBA], angle: Double = 135) -> CardFill { CardFill(kind: .gradient, colors: cs, angle: angle) }
    var primary: RGBA { colors.first ?? RGBA(hex: 0x1F2430) }
}

/// A named fill the editor offers. More options than the old three: a broad catalogue.
struct CardPaletteOption: Identifiable, Equatable {
    let id: String, name: String, colors: [RGBA]
    var fill: CardFill { CardFill(kind: colors.count > 1 ? .gradient : .solid, colors: colors, angle: 135) }
}

enum CardPalettes {
    static let all: [CardPaletteOption] = [
        .init(id: "iris",   name: "Iris",   colors: [RGBA(hex: 0x7550B8), RGBA(hex: 0x4B3485), RGBA(hex: 0x20213B)]),
        .init(id: "fjord",  name: "Fjord",  colors: [RGBA(hex: 0x1C7F78), RGBA(hex: 0x18555F), RGBA(hex: 0x182C49)]),
        .init(id: "dune",   name: "Dune",   colors: [RGBA(hex: 0xB4573F), RGBA(hex: 0x7A3B43), RGBA(hex: 0x302C41)]),
        .init(id: "ember",  name: "Ember",  colors: [RGBA(hex: 0xF0803C), RGBA(hex: 0xC0392B), RGBA(hex: 0x3A1E2B)]),
        .init(id: "forest", name: "Forest", colors: [RGBA(hex: 0x4E944F), RGBA(hex: 0x2C6E49), RGBA(hex: 0x1B3A2B)]),
        .init(id: "rose",   name: "Rose",   colors: [RGBA(hex: 0xE88FA6), RGBA(hex: 0xB85C7E), RGBA(hex: 0x3B2436)]),
        .init(id: "gold",   name: "Gold",   colors: [RGBA(hex: 0xE3B23C), RGBA(hex: 0xA9792B), RGBA(hex: 0x3A2E1E)]),
        .init(id: "slate",  name: "Slate",  colors: [RGBA(hex: 0x6B7A8F), RGBA(hex: 0x41506B), RGBA(hex: 0x222838)]),
        .init(id: "mono",   name: "Mono",   colors: [RGBA(hex: 0x2B2B2E), RGBA(hex: 0x161618)]),
        .init(id: "paper",  name: "Paper",  colors: [RGBA(hex: 0xF4EFE6), RGBA(hex: 0xDED6C6)]),
    ]
    static func option(_ id: String) -> CardPaletteOption? { all.first { $0.id == id } }
}

// MARK: - Canvas

struct CardCanvas: Codable, Equatable {
    var width: Int
    var height: Int

    enum Preset: String, Codable, CaseIterable, Identifiable {
        case airCard, wide, square, tall, story
        var id: String { rawValue }
        var title: String {
            switch self {
            case .airCard: "AirCard"
            case .wide: "Wide"
            case .square: "Square"
            case .tall: "Tall"
            case .story: "Story"
            }
        }
        var size: (width: Int, height: Int) {
            switch self {
            case .airCard: (1536, 969)   // the size AirCard crops to, ISO ID-1 card proportions
            case .wide: (1600, 1000)
            case .square: (1200, 1200)
            case .tall: (1000, 1600)
            case .story: (1080, 1920)
            }
        }
    }

    init(width: Int, height: Int) { self.width = max(64, min(8192, width)); self.height = max(64, min(8192, height)) }
    init(_ preset: Preset) { let s = preset.size; self.init(width: s.width, height: s.height) }

    var aspect: Double { Double(width) / Double(height) }
    var matchedPreset: Preset? { Preset.allCases.first { $0.size.width == width && $0.size.height == height } }
}

// MARK: - Layers

/// Where a layer sits and how it is turned, as fractions of the canvas so it survives a size change.
struct CardTransform: Codable, Equatable {
    var x: Double = 0.5        // centre, fraction of the width (0 = left edge, 1 = right edge)
    var y: Double = 0.5        // centre, fraction of the height
    var scale: Double = 1      // multiplies the layer's natural size
    var rotation: Double = 0   // degrees
    var opacity: Double = 1
}

struct CardText: Codable, Equatable {
    var string: String
    var fontSize: Double = 0.07     // fraction of canvas width
    var weight: CardFontWeight = .semibold
    var design: CardFontDesign = .rounded
    var color: RGBA = RGBA(1, 1, 1)
    var align: CardAlign = .leading
    var boxWidth: Double = 0.82     // text box width, fraction of canvas width
    var lineLimit: Int = 3
    var shadow: Bool = true
}

struct CardSymbol: Codable, Equatable {
    var name: String
    var size: Double = 0.18         // fraction of canvas width
    var color: RGBA = RGBA(1, 1, 1)
    var weight: CardFontWeight = .semibold
    var shadow: Bool = true
}

struct CardShapeLayer: Codable, Equatable {
    enum Form: String, Codable, CaseIterable, Identifiable { case rectangle, ellipse, capsule, line; var id: String { rawValue }
        var title: String { rawValue.capitalized } }
    var form: Form = .rectangle
    var fill: CardFill
    var width: Double = 0.42        // fraction of canvas width
    var height: Double = 0.24       // fraction of canvas height
    var corner: Double = 0.08       // fraction of the shorter side, for a rectangle
    var strokeOnly: Bool = false
    var strokeWidth: Double = 0.012 // fraction of canvas width
}

struct CardImageLayer: Codable, Equatable {
    var assetID: UUID
    var fill: Bool = false          // full-bleed background vs a placed picture
    var width: Double = 0.6         // placed width, fraction of canvas width
    var corner: Double = 0.04       // fraction of the placed width
    var zoom: Double = 1            // full-bleed fill zoom
    var offsetX: Double = 0         // full-bleed pan, -1…1
    var offsetY: Double = 0
}

enum CardLayerType: String, Codable, CaseIterable, Identifiable { case text, symbol, shape, image; var id: String { rawValue }
    var title: String { self == .image ? "Picture" : rawValue.capitalized }
    var glyph: String {
        switch self { case .text: "textformat"; case .symbol: "star"; case .shape: "square.on.circle"; case .image: "photo" }
    }
}

/// One layer. The flat optionals (only one is set, matching `type`) keep the whole design trivially
/// Codable on every compiler, with no enum-payload synthesis to depend on.
struct CardLayer: Codable, Equatable, Identifiable {
    var id: UUID = UUID()
    var name: String
    var type: CardLayerType
    var transform: CardTransform = CardTransform()
    var visible: Bool = true
    var text: CardText?
    var symbol: CardSymbol?
    var shape: CardShapeLayer?
    var image: CardImageLayer?

    static func text(_ t: CardText, name: String? = nil) -> CardLayer {
        CardLayer(name: name ?? String(t.string.prefix(24)).trimmed(or: "Text"), type: .text, text: t)
    }
    static func symbol(_ s: CardSymbol, name: String? = nil) -> CardLayer { CardLayer(name: name ?? s.name, type: .symbol, symbol: s) }
    static func shape(_ s: CardShapeLayer, name: String? = nil) -> CardLayer { CardLayer(name: name ?? s.form.title, type: .shape, shape: s) }
    static func image(_ i: CardImageLayer, name: String = "Picture") -> CardLayer { CardLayer(name: name, type: .image, image: i) }

    var glyph: String { type.glyph }
}

private extension String {
    func trimmed(or fallback: String) -> String {
        let s = trimmingCharacters(in: .whitespacesAndNewlines); return s.isEmpty ? fallback : s
    }
}

// MARK: - Document

struct CardMeta: Codable, Equatable { var title: String = "Untitled card" }

/// The whole design. Image bytes travel with it (keyed by asset id) so a saved .assaycard file is
/// self-contained. The structure alone — everything but `assets` — is what the editor compares to
/// know an export is stale, so a keystroke doesn't diff megabytes of picture.
struct CardDocument: Codable, Equatable {
    var schema: Int = 1
    var canvas: CardCanvas
    var background: CardFill
    var layers: [CardLayer] = []
    var meta: CardMeta = CardMeta()
    var assets: [String: Data] = [:]   // assetID.uuidString → PNG bytes

    /// Everything a render depends on except the picture bytes: used to notice edits cheaply.
    var structure: CardStructure { CardStructure(schema: schema, canvas: canvas, background: background, layers: layers, meta: meta) }

    mutating func pruneAssets() {
        let used = Set(layers.compactMap { $0.image?.assetID.uuidString })
        assets = assets.filter { used.contains($0.key) }
    }

    static func starter() -> CardDocument {
        var doc = CardDocument(canvas: CardCanvas(.airCard), background: CardPalettes.option("iris")!.fill)
        doc.meta.title = "Field Notes"
        var title = CardLayer.text(CardText(string: "Field Notes", fontSize: 0.088, weight: .semibold, align: .leading, boxWidth: 0.82, lineLimit: 2), name: "Title")
        title.transform = CardTransform(x: 0.5, y: 0.80)
        var caption = CardLayer.text(CardText(string: "No. 01 · Dusk series", fontSize: 0.034, weight: .medium, color: RGBA(0.92, 0.92, 0.95), align: .leading, boxWidth: 0.82, lineLimit: 2), name: "Caption")
        caption.transform = CardTransform(x: 0.5, y: 0.90)
        doc.layers = [title, caption]
        return doc
    }
}

/// The render-affecting part of a document, picture bytes excluded. Equatable for cheap change checks.
struct CardStructure: Equatable {
    let schema: Int
    let canvas: CardCanvas
    let background: CardFill
    let layers: [CardLayer]
    let meta: CardMeta
}
