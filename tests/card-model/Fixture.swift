import Foundation

// Checks the card design model without a screen: presets, the starter, and that every layer kind
// (text, symbol, shape, picture) survives a save and reopen with its picture bytes intact.
@main
struct CardModelFixture {
    static func main() throws {
        // Canvas presets, including the AirCard size (1536 × 969).
        precondition(CardCanvas(.airCard).width == 1536 && CardCanvas(.airCard).height == 969, "AirCard size")
        precondition(CardCanvas(.wide).aspect == 1.6, "Wide aspect")
        precondition(CardCanvas(width: 10, height: 10).width == 64, "Canvas floor")
        precondition(CardCanvas(width: 99_999, height: 10).width == 8192, "Canvas ceiling")
        precondition(CardCanvas(.airCard).matchedPreset == .airCard, "Preset match")
        precondition(CardCanvas(width: 1537, height: 969).matchedPreset == nil, "Custom size has no preset")

        // The starter opens on an AirCard with a title and caption.
        let starter = CardDocument.starter()
        precondition(starter.canvas.matchedPreset == .airCard, "Starter is AirCard")
        precondition(starter.layers.count == 2 && starter.layers[0].type == .text, "Starter layers")
        precondition(starter.layers[0].text?.string == "Field Notes", "Starter title")

        // A document with every layer kind round-trips through JSON, picture bytes included.
        var doc = starter
        doc.background = CardPalettes.option("ember")!.fill
        doc.layers.append(.symbol(CardSymbol(name: "bolt.fill", size: 0.2, color: RGBA(hex: 0xFFD54A), weight: .bold)))
        doc.layers.append(.shape(CardShapeLayer(form: .capsule, fill: .solid(RGBA(hex: 0x000000, a: 0.3)), width: 0.5, height: 0.14)))
        let assetID = UUID()
        doc.layers.append(.image(CardImageLayer(assetID: assetID, fill: true, zoom: 1.2)))
        doc.assets[assetID.uuidString] = Data([0x89, 0x50, 0x4E, 0x47])
        doc.layers[1].transform.opacity = 0.8
        doc.layers[1].visible = false

        let data = try JSONEncoder().encode(doc)
        let back = try JSONDecoder().decode(CardDocument.self, from: data)
        precondition(back == doc, "Round-trip equal")
        precondition(back.assets[assetID.uuidString] == Data([0x89, 0x50, 0x4E, 0x47]), "Picture bytes kept")
        precondition(back.layers.contains { $0.type == .image && $0.image?.fill == true }, "Picture layer kept")
        precondition(back.layers.contains { $0.type == .symbol && $0.symbol?.name == "bolt.fill" }, "Symbol kept")
        precondition(!back.layers[1].visible, "Visibility kept")
        // The structure compares equal; dropping a picture's bytes does not change it.
        var noBytes = back; noBytes.assets = [:]
        precondition(noBytes.structure == back.structure, "Structure ignores picture bytes")

        // Pruning drops bytes no layer points at any more.
        var pruned = doc
        pruned.layers.removeAll { $0.type == .image }
        pruned.pruneAssets()
        precondition(pruned.assets.isEmpty, "Pruned unused picture bytes")

        // Palettes: a broad catalogue, each with a colour, ids unique.
        precondition(CardPalettes.all.count >= 8, "Palette count")
        precondition(Set(CardPalettes.all.map { $0.id }).count == CardPalettes.all.count, "Palette ids unique")
        precondition(CardPalettes.all.allSatisfy { !$0.colors.isEmpty }, "Palettes have colours")

        print("PASS: card model presets, starter, every layer kind round-trips with picture bytes")
    }
}
