import SwiftUI

/// A palette as overlapping sheets of paper, filling whatever space it is given.
struct SceneArt: View {
    let palette: WallpaperPalette
    init(_ palette: WallpaperPalette) { self.palette = palette }
    var body: some View {
        Canvas(opaque: true) { context, size in ScenePaper.draw(context, palette.hex, size: size) }.accessibilityHidden(true)
    }
}
