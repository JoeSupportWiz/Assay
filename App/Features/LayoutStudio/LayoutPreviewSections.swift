import SwiftUI

extension Theme {
    /// Colours for a planned page. With a scene linked, its own colours are the wallpaper.
    func page(_ wall: WallpaperPalette?) -> PageInk {
        let art = art
        var ink = PageInk(body: art.body, edge: .black.opacity(0.15), screen: Palette.sky, ink: Color(hex: 0x0A2740),
                          icon: .white, iconInk: Palette.ink, line: .black.opacity(0.12), widget: .white, widgetInk: Palette.ink,
                          next: Palette.butter, nextInk: Palette.ink, corner: art.corner, wall: wall?.hex ?? palette?.hex ?? [])
        if isHomage {
            ink.screen = .white; ink.icon = art.chip; ink.iconInk = art.chipInk
            ink.widget = Color(hex: 0xF4F2E8); ink.line = cardBorder
        }
        return ink
    }
}

/// The planned page, drawn the same way in the planner, the saved copy and the placement guide, so they cannot disagree.
struct PageFigure: View {
    @Environment(\.theme) private var t
    let recipe: LayoutRecipe, width: CGFloat
    var placed: Set<Int>? = nil, next: Int? = nil
    init(_ recipe: LayoutRecipe, width: CGFloat, placed: Set<Int>? = nil, next: Int? = nil) { self.recipe = recipe; self.width = width; self.placed = placed; self.next = next }

    var body: some View {
        let plan = LayoutPlacement(recipe), size = PageDrawing.size, k = width / size.width
        let ink = t.page(SceneLibraryStore.shared.state.scene(recipe.sceneID)?.appearance.palette)
        Canvas { context, _ in
            var g = context
            g.scaleBy(x: k, y: k)
            PageDrawing.draw(g, plan: plan, ink: ink, placed: placed, next: next, names: width >= 210)
        }
        .frame(width: width, height: size.height * k)
        // Always left to right, like the page numbers in the list beside it.
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityChildren {
            ForEach(plan.cells.indices, id: \.self) { index in
                Text("\(LayoutPlacement.place(index)): \(describe(plan.cells[index]))")
            }
        }
    }

    private func describe(_ cell: LayoutPlacement.Cell) -> String {
        switch cell {
        case .app(let name): "App, \(name)"
        case .clear: "Clear for wallpaper"
        case .widget: "Reserved for widget"
        case .empty: "Unused"
        }
    }
}

extension LayoutPlacement {
    static func place(_ index: Int) -> String { "Row \(index / columns + 1), column \(index % columns + 1)" }
    /// Every app with the cell it goes in.
    var apps: [(cell: Int, name: String)] {
        cells.enumerated().compactMap { index, cell in if case .app(let name) = cell { (index, name) } else { nil } }
    }
}

/// Names that didn't fit, so nothing typed is lost without a word.
struct UnplacedNote: View {
    let recipe: LayoutRecipe
    var body: some View {
        let left = LayoutPlacement(recipe).unplaced
        if !left.isEmpty {
            Slab { Notice(.caution, left.count == 1 ? "1 app doesn’t fit" : "\(left.count) apps don’t fit", detail: "\(left.joined(separator: ", ")). \(left.count == 1 ? "It stays" : "They stay") in the plan when you save it.") }
        }
    }
}
