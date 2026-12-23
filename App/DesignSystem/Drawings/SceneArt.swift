import SwiftUI

/// Five palette colours as overlapping sheets of paper. The same colours always make the same picture,
/// on a scene card, behind the Wallpaper theme and in the exported PNG.
struct SceneArt: View {
    let colors: [Color]
    var arrangement = 0

    private struct Sheet { let x, y, w, h: CGFloat; let colour: Int }
    private static let arrangements: [[Sheet]] = [
        [Sheet(x: -0.10, y: 0.30, w: 0.62, h: 0.95, colour: 1), Sheet(x: 0.30, y: 0.10, w: 0.90, h: 1.10, colour: 2),
         Sheet(x: 0.12, y: 0.52, w: 0.70, h: 0.80, colour: 3), Sheet(x: 0.52, y: 0.62, w: 0.70, h: 0.70, colour: 4)],
        [Sheet(x: 0.40, y: -0.12, w: 0.80, h: 0.62, colour: 1), Sheet(x: -0.12, y: 0.18, w: 0.72, h: 0.74, colour: 2),
         Sheet(x: 0.34, y: 0.40, w: 0.90, h: 0.80, colour: 3), Sheet(x: -0.05, y: 0.78, w: 0.80, h: 0.60, colour: 4)],
        [Sheet(x: -0.15, y: -0.05, w: 0.80, h: 0.55, colour: 1), Sheet(x: 0.42, y: 0.22, w: 0.75, h: 0.60, colour: 2),
         Sheet(x: -0.10, y: 0.50, w: 0.85, h: 0.55, colour: 3), Sheet(x: 0.36, y: 0.80, w: 0.85, h: 0.50, colour: 4)]
    ]

    init(colors: [Color], arrangement: Int = 0) { self.colors = colors; self.arrangement = arrangement }
    init(_ palette: WallpaperPalette) {
        colors = palette.colors
        arrangement = Int(palette.hex.reduce(UInt64(0)) { $0 + UInt64($1) } % UInt64(SceneArt.arrangements.count))
    }

    var body: some View {
        Canvas(opaque: true, rendersAsynchronously: false) { context, size in
            guard colors.count == 5 else {
                context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(colors.first ?? .gray))
                return
            }
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(colors[0]))
            for sheet in Self.arrangements[arrangement % Self.arrangements.count] {
                let path = Path(sheetAt: sheet.x * size.width, sheet.y * size.height, width: sheet.w * size.width,
                                height: sheet.h * size.height, radius: size.width * 0.05)
                context.fill(path, with: .color(colors[sheet.colour]))
            }
        }
        .accessibilityHidden(true)
    }
}
