import SwiftUI

/// Five colours as overlapping sheets of paper. The same colours always fall the same way,
/// on screen, on a planned Home Screen page and in the exported PNG.
enum ScenePaper {
    private struct Sheet { let x, y, w, h: CGFloat, colour: Int }
    private static let arrangements: [[Sheet]] = [
        [Sheet(x: -0.10, y: 0.30, w: 0.62, h: 0.95, colour: 1), Sheet(x: 0.30, y: 0.10, w: 0.90, h: 1.10, colour: 2),
         Sheet(x: 0.12, y: 0.52, w: 0.70, h: 0.80, colour: 3), Sheet(x: 0.52, y: 0.62, w: 0.70, h: 0.70, colour: 4)],
        [Sheet(x: 0.40, y: -0.12, w: 0.80, h: 0.62, colour: 1), Sheet(x: -0.12, y: 0.18, w: 0.72, h: 0.74, colour: 2),
         Sheet(x: 0.34, y: 0.40, w: 0.90, h: 0.80, colour: 3), Sheet(x: -0.05, y: 0.78, w: 0.80, h: 0.60, colour: 4)],
        [Sheet(x: -0.15, y: -0.05, w: 0.80, h: 0.55, colour: 1), Sheet(x: 0.42, y: 0.22, w: 0.75, h: 0.60, colour: 2),
         Sheet(x: -0.10, y: 0.50, w: 0.85, h: 0.55, colour: 3), Sheet(x: 0.36, y: 0.80, w: 0.85, h: 0.50, colour: 4)]
    ]

    private static func arrangement(_ hex: [UInt32]) -> [Sheet] {
        arrangements[Int(hex.reduce(UInt64(0)) { $0 + UInt64($1) } % UInt64(arrangements.count))]
    }

    /// Every sheet above the ground colour, back to front, with the index of its colour.
    static func sheets(_ hex: [UInt32], in size: CGSize) -> [(path: Path, colour: Int)] {
        guard hex.count == 5 else { return [] }
        return arrangement(hex).map { sheet in
            (Path(sheetAt: sheet.x * size.width, sheet.y * size.height, width: sheet.w * size.width, height: sheet.h * size.height, radius: size.width * 0.05), sheet.colour)
        }
    }
    /// The colour showing at one point, so text on top of it can be made readable.
    static func colour(at point: CGPoint, _ hex: [UInt32], in size: CGSize) -> UInt32 {
        guard hex.count == 5 else { return hex.first ?? 0x8A8A91 }
        let top = arrangement(hex).last { sheet in
            let x = sheet.x * size.width, width = sheet.w * size.width, across = (point.x - x) / width
            let y = sheet.y * size.height + width * Fold.slope * (1 - across)
            return (0...1).contains(across) && point.y >= y && point.y <= y + sheet.h * size.height
        }
        return hex[top?.colour ?? 0]
    }
    static func draw(_ context: GraphicsContext, _ hex: [UInt32], size: CGSize) {
        context.fill(Path(CGRect(origin: .zero, size: size)), Color(hex: hex.first ?? 0x8A8A91))
        for sheet in sheets(hex, in: size) { context.fill(sheet.path, Color(hex: hex[sheet.colour])) }
    }
}
