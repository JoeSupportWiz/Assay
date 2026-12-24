import AppIntents
import Foundation

struct AssayCheckSummaryIntent: AppIntent {
    static var title: LocalizedStringResource = "Get Assay device summary"
    static var description = IntentDescription("Return the public local OS version, thermal state and Low Power Mode. No identifiers, account, network, or device writes.")

    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        let process = ProcessInfo.processInfo, os = process.operatingSystemVersion
        let heat: String = switch process.thermalState {
        case .nominal: "nominal"
        case .fair: "fair"
        case .serious: "serious"
        case .critical: "critical"
        @unknown default: "unknown"
        }
        return .result(value: "iOS \(os.majorVersion).\(os.minorVersion).\(os.patchVersion); thermal: \(heat); Low Power Mode: \(process.isLowPowerModeEnabled ? "on" : "off"). Sampled \(Date().ISO8601Format()). No system preferences inspected.")
    }
}

struct AssayShortcutProvider: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: OpenWorkbenchIntent(), phrases: ["Open my workbench in \(.applicationName)"], shortTitle: "Open Assay", systemImageName: "square.2.layers.3d")
        AppShortcut(intent: AssayCheckSummaryIntent(), phrases: ["Get my device summary with \(.applicationName)"], shortTitle: "Device summary", systemImageName: "stethoscope")
    }
}
