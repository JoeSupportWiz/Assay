import Accessibility
import SwiftUI
import UIKit

// Movement explains something once: a sheet settling behind its card, a stub tearing off, a switch reaching its place.
// Nothing loops, and everything here stands still when Reduce Motion is on.

enum Motion {
    /// Something moving to its new place.
    static var settle: Animation { still ? instant : .smooth(duration: 0.32) }
    /// A finger going down on a control.
    static let press = Animation.easeOut(duration: 0.14)
    /// The phone opening, or a part of it lifting off.
    static var open: Animation { still ? instant : .smooth(duration: 0.7) }
    /// Something giving up its place.
    static var leave: Animation { still ? instant : .easeOut(duration: 0.14) }

    private static let instant = Animation.linear(duration: 0)
    private static var still: Bool { UIAccessibility.isReduceMotionEnabled }
}

extension AnyTransition {
    /// Gone before what follows has arrived, so the two never lie over each other.
    static var makesWay: AnyTransition { .asymmetric(insertion: .opacity, removal: .opacity.animation(Motion.leave)) }
}

/// For what a page reads as it opens: it’s there at once, and only what changes later settles in.
@MainActor func withoutAnimation(_ change: () -> Void) {
    var plain = Transaction()
    plain.disablesAnimations = true
    withTransaction(plain, change)
}

@MainActor enum Voice {
    /// Has VoiceOver say how something went. It doesn't give way to whatever takes the focus next, which is often a sheet closing.
    static func say(_ words: String) {
        var line = AttributedString(words)
        line.accessibilitySpeechAnnouncementPriority = .high
        AccessibilityNotification.Announcement(line).post()
    }
}

enum Haptics {
    static func selection() { UISelectionFeedbackGenerator().selectionChanged() }
    static func success() { UINotificationFeedbackGenerator().notificationOccurred(.success) }
    static func warning() { UINotificationFeedbackGenerator().notificationOccurred(.warning) }
    static func error() { UINotificationFeedbackGenerator().notificationOccurred(.error) }
}
