import SwiftUI
import LocalAuthentication
import UIKit

/// Controls access to the UI only. Never stores a passcode, and never overrides iOS authentication.
@MainActor final class AssayPrivacyLock: ObservableObject {
    static let shared = AssayPrivacyLock()
    static let key = "assay.privacyLock.enabled.v1"
    @Published private(set) var enabled: Bool
    @Published private(set) var unlocked: Bool
    @Published private(set) var busy = false
    @Published private(set) var note = ""
    /// Puts the cover up there and then. The app's window hands this over.
    var close: (@MainActor () -> Void)?
    private var generation = UUID()
    private var context: LAContext?
    private init() {
        let v=UserDefaults.standard.bool(forKey:Self.key) || Self.opensItself; enabled=v; unlocked = !v
        // iOS says this before it puts Assay to sleep, and photographs it for the app switcher right after. Neither the lock nor its cover may depend on a page being redrawn in time.
        NotificationCenter.default.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: nil) { [weak self] _ in
            MainActor.assumeIsolated { self?.background() }
        }
    }
    private func background() {
        generation=UUID(); context?.invalidate(); context=nil; busy=false; unlocked = !enabled; note=""
        if enabled { close?() }
        if Self.opensItself { AssayPreviewArguments.spent = true }
    }
    #if DEBUG
    /// CI only. The Simulator has no passcode to ask for, so with `-state lock-round` the lock is on and opens by itself once.
    /// After that it stays shut until a script leaves a file called `unlock` in Assay's temporary folder.
    static let opensItself = AssayPreviewArguments.state("lock-round")
    func openItself() async {
        guard Self.opensItself else { return }
        if AssayPreviewArguments.spent {
            let key = FileManager.default.temporaryDirectory.appendingPathComponent("unlock")
            while !Task.isCancelled, (try? FileManager.default.removeItem(at: key)) == nil { try? await Task.sleep(for: .milliseconds(200)) }
        } else {
            try? await Task.sleep(for: .seconds(6))
        }
        if !Task.isCancelled { unlocked = true }
    }
    #else
    static let opensItself = false
    #endif
    enum Operation {case enable, disable, unlock}
    func authenticate(_ op:Operation) async {
        guard !busy else{return}
        let ctx=LAContext(); var err:NSError?; ctx.localizedCancelTitle="Cancel"
        guard ctx.canEvaluatePolicy(.deviceOwnerAuthentication,error:&err) else {note="Device authentication is unavailable. Set up a device passcode in Settings and try again.";return}
        let ticket=UUID();generation=ticket;context=ctx;busy=true;note=""
        defer { if generation==ticket {busy=false;context=nil} }
        do { let reason:String = switch op {case .enable:"Turn on Assay’s privacy lock";case .disable:"Turn off Assay’s privacy lock";case .unlock:"Unlock Assay"}
            let ok=try await ctx.evaluatePolicy(.deviceOwnerAuthentication,localizedReason:reason)
            guard ok,generation==ticket else{return}
            switch op {case .enable: enabled=true; unlocked=true; case .disable: enabled=false;unlocked=true; case .unlock: unlocked=true}
            UserDefaults.standard.set(enabled,forKey:Self.key)
        } catch {if generation==ticket {note="Not authenticated. No lock setting changed."} }
    }
}

/// Takes the app off the screen while it is locked, and whenever iOS might photograph it for the app switcher.
/// The app stays as it was behind the cover. A half-written scene or a clock reading is still there after unlocking.
struct AssayPrivacyGate<Content: View>: View {
    @ObservedObject private var lock = AssayPrivacyLock.shared
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var phase
    /// Nothing is built behind a lock that hasn't been opened yet.
    @State private var opened = false
    /// On the way to another app, iOS moves a photo it has just taken of the page. A cover put up before that photo starts to move would only flash, so while Assay is merely inactive it waits almost half a second. In the background, and once locked, it never waits: what the app switcher keeps is always covered.
    @State private var away = false
    /// From the moment Assay locks until the page is back. iOS says yes while its own prompt is still up, and until that has gone the cover stays as it was.
    @State private var shut = false
    @State private var curtain = PrivacyCurtain()
    @ViewBuilder let content: () -> Content

    private struct Cover: Equatable { let locked: Bool, active: Bool }
    private var cover: Cover? {
        let shown = lock.unlocked && (phase == .active || phase == .inactive && !away)
        return lock.enabled && !shown ? Cover(locked: !lock.unlocked || shut, active: phase == .active) : nil
    }
    private func close(_ cover: Cover) {
        curtain.close(PrivacyCover(locked: cover.locked, active: cover.active).environment(model), look: model.themeID.scheme, locked: cover.locked)
    }

