import Foundation
import UIKit

/// The sample device's settings. Kept between launches like the receipts, or an undo would find other values than it left behind.
actor DemoPrefs {
    static let shared = DemoPrefs()
    private static let store = "demoPrefs"
    /// CI's pictures always start from the same sample and leave nothing behind.
    private let kept = !AssayPreviewArguments.has("-uiDemo")
    /// Starts with the problems seen in real GoldenNugget logs, so Diagnose has something to find.
    private var values: [PrefKey: PlistValue] = [
        PrefKey(domain: Knowledge.sb, key: "SBShowStatusBarOverridesForRecording"): .bool(true),
        PrefKey(domain: Knowledge.sb, key: "SBShowAuthenticationEngineeringUI"): .bool(true),
        PrefKey(domain: Knowledge.sb, key: "SBHideLowPowerAlerts"): .bool(true),
    ]

    init() {
        guard kept, let data = UserDefaults.standard.data(forKey: Self.store),
              let saved = try? JSONDecoder().decode([PrefKey: PlistValue].self, from: data) else { return }
        values = saved
    }

    func get(_ k: PrefKey) -> PlistValue? { values[k] }
    func set(_ k: PrefKey, _ v: PlistValue?) {
        values[k] = v
        if kept, let data = try? JSONEncoder().encode(values) { UserDefaults.standard.set(data, forKey: Self.store) }
    }
}

/// Lets every screen run with no device or pairing. Everything it returns is labelled Demo in the UI.
struct DemoEngine: DeviceEngine {
    let mode = EngineMode.demo
    let displayName = "Demo device"
    let canRead = true
    func availability() async -> EngineAvailability { .ready }
    func read(_ key: PrefKey) async -> PlistValue? { await DemoPrefs.shared.get(key) }
    func write(_ key: PrefKey, _ value: PlistValue?) async -> WriteResult {
        try? await Task.sleep(for: .milliseconds(650))
        await DemoPrefs.shared.set(key, value)
        let back = await DemoPrefs.shared.get(key)
        return WriteResult(outcome: back == value ? .verified : .failed, note: back == value ? "Read back OK" : "Read-back mismatch")
    }
    func check() async -> [Finding] {
        let snap = await snapshot()
        return await standardCheck(snapshot: snap)
    }
    func snapshot() async -> DeviceSnapshot {
        let override = await DemoPrefs.shared.get(PrefKey(domain: Knowledge.sb, key: "SBShowStatusBarOverridesForRecording")) == .bool(true)
        return DeviceSnapshot(name: "Demo iPhone", model: "iPhone 16 Pro", osVersion: "26.1", build: "23B85",
                       connected: true, isDemo: true,
                       facts: [
                        Fact(label: "Model", value: "iPhone17,1", evidence: .observed, source: "Demo"),
                        Fact(label: "iOS", value: "26.1 (23B85)", evidence: .observed, source: "Demo"),
                        Fact(label: "Status bar override", value: override ? "Present" : "None", evidence: override ? .inferred(82) : .observed, source: "Demo"),
                        Fact(label: "Wallpaper", value: "Not shared with apps", evidence: .unknown, source: "iOS privacy"),
                       ],
                       healthScore: nil, backup: nil)
    }
}

/// iPhone-only engine: reports what iOS tells any app about this phone. It can't read or write system preferences.
struct OnDeviceEngine: DeviceEngine {
    let mode = EngineMode.iphone
    let displayName = "This iPhone"
    let canRead = false
    func availability() async -> EngineAvailability {
        .unavailable("iOS doesn’t let apps read or change its settings. Device checks work, and so does editing a copy of a file.")
    }
    func read(_ key: PrefKey) async -> PlistValue? { nil }
    func write(_ key: PrefKey, _ value: PlistValue?) async -> WriteResult {
        WriteResult(outcome: .failed, note: "Assay can’t write iPhone settings directly. Nothing was written.")
    }
    func check() async -> [Finding] { await standardCheck(snapshot: await snapshot()) }
    func snapshot() async -> DeviceSnapshot {
        await MainActor.run {
            DeviceSnapshot(name: UIDevice.current.name, model: LocalFacts.modelIdentifier(), osVersion: UIDevice.current.systemVersion,
                           build: nil, connected: false, isDemo: false, facts: LocalFacts.collect(), healthScore: nil, backup: nil)
        }
    }
}

/// Mac companion engine: the same facts as iPhone only, plus USB backups run by the helper on a Mac.
/// The two exchange files. There is no live connection.
struct MacCompanionEngine: DeviceEngine {
    let mode = EngineMode.mac
    let displayName = "Mac companion"
    let canRead = false
    func availability() async -> EngineAvailability {
        .unavailable("iOS doesn’t let apps read or change its settings. For a USB backup, Assay and your Mac exchange two files. There’s no live connection.")
    }
    func read(_ key: PrefKey) async -> PlistValue? { nil }
    func write(_ key: PrefKey, _ value: PlistValue?) async -> WriteResult {
        WriteResult(outcome: .failed, note: "Your Mac isn’t connected. Nothing was written.")
    }
    func check() async -> [Finding] { await standardCheck(snapshot: await snapshot()) }
    func snapshot() async -> DeviceSnapshot {
        await MainActor.run {
            DeviceSnapshot(name: UIDevice.current.name, model: LocalFacts.modelIdentifier(), osVersion: UIDevice.current.systemVersion,
                           build: nil, connected: false, isDemo: false, facts: LocalFacts.collect(), healthScore: nil, backup: nil)
        }
    }
}
