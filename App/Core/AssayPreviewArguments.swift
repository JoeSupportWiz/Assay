import SwiftUI

/// Simulator captures may set a route or seed sample data. Production launches never read these switches.
enum AssayPreviewArguments {
    static var values: [String] {
        #if DEBUG
        return ProcessInfo.processInfo.arguments
        #else
        return []
        #endif
    }

    static func has(_ flag: String) -> Bool { values.contains(flag) }
    /// The word after a flag: `-route history`.
    static func value(_ flag: String) -> String? {
        guard let i = values.firstIndex(of: flag), i + 1 < values.count else { return nil }
        return values[i + 1]
    }
    /// `-state fix-result,other` puts a screen into a state that is hard to reach from a script.
    static func state(_ name: String) -> Bool { value("-state")?.split(separator: ",").contains(Substring(name)) ?? false }
    /// `-scroll 0.5` starts a page part-way down: 0 is the top, 1 the bottom.
    static var scroll: Double? { value("-scroll").flatMap(Double.init) }
}

extension View {
    /// CI only: `-state name` opens a page that is otherwise behind a tap. Release builds carry none of it.
    func previewPage<Destination: View>(_ name: String, @ViewBuilder _ destination: @escaping () -> Destination) -> some View {
        #if DEBUG
        return modifier(PreviewPage(name: name, destination: destination))
        #else
        return self
        #endif
    }
}

#if DEBUG
private struct PreviewPage<Destination: View>: ViewModifier {
    @State private var shown = false
    let name: String
    let destination: () -> Destination
    func body(content: Content) -> some View {
        content.navigationDestination(isPresented: $shown) { destination() }
            .task { if AssayPreviewArguments.state(name) { shown = true } }
    }
}
#endif
