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
    static func state(_ name: String) -> Bool { !spent && value("-state")?.split(separator: ",").contains(Substring(name)) ?? false }
    /// Once true, states are no longer given out. A page that was built again would then come up empty, and the picture shows it.
    static var spent = false
}

extension View {
    /// CI only: `-scroll 0.5` moves a page part-way down, as a finger would. 0 is the top, 1 the bottom.
    func previewScroll(_ proxy: ScrollViewProxy) -> some View {
        #if DEBUG
        return modifier(PreviewScroll(proxy: proxy))
        #else
        return self
        #endif
    }

    /// CI only: with `-state ask` a page asks its question, as if its button had been tapped, so that the question can be photographed.
    func previewAsk(_ asking: Binding<Bool>, when asks: Bool = true) -> some View {
        #if DEBUG
        return task {
            guard asks, AssayPreviewArguments.state("ask") else { return }
            try? await Task.sleep(for: .seconds(5))
            asking.wrappedValue = true
        }
        #else
        return self
        #endif
    }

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
private struct PreviewScroll: ViewModifier {
    let proxy: ScrollViewProxy
    func body(content: Content) -> some View {
        content.id("whole page").task {
            guard let part = AssayPreviewArguments.value("-scroll").flatMap(Double.init) else { return }
            // Three times, because a page may still be growing: measuring the sample alone takes two seconds.
            for pause in [1, 1, 2] {
                try? await Task.sleep(for: .seconds(pause))
                withAnimation(.easeOut(duration: 0.2)) { proxy.scrollTo("whole page", anchor: UnitPoint(x: 0.5, y: part)) }
            }
        }
    }
}

private struct PreviewPage<Destination: View>: ViewModifier {
    @State private var shown = false
    /// Once is enough: the page may close itself again.
    @State private var opened = false
    let name: String
    let destination: () -> Destination
    func body(content: Content) -> some View {
        content.navigationDestination(isPresented: $shown) { destination() }
            .task { if AssayPreviewArguments.state(name), !opened { opened = true; shown = true } }
    }
}
#endif
