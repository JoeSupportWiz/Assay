import SwiftUI

/// People place these items in SpringBoard themselves. Check marks are their observations, not device read-back.
/// The page fills in as they go, one app at a time.
struct PlacementWalkthrough: View {
    @Environment(\.theme) private var t
    let snapshot: LayoutSnapshot
    @State private var checked = Set<Int>()
    @State private var loaded = false

    private var key: String { "assay.layout.progress." + snapshot.id.uuidString }
    private var cells: [(cell: Int, name: String)] { LayoutPlacement(snapshot.recipe).apps }
    private var next: (cell: Int, name: String)? { cells.first { !checked.contains($0.cell) } }

    var body: some View {
        Page(snapshot.recipe.title, second: cells.isEmpty ? "No apps on this page." : next == nil ? (cells.count == 1 ? "Confirmed by you." : "All \(cells.count) confirmed by you.") : "\(checked.count) of \(cells.count) confirmed by you.") {
            PageFigure(snapshot.recipe, width: 232, placed: checked, next: next?.cell).frame(maxWidth: .infinity)
            if cells.isEmpty {
                EmptyPlate("Nothing to place.", detail: "This plan has no app labels. Restore it as a draft in the planner to add some.")
            } else {
                Slab("Your list", note: "This list records what you confirm. It does not read or rearrange the Home Screen.") {
                    ForEach(cells, id: \.cell) { item in
                        let done = checked.contains(item.cell)
                        Button { set(item.cell, !done) } label: {
                            HStack(spacing: Metrics.gap) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(verbatim: item.name).typeStyle(.body)
                                    Text(LayoutPlacement.place(item.cell)).typeStyle(.sub).foregroundStyle(t.ink2)
                                }
                                .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 4)
                                ChoiceMark(selected: done)
                            }
                        }
                        .accessibilityElement(children: .combine).accessibilityAddTraits(done ? [.isButton, .isSelected] : .isButton)
                        .accessibilityHint(done ? "Removes your confirmation" : "Confirms you have placed it")
                    }
                }
            }
        }
        .modifier(PlaceBar(next: next) { set($0, true) })
        .onAppear {
            guard !loaded else { return }
            loaded = true
            checked = Set(UserDefaults.standard.array(forKey: key) as? [Int] ?? []).intersection(Set(cells.map(\.cell)))
        }
    }

    private func set(_ cell: Int, _ on: Bool) {
        withAnimation(Motion.settle) { if on { checked.insert(cell) } else { checked.remove(cell) } }
        Haptics.selection()
        UserDefaults.standard.set(Array(checked).sorted(), forKey: key)
    }
}

/// Names the one app to place now and where it goes.
private struct PlaceBar: ViewModifier {
    @Environment(\.theme) private var t
    let next: (cell: Int, name: String)?, done: (Int) -> Void
    init(next: (cell: Int, name: String)?, done: @escaping (Int) -> Void) { self.next = next; self.done = done }
    func body(content: Content) -> some View {
        content.pinned(when: next != nil) {
            if let next {
                Text("Next: \(Text(verbatim: next.name).fontWeight(.semibold)), \(LayoutPlacement.place(next.cell).lowercased())").typeStyle(.sub).foregroundStyle(t.ink)
                Button("\(next.name) is in place") { done(next.cell) }.buttonStyle(PrimaryButtonStyle())
            }
        }
    }
}
