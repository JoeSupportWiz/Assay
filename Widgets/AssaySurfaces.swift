import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

@main struct AssaySurfaces: WidgetBundle {
    @WidgetBundleBuilder var body: some Widget {
        WorkbenchWidget()
        VaultProgressWidget()
        if #available(iOSApplicationExtension 18.0, *) { AssayOpenControl() }
    }
}

// MARK: - Open a tool

/// Nothing about this iPhone is read, so there is nothing to refresh.
private struct WorkbenchEntry: TimelineEntry { let date: Date }

private struct WorkbenchProvider: TimelineProvider {
    func placeholder(in context: Context) -> WorkbenchEntry { WorkbenchEntry(date: .now) }
    func getSnapshot(in context: Context, completion: @escaping (WorkbenchEntry) -> Void) { completion(WorkbenchEntry(date: .now)) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<WorkbenchEntry>) -> Void) {
        completion(Timeline(entries: [WorkbenchEntry(date: .now)], policy: .never))
    }
}

struct WorkbenchWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "AssayWorkbench", provider: WorkbenchProvider()) { _ in WorkbenchFace() }
            .configurationDisplayName("Open a tool")
            .description("Open a clock check, your Scenes, or File Vault. No action runs automatically.")
            .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular])
            .contentMarginsDisabled()
    }
}

private struct WorkbenchFace: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var scheme
    @Environment(\.widgetRenderingMode) private var rendering
    @Environment(\.showsWidgetContainerBackground) private var hasBackground
    @Environment(\.widgetContentMargins) private var margins

    var body: some View {
        let look = SurfaceInk(scheme, plain: rendering != .fullColor || !hasBackground)
        Group {
            switch family {
            case .accessoryCircular: CircularFace()
            case .accessoryRectangular: RectangularFace()
            case .systemMedium: MediumFace(look: look).padding(11)
            default: SmallFace(look: look).padding(margins)
            }
        }
        .widgetURL(SurfaceLink.clock.url)
        .containerBackground(for: .widget) { family == .systemMedium ? look.paper : look.tile(.lilac) }
    }
}

// MARK: - File Vault while it works

struct VaultProgressWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: AssayVaultActivity.self) { context in
            VaultBanner(restoring: context.attributes.restoring, state: context.state, stale: context.isStale)
                .activityBackgroundTint(Palette.ink).activitySystemActionForegroundColor(Palette.paper)
                .widgetURL(SurfaceLink.vault.url)
        } dynamicIsland: { context in
            let standing = context.state.standing(stale: context.isStale)
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) { VaultPlate(size: 40).padding(.leading, 4) }
                DynamicIslandExpandedRegion(.trailing) { VaultSign(standing: standing).padding(.trailing, 4) }
                DynamicIslandExpandedRegion(.bottom) {
                    VaultWords(restoring: context.attributes.restoring, state: context.state, stale: context.isStale).padding(.horizontal, 4)
                }
            } compactLeading: {
                FoldMark().fill(Palette.paper).frame(width: 14, height: 20).accessibilityLabel("Assay File Vault")
            } compactTrailing: {
                VaultGlance(standing: standing, restoring: context.attributes.restoring)
            } minimal: {
                switch standing {
                case .working, .quiet: FoldMark().fill(Palette.paper).frame(width: 13, height: 18).accessibilityLabel("Assay File Vault")
                case .verified, .stopped: VaultGlance(standing: standing, restoring: context.attributes.restoring)
                }
            }
            .keylineTint(Palette.peach)
            .widgetURL(SurfaceLink.vault.url)
        }
    }
}

/// The smallest sign: which way the copy is going, or how it ended.
private struct VaultGlance: View {
    let standing: AssayVaultActivity.ContentState.Standing, restoring: Bool
    var body: some View {
        switch standing {
        case .working: Image(systemName: restoring ? "square.and.arrow.up" : "square.and.arrow.down").foregroundStyle(Palette.peach).accessibilityLabel(restoring ? "Restoring a file" : "Saving a checkpoint")
        case .quiet: Image(systemName: "questionmark").foregroundStyle(Palette.peach).accessibilityLabel("No recent update")
        case .verified: Image(systemName: "checkmark").fontWeight(.bold).foregroundStyle(Palette.mint).accessibilityLabel("Verified and finished")
        case .stopped: Image(systemName: "exclamationmark").fontWeight(.bold).foregroundStyle(Palette.paper).accessibilityLabel("Stopped")
        }
    }
}

// MARK: - Control Centre

@available(iOSApplicationExtension 18.0, *)
struct AssayOpenControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "AssayOpenWorkbenchControl") {
            ControlWidgetButton(action: OpenWorkbenchIntent()) { Label("Open Assay", systemImage: "square.2.layers.3d") }
        }
        .displayName("Open Assay")
        .description("Bring Assay to the front. Does not run a device operation.")
    }
}
