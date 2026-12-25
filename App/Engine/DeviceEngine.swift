import Foundation
#if canImport(UIKit)
import UIKit
#endif

/// Result of one write, read back.
struct WriteResult {
    var outcome: Receipt.Outcome
    var note: String?
}

/// Engines do the device work. The UI never talks to transport directly.
protocol DeviceEngine {
    var mode: EngineMode { get }
    var displayName: String { get }
    /// Whether the engine can currently reach the device for writes/backups.
    func availability() async -> EngineAvailability
    func snapshot() async -> DeviceSnapshot
    /// Read a preference. `nil` = key absent (or unreadable — see `canRead`).
    func read(_ key: PrefKey) async -> PlistValue?
    var canRead: Bool { get }
    /// Preference-write capability, independent of transport availability or the ability to read.
    var canWritePreferences: Bool { get }
    /// Write (or remove, when `value == nil`) and read back.
    func write(_ key: PrefKey, _ value: PlistValue?) async -> WriteResult
    /// Run checks and return findings. Read-only.
    func check() async -> [Finding]
}

extension DeviceEngine {
    // Both shipping real-device engines are read-only. A future writer must opt in.
    var canWritePreferences: Bool { mode == .demo }

    /// Shared check logic: snapshot facts + every known culprit read from the device.
    func standardCheck(snapshot: DeviceSnapshot) async -> [Finding] {
        var findings: [Finding] = []
        for s in Knowledge.symptoms {
            guard let key = s.culprit else { continue }
            if canRead {
                let v = await read(key)
                if let v, v == s.culpritValue {
                    findings.append(Finding(id: s.id, title: s.title, reason: "The selected device reports \(key.key) = \(v.display). This can explain the symptom; appearance is not measured.", severity: .attention,
                        evidence: [Fact(label: "\(key.domain) › \(key.key)", value: v.display, evidence: .observed, source: displayName)],
                        fix: s.plan(current: v), symptomID: s.id, confidence: nil))
                }
            }
        }
        if !canRead {
            findings.append(Finding(id: "prefs-unreadable", title: "iOS settings can’t be read",
                reason: "iOS shares details about this iPhone with apps, but not its own settings. Assay can’t tell whether a changed setting caused a problem.",
                severity: .info, evidence: [Fact(label: "Preference access", value: "Not shared with apps", evidence: .unknown, source: displayName)],
                fix: nil, symptomID: nil, confidence: nil))
        }
        for f in snapshot.facts {
            if f.label == "Thermal state", f.value == "Serious" || f.value == "Critical" {
                findings.append(Finding(id: "thermal", title: "iPhone is running hot", reason: "Thermal state is \(f.value). Long backups may slow or pause.",
                    severity: .attention, evidence: [f], fix: nil, symptomID: nil, confidence: nil))
            }
            if f.label == "Low Power Mode", f.value == "On" {
                findings.append(Finding(id: "lowpower", title: "Low Power Mode is on", reason: "iOS throttles background work and networking, which slows on-device backups.",
                    severity: .info, evidence: [f], fix: nil, symptomID: nil, confidence: nil))
            }
        }
        return findings.sorted { $0.severity > $1.severity }
    }
}

enum EngineAvailability: Equatable {
    case ready
    case needsSetup(String)    // plain-English next step
    case unavailable(String)
}

/// The same decision is used for review, button enablement, and the engine write boundary.
struct OperationWritePolicy {
    let effectiveDryRun: Bool
    let requiresAcknowledgement: Bool

    init(plan: OperationPlan, requestedDryRun: Bool, canWrite: Bool) {
        effectiveDryRun = requestedDryRun || !canWrite
        requiresAcknowledgement = !effectiveDryRun && plan.tier >= .caution
    }

    func permitsRun(acknowledged: Bool) -> Bool { !requiresAcknowledgement || acknowledged }
}

/// Runs an OperationPlan through any engine: snapshot → write → read back → receipt.
struct OperationRunner {
    enum Stage: Equatable { case snapshot, previewing(Int, Int), writing(Int, Int), done }

