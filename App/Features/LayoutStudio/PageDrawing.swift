import SwiftUI

/// Colours for a drawn Home Screen page.
struct PageInk {
    var body: Color, edge: Color, screen: Color, ink: Color
    var icon: Color, iconInk: Color, line: Color
    var widget: Color, widgetInk: Color
    var next: Color, nextInk: Color
    var corner: CGFloat = 1
    /// The linked scene's five colours, light to dark. Empty when the page has no scene.
    var wall: [UInt32] = []

    /// Ink that can be read on whatever shows behind this spot.
    fileprivate func text(at point: CGPoint) -> Color {
        guard wall.count == 5 else { return ink }
        return PaletteLabCore.suggestsBlack(on: ScenePaper.colour(at: point, wall, in: PageDrawing.size)) ? Color(hex: 0x111113) : .white
    }
}

/// One planned Home Screen page, front on and in proportion: what stands on it, and what stays clear.
enum PageDrawing {
    static let size = CGSize(width: 200, height: 352)
    private static let left: CGFloat = 12, top: CGFloat = 38
    static let cell = CGSize(width: 44, height: 50)

    /// - Parameters:
    ///   - placed: the cells somebody has confirmed. The others are drawn as outlines. Nil draws them all solid.
    ///   - next: the cell to do now.
    ///   - names: writes app names under the icons, for drawings of 220 pt and wider.
    static func draw(_ context: GraphicsContext, plan: LayoutPlacement, ink: PageInk, placed: Set<Int>? = nil, next: Int? = nil, names: Bool = false) {
        var g = context
        let screen = Path.soft(5, 5, size.width - 10, size.height - 10, 27 * max(ink.corner, 0.6))
        g.fill(.soft(0, 0, size.width, size.height, 32 * max(ink.corner, 0.6)), ink.body)
        var glass = g
        glass.clip(to: screen)
        if ink.wall.count == 5 { ScenePaper.draw(glass, ink.wall, size: size) } else { glass.fill(screen, ink.screen) }
        g.fill(.pill(76, 11, 48, 14), .black)
        g.write("9:41", 9, .semibold, ink.text(at: CGPoint(x: 34, y: 18)), at: CGPoint(x: 34, y: 18))
        g.statusGlyphs(at: CGPoint(x: 143, y: 14), scale: 0.5, ink.text(at: CGPoint(x: 160, y: 18)))

        band(g, plan, ink)
        widget(g, plan, ink)
        for (index, value) in plan.cells.enumerated() {
            guard case .app(let name) = value else { continue }
            icon(g, name, at: index, ink, placed: placed?.contains(index) ?? true, next: next == index, names: names)
        }
        g.stroke(screen, with: .color(ink.edge), lineWidth: 0.8)
    }

    static func origin(_ index: Int) -> CGPoint {
        CGPoint(x: left + CGFloat(index % LayoutPlacement.columns) * cell.width, y: top + CGFloat(index / LayoutPlacement.columns) * cell.height)
    }
    private static func bounds(_ plan: LayoutPlacement, _ kind: LayoutPlacement.Cell) -> CGRect? {
        plan.cells.indices.filter { plan.cells[$0] == kind }.map { CGRect(origin: origin($0), size: cell) }.reduce(nil) { $0?.union($1) ?? $1 }
    }

    /// The wallpaper shows through here: one outline, not eight empty slots.
    private static func band(_ g: GraphicsContext, _ plan: LayoutPlacement, _ ink: PageInk) {
        guard let area = bounds(plan, .clear)?.insetBy(dx: 3, dy: 5) else { return }
        let colour = ink.wall.count == 5 ? Color.white : ink.ink
        g.stroke(.soft(area.minX, area.minY, area.width, area.height, 14 * ink.corner), with: .color(colour.opacity(0.75)), style: StrokeStyle(lineWidth: 1.4, dash: [4.5, 3.6]))
        if ink.wall.count == 5 { g.fill(.pill(area.midX - 33, area.midY - 9, 66, 18), .black.opacity(0.4)) }
        g.write("Kept clear", 10.5, .semibold, colour, at: CGPoint(x: area.midX, y: area.midY))
    }
    private static func widget(_ g: GraphicsContext, _ plan: LayoutPlacement, _ ink: PageInk) {
        guard let area = bounds(plan, .widget)?.insetBy(dx: 5, dy: 5) else { return }
        let block = Path.soft(area.minX, area.minY, area.width, area.height, 15 * ink.corner)
        g.fill(block, ink.widget)
        g.stroke(block, with: .color(ink.line), lineWidth: 0.8)
        g.write("Widget", 10.5, .semibold, ink.widgetInk, at: CGPoint(x: area.midX, y: area.midY - 6.5))
        g.write(area.width > 100 ? "4 × 2" : "2 × 2", 9.5, .regular, ink.widgetInk.opacity(0.7), at: CGPoint(x: area.midX, y: area.midY + 6.5))
    }
    private static func icon(_ g: GraphicsContext, _ name: String, at index: Int, _ ink: PageInk, placed: Bool, next: Bool, names: Bool) {
        let o = origin(index), side: CGFloat = 33
        let x = o.x + (cell.width - side) / 2, y = o.y + (names ? 2 : (cell.height - side) / 2)
        let tile = Path.soft(x, y, side, side, 8.6 * ink.corner)
        let onWall = ink.text(at: CGPoint(x: x + side / 2, y: y + side / 2))
        // The one to place now stands out, as far as the name under it allows.
        let grow: CGFloat = names ? 1.8 : 3.5
        if next {
            let raised = Path.soft(x - grow, y - grow, side + grow * 2, side + grow * 2, (8.6 + grow) * ink.corner)
            g.fill(raised, ink.next)
            g.stroke(raised, with: .color(ink.nextInk), lineWidth: 1.6)
        } else if placed {
            g.fill(tile, ink.icon)
            g.stroke(tile, with: .color(ink.line), lineWidth: 0.8)
        } else {
            g.stroke(tile, with: .color(onWall.opacity(0.7)), style: StrokeStyle(lineWidth: 1.3, dash: [3.6, 2.8]))
        }
        let letter = next ? ink.nextInk : placed ? ink.iconInk : onWall
        if let first = name.first { g.write(String(first).uppercased(), 15, .semibold, letter, at: CGPoint(x: x + side / 2, y: y + side / 2)) }
        if names { g.write(name.count > 9 ? name.prefix(8) + "…" : name, 7.6, next ? .bold : .medium, ink.text(at: CGPoint(x: o.x + cell.width / 2, y: y + side + 7)), at: CGPoint(x: o.x + cell.width / 2, y: y + side + 7)) }
    }
}
