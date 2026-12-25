import SwiftUI

@main
struct AssayApp: App {
    @State private var model = AppModel()
    private var gate: some View { AssayPrivacyGate { RootView() } }
    var body: some Scene {
        WindowGroup {
            Group {
                #if DEBUG
                if AssayPreviewArguments.state("locked") { PrivacyCover(locked: true, active: true, sample: AssayPreviewArguments.state("lock-refused") ? "Not authenticated. No lock setting changed." : nil) }
                else if AssayPreviewArguments.state("surfaces") { SurfaceBoard() }
                else { gate }
                #else
                gate
                #endif
            }
            .environment(model)
            // Out here, so a widget's link still counts when the privacy lock is closed.
            .onOpenURL(perform: open)
            .task { await AssaySupporterStore.shared.start() }
        }
    }

    private func open(_ url: URL) {
        guard model.hasOnboarded, let target = AssaySurfaceRoute(url: url) else { return }
        switch target {
        case .clock: model.selectedTab = .lab; model.labPath = [.displayCheck]
        case .vault: model.selectedTab = .lab; model.labPath = [.fileVault]
        case .scenes: model.selectedTab = .scenes
        }
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var scheme
    @State private var statusBar: CGFloat = 0
    @State private var width: CGFloat = 375

    var body: some View {
        let theme = model.theme(for: scheme)
        ZStack {
            if model.hasOnboarded { MainShell() } else { OnboardingView() }
            ToastHost()
        }
        .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.top } action: { statusBar = $0 }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .environment(\.statusBarHeight, statusBar)
        .environment(\.pageWidth, width)
        .environment(\.theme, theme)
        .tint(theme.accentColor)
        .preferredColorScheme(model.themeID.scheme)
        .onAppear { SceneLibraryStore.shared.attach(to: model) }
        .task(id: model.engineGeneration) {
            await model.refresh()
            if AssayPreviewArguments.state("checked") { await model.runCheck() }
            if AssayPreviewArguments.state("look-round") { try? await Task.sleep(for: .seconds(4)); AssayPreviewArguments.spent = true; model.themeID = .pinstripe }
        }
    }
}

extension Theme {
    /// Interactive tint for system controls. Dark enough to read as text on the theme's paper.
    var accentColor: Color {
        switch id {
        case .millennium: Color(hex: 0x1C5FD6)
        case .pinstripe: Color(hex: 0x2A5FCB)
        case .wallpaper: palette?.lightest ?? .white
        default: ink
        }
    }
    /// Selected tab: one colour for a light bar, one for a dark bar. From iOS 26 the bar turns dark over dark content and light over light content, whatever the theme.
    var tabTint: Color {
        let (onLight, onDark): (Color, Color) = switch id {
        case .millennium: (Color(hex: 0x205A31), Palette.mint)
        case .pinstripe: (Color(hex: 0x204F85), Palette.sky)
        case .wallpaper: (Palette.ink, accentColor)
        default: (Palette.ink, Palette.paper)
        }
        return Color(uiColor: UIColor { UIColor($0.userInterfaceStyle == .dark ? onDark : onLight) })
    }
    /// Buttons in a navigation bar. From iOS 26 they sit in light glass. Before that they lie straight on the homage themes' painted bar.
    var barTint: Color {
        guard isHomage else { return accentColor }
        if #available(iOS 26, *) { return ink }
        return .white
    }
}

struct MainShell: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var t

    var body: some View {
        @Bindable var model = model
        TabView(selection: $model.selectedTab) {
            ForEach(AppTab.allCases) { tab in
                Group {
                    switch tab {
                    case .home: NavigationStack { HomeView() }
                    case .scenes: ScenePlannerRoot()
                    case .studio: StudioRoot()
                    case .lab: LabRoot()
                    case .more: MoreRoot()
                    }
                }
                .tint(t.barTint)
                .background { TabBarPaint() }
                .tabItem { Label { Text(tab.title) } icon: { Image("fold-" + tab.rawValue).renderingMode(.template) } }
                .tag(tab)
            }
        }
        .tint(t.tabTint)
        .sheet(item: $model.activePlan) { plan in
            FixSheet(plan: plan)
                .presentationDetents([.large])
                .environment(\.theme, t)
        }
    }
}

/// Studio owns a path so Diagnose and Home can deep-link into Gild.
struct StudioRoot: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        @Bindable var model = model
        NavigationStack(path: $model.studioPath) {
            StudioView()
                .navigationDestination(for: StudioRoute.self) { r in
                    switch r {
                    case .module(let m):
                        switch m {
                        case .gild: GildView()
                        case .alchemy: AlchemyRootView()
                        case .signet: SignetRootView()
                        case .canvas: CanvasRootView()
                        case .cards: CardArtRootView()
                        }
                    case .appleTeam: AppleTeamView()
                    case .presetFiles: GildPresetFilesView()
                    case .buildLibrary: SignetBuildLibrary()
                    case .signerPreflight: SignerPreflightView()
                    case .gild(let g): switch g { case .tweak(let id): TweakDetailView(id: id); case .preset(let id): PresetView(id: id) }
                    }
                }
        }
    }
}

/// Lab owns a navigation path so other tabs (Home) can deep-link into Diagnose and History.
struct LabRoot: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        @Bindable var model = model
        NavigationStack(path: $model.labPath) {
            LabView()
                .navigationDestination(for: LabRoute.self) { route in
                    switch route {
                    case .diagnose: DiagnoseView()
                    case .history: HistoryView()
                    case .displayCheck: DisplayCheckView()
                    case .displayPreset: DisplayPresetCopyView()
                    case .usbHandoff: USBBackupHandoffView()
                    case .fileVault: FileVaultView()
                    case .bench: BenchView()
                    case .crashReview: CrashReviewView()
                    case .minis: MinisReviewView()
                    case .bluetooth: BluetoothRootView()
                    case .network: NetworkRootView()
                    case .symptom(let id): SymptomView(id: id)
                    case .receipt(let id): ReceiptView(id: id)
                    }
                }
        }
    }
}

struct MoreRoot: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        @Bindable var model = model
        NavigationStack(path: $model.morePath) { MoreView().navigationDestination(for: MoreRoute.self) { route in
            switch route {
            case .appearance: AppearanceView()
            case .engine: EngineView()
            case .providers: AISettingsView()
            case .lock: AssayPrivacyLockSettings()
            case .supporter: SupporterView()
            }
        }}
    }
}

struct ScenePlannerRoot: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        @Bindable var model = model
        NavigationStack(path: $model.scenePath) { SceneLibraryView().navigationDestination(for: PlannerRoute.self) { r in switch r { case .layout: SceneLayoutPlannerView(); case .transfer: SceneTransferView() } } }
    }
}