    static func run(_ plan: OperationPlan, engine: any DeviceEngine, dryRun requestedDryRun: Bool, receiptID: Int,
                    progress: @escaping @MainActor (Stage) -> Void) async -> Receipt {
        let policy = OperationWritePolicy(plan: plan, requestedDryRun: requestedDryRun, canWrite: engine.canWritePreferences)
        let dryRun = policy.effectiveDryRun
        guard policy.permitsRun(acknowledged: plan.riskAcknowledged) else {
            await progress(.done)
            return Receipt(id: receiptID, date: Date(), title: plan.title, kind: plan.kind, engine: engine.mode, dryRun: false,
                           items: plan.changes.map { .init(change: $0, outcome: .skipped, note: "Risk acknowledgement required. Nothing was written.") })
        }
        await progress(.snapshot)
        // Re-read every "before" right now so undo reflects reality, not the plan.
        var changes = plan.changes
        if plan.kind == .undo || plan.kind == .restoreAll {
            var safe = engine.canRead && plan.undoEngine == engine.mode && !changes.isEmpty
            if safe { for change in changes { if await engine.read(change.target) != change.before { safe=false; break } } }
            if !safe {
                await progress(.done)
                return Receipt(id:receiptID,date:Date(),title:plan.title,kind:plan.kind,engine:engine.mode,dryRun:dryRun,items:changes.map { .init(change:$0,outcome:.failed,note:"The value has changed since this receipt, so nothing was written.") })
            }
        }
        if engine.canRead {
            for i in changes.indices {
                changes[i].before = await engine.read(changes[i].target)
                changes[i].beforeKnown = true
            }
        }
        var items: [Receipt.Item] = []
        for (i, c) in changes.enumerated() {
            await progress(dryRun ? .previewing(i + 1, changes.count) : .writing(i + 1, changes.count))
            if dryRun {
                items.append(.init(change: c, outcome: .simulated, note: "Nothing was written"))
            } else {
                let r = await engine.write(c.target, c.after)
                items.append(.init(change: c, outcome: r.outcome, note: r.note))
                if r.outcome != .verified {
                    items += changes.dropFirst(i + 1).map { .init(change: $0, outcome: .skipped, note: "Stopped after “\(c.label)” was not verified.") }
                    break
                }
            }
        }
        await progress(.done)
        return Receipt(id: receiptID, date: Date(), title: plan.title, kind: plan.kind, engine: engine.mode, dryRun: dryRun, items: items)
    }
}

// MARK: - On-device facts any engine can use (public APIs only; always Observed)

#if canImport(UIKit)
@MainActor
enum LocalFacts {
    static func collect() -> [Fact] {
        let d = UIDevice.current
        d.isBatteryMonitoringEnabled = true
        var f: [Fact] = []
        f.append(Fact(label: "Model", value: modelIdentifier(), evidence: .observed, source: "uname()"))
        f.append(Fact(label: "iOS", value: d.systemVersion, evidence: .observed, source: "UIDevice"))
        // The simulator has no battery, so a capture can bring one along, unplugged: `-battery 82`.
        let stand = AssayPreviewArguments.value("-battery").flatMap(Float.init).map { $0 / 100 }
        let level = stand ?? d.batteryLevel
        if level >= 0 {
            f.append(Fact(label: "Battery", value: "\(Int(level * 100))%", evidence: .observed, source: "UIDevice"))
        } else {
            f.append(Fact(label: "Battery", value: "Not reported", evidence: .unknown, source: "Simulator or unavailable"))
        }
        let charge: String
        switch d.batteryState { case .unplugged: charge = "Unplugged"; case .charging: charge = "Charging"; case .full: charge = "Full"; default: charge = stand == nil ? "Not reported" : "Unplugged" }
        f.append(Fact(label: "Charging state", value: charge, evidence: charge == "Not reported" ? .unknown : .observed, source: "UIDevice"))
        f.append(Fact(label: "Low Power Mode", value: ProcessInfo.processInfo.isLowPowerModeEnabled ? "On" : "Off", evidence: .observed, source: "ProcessInfo"))
        f.append(Fact(label: "Thermal state", value: thermal(), evidence: .observed, source: "ProcessInfo"))
        if let free = freeStorage() {
            f.append(Fact(label: "Free storage", value: ByteCountFormatter.string(fromByteCount: free, countStyle: .file), evidence: .observed, source: "URLResourceValues"))
        }
        f.append(Fact(label: "Uptime", value: uptime(), evidence: .observed, source: "System clock"))
        f.append(Fact(label: "Wallpaper", value: "Not shared with apps", evidence: .unknown, source: "iOS privacy"))
        return f
    }

    static func modelIdentifier() -> String {
        if let sim = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] { return sim + " (Simulator)" }
        var s = utsname(); uname(&s)
        return withUnsafeBytes(of: &s.machine) { buf in String(decoding: buf.prefix { $0 != 0 }, as: UTF8.self) }
    }

    private static func thermal() -> String {
        switch ProcessInfo.processInfo.thermalState {
        case .nominal: return "Nominal"; case .fair: return "Fair"; case .serious: return "Serious"; case .critical: return "Critical"
        @unknown default: return "Unknown"
        }
    }

    private static func freeStorage() -> Int64? {
        let url = URL(fileURLWithPath: NSHomeDirectory())
        return (try? url.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]))?.volumeAvailableCapacityForImportantUsage
    }

    /// Since the last restart. `systemUptime` would leave out the time this iPhone was asleep, which is most of it.
    private static func uptime() -> String {
        let f = DateComponentsFormatter(); f.allowedUnits = [.day, .hour, .minute]; f.unitsStyle = .abbreviated
        return f.string(from: Double(clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW)) / 1_000_000_000) ?? "—"
    }
}
#endif
