import Foundation

extension AppModel {
    /// Opens a screen straight from a launch argument, so CI can photograph it: `-route symptom:clock-941`.
    func open(previewRoute route: String) {
        let parts = route.split(separator: ":", maxSplits: 1).map(String.init), id = parts.count > 1 ? parts[1] : ""
        func lab(_ path: LabRoute...) { selectedTab = .lab; labPath = path }
        func studio(_ path: StudioRoute...) { selectedTab = .studio; studioPath = path }
        func more(_ path: MoreRoute...) { selectedTab = .more; morePath = path }
        func scenes(_ path: PlannerRoute...) { selectedTab = .scenes; scenePath = path }
        switch parts.first {
        case "diagnose": lab(.diagnose)
        case "symptom": lab(.diagnose, .symptom(id))
        case "history": lab(.history)
        case "receipt": lab(.history, .receipt(Int(id) ?? 0))
        case "bluetooth": lab(.bluetooth)
        case "network": lab(.network)
        case "display-check": lab(.displayCheck)
        case "display-preset": lab(.displayPreset)
        case "usb-backup": lab(.usbHandoff)
        case "file-vault": lab(.fileVault)
        case "bench": lab(.bench)
        case "crash-review": lab(.crashReview)
        case "minis-report": lab(.minis)
        case "gild": studio(.module(.gild))
        case "gild-staged", "gild-review":
            studio(.module(.gild))
            for id in ["SBShowStatusBarOverridesForRecording", "SBShowAuthenticationEngineeringUI", "SBDontDimOrLockOnAC", "SBHideLowPowerAlerts"] {
                if let tweak = TweakCatalog.tweak(id) { tweaks.stage(tweak, value: nil) }
            }
            if parts[0] == "gild-review" { activePlan = tweaks.plan() }
        case "tweak": studio(.module(.gild), .gild(.tweak(id)))
        case "preset": studio(.module(.gild), .gild(.preset(id)))
        case "preset-files": studio(.module(.gild), .presetFiles)
        case "canvas": studio(.module(.canvas))
        case "cards": studio(.module(.cards))
        case "alchemy": studio(.module(.alchemy))
        case "signet": studio(.module(.signet))
        case "apple-team": studio(.module(.signet), .appleTeam)
        case "build-library": studio(.module(.signet), .buildLibrary)
        case "signer-preflight": studio(.module(.signet), .signerPreflight)
        case "layout-planner": scenes(.layout)
        case "scene-transfer": scenes(.transfer)
        case "appearance": more(.appearance)
        case "engine": more(.engine)
        case "ai-settings": more(.providers)
        case "privacy-lock": more(.lock)
        case "supporter": more(.supporter)
        case "fix":
            guard let symptom = Knowledge.symptoms.first(where: { $0.id == id }) else { return }
            selectedTab = .lab; activePlan = symptom.plan(current: engine.canRead ? symptom.culpritValue : nil)
        default: selectedTab = .lab
        }
    }
}

#if DEBUG
extension AppModel {
    /// CI only: `-moves "lab history back look:dark"` makes these moves one after the other, so that they can be filmed. With `-state timed`, each one is timed.
    @MainActor func makeMoves() async {
        let moves = (AssayPreviewArguments.value("-moves") ?? "").split(separator: " ").map(String.init), timed = AssayPreviewArguments.state("timed")
        if timed { note("ready") }
        for (step, move) in moves.enumerated() {
            try? await Task.sleep(for: .seconds(timed && step > 0 && move != "wait" ? 0.5 : 2.5))
            if let tab = AppTab(rawValue: move) { selectedTab = tab }
            else if move == "check" { await runCheck() }
            else if move == "back" { goBack() }
            else if move == "wait" { continue }
            else if move.hasPrefix("look:"), let look = ThemeID(rawValue: String(move.dropFirst(5))) { Motion.crossOver { themeID = look } }
            else { open(previewRoute: move) }
            if timed { await time(move) }
        }
        if timed { note("done") }
    }

    /// How long Assay stopped answering in the two seconds after a move: altogether, and the longest single stop.
    @MainActor private func time(_ move: String) async {
        let clock = ContinuousClock(), start = clock.now
        var last = start, stopped = Duration.zero, longest = Duration.zero
        while last - start < .seconds(2) {
            try? await Task.sleep(for: .milliseconds(4))
            let now = clock.now, gap = now - last
            if gap > .milliseconds(20) { stopped += gap; longest = max(longest, gap) }
            last = now
        }
        note("\(move) \(Int(stopped / .milliseconds(1))) ms, longest \(Int(longest / .milliseconds(1)))")
    }

    /// Adds a line to a file in Assay's temporary folder, for the script that is waiting for it.
    private func note(_ line: String) {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("moves.txt")
        let before = (try? String(contentsOf: file, encoding: .utf8)) ?? ""
        try? (before + line + "\n").write(to: file, atomically: true, encoding: .utf8)
    }

    private func goBack() {
        if activePlan != nil { activePlan = nil; return }
        switch selectedTab {
        case .lab: _ = labPath.popLast()
        case .studio: _ = studioPath.popLast()
        case .more: _ = morePath.popLast()
        case .scenes: _ = scenePath.popLast()
        case .home: break
        }
    }
}
#endif
