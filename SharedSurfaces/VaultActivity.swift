import Foundation
import ActivityKit

// No filenames, device identity, bytes or synthetic percentages go to the Lock Screen.
struct AssayVaultActivity: ActivityAttributes {
    struct ContentState: Codable, Hashable { var phase: String; var reported: Date; var finished: Bool }
    var restoring: Bool

    /// The only two endings. A tick stands for the first and never for the second.
    static let verified = "Verified and finished"
    static let stopped = "Stopped. Open Assay for details."
}

extension AssayVaultActivity.ContentState {
    enum Standing { case working, quiet, verified, stopped }
    func standing(stale: Bool) -> Standing {
        if finished { return phase == AssayVaultActivity.verified ? .verified : .stopped }
        return stale ? .quiet : .working
    }
}
