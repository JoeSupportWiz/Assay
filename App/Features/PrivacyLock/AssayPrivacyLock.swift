import SwiftUI
import LocalAuthentication

/// Controls access to the UI only. Never stores a passcode, and never overrides iOS authentication.
@MainActor final class AssayPrivacyLock: ObservableObject {
    static let shared = AssayPrivacyLock()
    static let key = "assay.privacyLock.enabled.v1"
    @Published private(set) var enabled: Bool
    @Published private(set) var unlocked: Bool
    @Published private(set) var busy = false
    @Published private(set) var note = ""
    private var generation = UUID()
    private var context: LAContext?
    private init() { let v=UserDefaults.standard.bool(forKey:Self.key); enabled=v; unlocked = !v }
    func background() { generation=UUID(); context?.invalidate(); context=nil; busy=false; unlocked = !enabled; note="" }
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
struct AssayPrivacyGate<Content: View>: View {
    @ObservedObject private var lock = AssayPrivacyLock.shared
    @Environment(\.scenePhase) private var phase
    @ViewBuilder let content: () -> Content

    var body: some View {
        Group {
            if !lock.enabled || (lock.unlocked && phase == .active) { content() }
            else { PrivacyCover(locked: !lock.unlocked, active: phase == .active) }
        }
        .onChange(of: phase) { _, now in if now == .background { lock.background() } }
    }
}

/// Stands in for the whole app. It says "locked" only when it is, and never shows a name or a finding.
struct PrivacyCover: View {
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @ObservedObject private var lock = AssayPrivacyLock.shared
    let locked: Bool, active: Bool
    /// CI only: what a refused unlock says.
    var sample: String?
    private var note: String { sample ?? lock.note }

    var body: some View {
        let t = model.theme(for: scheme)
        ZStack {
            if locked { closed } else { FoldMark().fill(t.ink).frame(width: 52, height: 75).accessibilityLabel("Assay") }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { ThemedBackground() }
        .environment(\.theme, t).tint(t.accentColor)
        .preferredColorScheme(model.themeID.scheme)
        .accessibilityElement(children: .contain)
    }

    /// The words scroll once they are taller than the phone. The button never leaves the screen.
    private var closed: some View {
        GeometryReader { space in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Spacer(minLength: 24)
                    if !typeSize.isAccessibilitySize {
                        PhoneFigure(scale: 1.15).frame(maxWidth: .infinity)
                        Spacer(minLength: 24)
                    }
                    PageHeading("Assay is locked.", second: "Only you can open it.")
                    if !note.isEmpty { Slab { Notice(.info, "Still locked", detail: note).outcome() }.padding(.top, 16) }
                }
                .padding(.horizontal, Metrics.margin).padding(.bottom, 12)
                .frame(minHeight: space.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .pinned {
            Button("Unlock Assay") { Task { await lock.authenticate(.unlock) } }.buttonStyle(PrimaryButtonStyle())
                .disabled(lock.busy || !active).opacity(active ? 1 : 0)
        }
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
