import ActivityKit
import Foundation

@MainActor final class VaultStatusActivity {
    static let shared = VaultStatusActivity()
    private var activity: Activity<AssayVaultActivity>?
    private var owner: UUID?
    private var sequence = 0

    /// Only known progress categories are published, never names or paths.
    private static let labels = [("Reading file", "Reading selected files"), ("Verifying source", "Checking source"), ("Verifying stored", "Verifying stored copy"),
                                 ("Saving checkpoint", "Saving checkpoint"), ("Checking saved", "Checking saved file"), ("Writing restored", "Writing a separate copy"),
                                 ("Checking restored", "Verifying exported bytes")]
    /// After this long without news the Lock Screen says so.
    private static let fresh: TimeInterval = 45

    static var allowed: Bool { ActivityAuthorizationInfo().areActivitiesEnabled }

    func start(id: UUID, restoring: Bool, enabled: Bool) {
        guard enabled, Self.allowed else { return }
        owner = id; sequence = 0
        // Do not resurrect stale activities or report fake transfer progress.
        let state = AssayVaultActivity.ContentState(phase: restoring ? "Checking saved file" : "Preparing checkpoint", reported: Date(), finished: false)
        activity = try? Activity.request(attributes: AssayVaultActivity(restoring: restoring), content: .init(state: state, staleDate: Date().addingTimeInterval(Self.fresh)), pushType: nil)
    }

    func update(id: UUID, stage: String) {
        guard id == owner, let activity, let label = Self.labels.first(where: { stage.hasPrefix($0.0) })?.1 else { return }
        sequence += 1
        let turn = sequence
        Task {
            guard owner == id, sequence == turn else { return }
            let now = Date()
            await activity.update(.init(state: .init(phase: label, reported: now, finished: false), staleDate: now.addingTimeInterval(Self.fresh)))
        }
    }

    func end(id: UUID, verified: Bool) {
        guard owner == id, let ended = activity else { return }
        activity = nil; owner = nil
        let now = Date()
        Task {
            await ended.end(.init(state: .init(phase: verified ? AssayVaultActivity.verified : AssayVaultActivity.stopped, reported: now, finished: true), staleDate: nil), dismissalPolicy: .after(now.addingTimeInterval(15)))
        }
    }
}