    var body: some View {
        let cover = cover
        ZStack {
            if opened || cover == nil {
                content().opacity(cover == nil ? 1 : 0).allowsHitTesting(cover == nil).accessibilityHidden(cover?.locked == true).transition(.identity)
            }
            if let cover {
                PrivacyCover(locked: cover.locked, active: cover.active).transition(.asymmetric(insertion: .identity, removal: .opacity))
            }
        }
        // The first time, this cover fades to show the page. After that the curtain does.
        .animation(cover == nil && !opened ? .easeOut(duration: 0.2) : nil, value: cover)
        .onChange(of: cover, initial: true) { _, cover in
            if let cover {
                if cover.locked { shut = true }
                if opened { close(cover) }
            } else {
                shut = false; opened = true; curtain.open()
            }
        }
        .onAppear { lock.close = { if opened { close(Cover(locked: true, active: false)) } } }
        .task(id: phase) {
            // The prompt that unlocks Assay makes it inactive too. By then the cover is up, and it stays.
            away = phase == .background || phase == .inactive && shut
            // The prompts that turn the lock on and off come from this page. It can stay behind them.
            guard phase == .inactive, !away, lock.enabled else { return }
            // CI only: `lock-late` leaves Assay before the cover is up, as the side button does.
            let wait = Duration.milliseconds(AssayPreviewArguments.state("lock-late") ? 60_000 : 400)
            repeat { try? await Task.sleep(for: wait) } while lock.busy && !Task.isCancelled
            if !Task.isCancelled { away = true }
        }
        #if DEBUG
        .task(id: cover) { if cover?.active == true { await lock.openItself() } }
        #endif
    }
}

/// The cover once more, in a window of its own. Sheets, alerts, file pickers and the keyboard lie above the app's pages, and this lies above them.
@MainActor private final class PrivacyCurtain {
    private var window: UIWindow?
    /// Where someone was typing when Assay locked.
    private weak var front: UIWindow?
    private var locked = false

    func close(_ cover: some View, look: ColorScheme?, locked: Bool) {
        if let host = window?.rootViewController as? UIHostingController<AnyView> {
            host.rootView = AnyView(cover)
        } else {
            guard let scene = UIApplication.shared.connectedScenes.lazy.compactMap({ $0 as? UIWindowScene }).first else { return }
            let window = UIWindow(windowScene: scene)
            // One above the keyboard, which iOS keeps at ten million.
            window.windowLevel = UIWindow.Level(rawValue: 10_000_001)
            window.overrideUserInterfaceStyle = UIUserInterfaceStyle(look)
            let host = UIHostingController(rootView: AnyView(cover))
            // Paper from the first moment, before anything is drawn on it.
            host.view.backgroundColor = UIColor(named: "LaunchBackground")
            window.rootViewController = host
            window.isHidden = false
            self.window = window
        }
        if locked, !self.locked { lock() }
    }

    /// Only a lock takes the keyboard away. After a glance at Control Centre, or while Face ID fills in a key, the field keeps it.
    private func lock() {
        guard let window, let scene = window.windowScene else { return }
        locked = true
        front = scene.keyWindow
        for other in scene.windows where other !== window { other.endEditing(true); other.accessibilityElementsHidden = true }
        window.makeKey()
    }

    func open() {
        guard let window else { return }
        self.window = nil
        // Closing is instant. Opening fades, with the page already in place underneath.
        window.isUserInteractionEnabled = false
        window.accessibilityElementsHidden = true
        UIView.animate(withDuration: 0.2) { window.alpha = 0 } completion: { _ in window.isHidden = true }
        guard locked else { return }
        locked = false
        for other in window.windowScene?.windows ?? [] where other !== window { other.accessibilityElementsHidden = false }
        front?.makeKey()
        UIAccessibility.post(notification: .screenChanged, argument: nil)
    }
}

/// Stands in for the whole app. It says "locked" only when it is, and never shows a name or a finding.
/// Until then it is the same page without the words. iOS may take its picture for the app switcher of either, and nothing jumps when Assay comes back.
struct PrivacyCover: View {
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.dynamicTypeSize) private var typeSize
    @ObservedObject private var lock = AssayPrivacyLock.shared
    let locked: Bool, active: Bool
    /// CI only: what a refused unlock says.
    var sample: String?
    private var note: String { sample ?? lock.note }

    var body: some View {
        let t = model.theme(for: scheme, contrast: contrast)
        ZStack {
            // At the largest sizes the page is all words.
            if !locked, typeSize.isAccessibilitySize { FoldMark().fill(t.ink).frame(width: 52, height: 75).accessibilityHidden(true) }
            page
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { ThemedBackground() }
        .environment(\.theme, t).tint(t.accentColor)
        .preferredColorScheme(model.themeID.scheme)
        .accessibilityElement(children: .contain)
    }

    /// The words scroll once they are taller than the phone. The button never leaves the screen.
    private var page: some View {
        GeometryReader { space in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Spacer(minLength: 24)
                    if !typeSize.isAccessibilitySize {
                        CoverPhone().frame(maxWidth: .infinity)
                        Spacer(minLength: 24)
                    }
                    PageHeading("Assay is locked.", second: "Only you can open it.").opacity(locked ? 1 : 0).accessibilityHidden(!locked)
                    if locked, !note.isEmpty { Slab { Notice(.info, "Still locked", detail: note).outcome() }.padding(.top, 16) }
                }
                .padding(.horizontal, Metrics.margin).padding(.bottom, 12)
                .frame(minHeight: space.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .pinned {
            // Always there while Assay is locked, so the picture in the app switcher is the page you come back to. Grey from the tap until Assay opens.
            Button("Unlock Assay") { Task { await lock.authenticate(.unlock) } }.buttonStyle(PrimaryButtonStyle())
                .disabled(lock.busy || lock.enabled && lock.unlocked).allowsHitTesting(active).opacity(locked ? 1 : 0)
        }
    }
}

/// The closed phone as a picture. iOS doesn't carry out an app's drawings once the app has left, and the app switcher kept the words without the phone.
private struct CoverPhone: View {
    @Environment(\.theme) private var t
    @Environment(\.displayScale) private var scale
    /// Drawn once for each look. After that there is nothing left to draw on the way out.
    @MainActor private static var drawn: [ArtInk: UIImage] = [:]
    private let phone = PhoneFigure(scale: 1.15)

    var body: some View {
        if let picture { Image(uiImage: picture).accessibilityHidden(true) } else { phone }
    }
    private var picture: UIImage? {
        if let ready = Self.drawn[t.art] { return ready }
        let renderer = ImageRenderer(content: phone.environment(\.theme, t))
        renderer.scale = scale
        Self.drawn[t.art] = renderer.uiImage
        return Self.drawn[t.art]
    }
}

extension ThemeID {
    /// The appearance a theme asks iOS for. Auto leaves it to the person.
    var scheme: ColorScheme? {
        switch self {
        case .auto: nil
        case .dark, .wallpaper: .dark
        case .light, .millennium, .pinstripe: .light
        }
    }
}

struct AssayPrivacyLockSettings: View {
    @ObservedObject private var lock = AssayPrivacyLock.shared
    var body: some View {
        Page("Privacy lock", second: lock.enabled ? "Assay locks when you leave it." : "Off. Assay opens for anyone.",
             hue: .sky, art: lock.enabled ? .covered : .open) {
            Slab(note: "Uses Face ID, Touch ID or your device passcode. Assay locks when backgrounded or relaunched. You will need working device authentication to turn this off.") {
                RowAction("Assay lock", detail: lock.enabled ? "On" : "Off", glyph: .symbol(lock.enabled ? "lock" : "lock.open"), verb: lock.enabled ? "Turn off lock" : "Turn on lock") {
                    Task { await lock.authenticate(lock.enabled ? .disable : .enable) }
                }
                .disabled(lock.busy)
                if !lock.note.isEmpty { Notice(.info, "Nothing changed", detail: lock.note).outcome() }
            }
            Slab("What it covers", note: "This protects this app’s interface, not other apps, exported files, widget data or stored-file encryption.") {
                scope("Assay’s own screens", true)
                scope("Its picture in the app switcher", true)
                scope("Files you exported", false)
                scope("Widgets and other apps", false)
            }
        }
    }
    private func scope(_ title: String, _ covered: Bool) -> some View { ScopeRow(title: title, covered: covered) }
}

private struct ScopeRow: View {
    @Environment(\.theme) private var t
    let title: String, covered: Bool
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: covered ? "checkmark" : "minus").font(.body.weight(.semibold)).foregroundStyle(covered ? t.ink : t.ink2).frame(width: 24).accessibilityHidden(true)
            Text(title).typeStyle(.body).foregroundStyle(covered ? t.ink : t.ink2)
            Spacer(minLength: 8)
            Text(covered ? "Covered" : "Not covered").typeStyle(.sub).foregroundStyle(t.ink2)
        }
        .accessibilityElement(children: .combine).hairline(from: Metrics.glyphInset)
    }
}
