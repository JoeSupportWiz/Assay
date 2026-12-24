# Changelog

## Unreleased · A new interface
Every screen has been redrawn around one idea: open the real thing and show what is known about it. Solid means Assay read it, half solid means it was worked out, dashed means iOS doesn't say. [How it is built](docs/DESIGN_SYSTEM.md).

- **New** Drawings made from real values: your iPhone taken apart on Home, a picture of each setting in Gild, signal strength on a ruler, certificates on a time axis, a Home Screen page that fills in as you type.
- **New** Receipts look like receipts. A review or a dry run is a dashed draft until something has been written and read back.
- **New** Scenes library with your saved looks side by side, a scene review that shows before and after, and a Paper design for exported wallpapers next to the gradient.
- **New** The clock check counts down the minute it needs, puts the two readings next to each other and says what the difference means. A check nobody finishes expires after ten minutes.
- **New** Every tool in the Studio and the Lab has a colour and a drawing of its own, from Signer preflight to the Privacy lock.
- **New** Widgets, the Lock Screen activity and the Dynamic Island in Assay's own colours. A tick appears only for a verified ending.
- **Better** One main action per screen, always within reach, with the reason beside it when it can't be used yet.
- **Better** Millennium and Pinstripe have their own type, title bars and controls. Wallpaper match keeps text readable whatever the picture.
- **Better** Large text gets a layout of its own instead of cut-off rows, and Reduce Motion stops every animation Assay adds.
- **Better** VoiceOver reads out how something went as soon as it is known, and the page scrolls to the answer.
- **Better** Canvas names the folder when two pictures in a project have the same file name.
- **Changed** Bluetooth devices are pinned by touching and holding, or with the pin button on the device page. Characteristics are read and written only after discovery, and a write says whether the device confirmed it.
- **Changed** Resetting network permission also clears what was found. The certificate check no longer goes online for missing issuers.
- **Changed** Assay asks before it throws away an unfinished scene, an Alchemy chat, a replaced picture that hasn't been exported, or a clock reading.
- **Changed** Apple developer team is now called Developer team.
- **Fixed** A saved layout, or a scene with a layout linked to it, could freeze Assay or open as a blank page.
- **Fixed** A status tick no longer appears in widgets when nothing has been checked.

## 0.3.0 (8) — readiness review candidate
- Home and Studio use the supplied Fold glyphs and scalable text. Demo no longer advertises an active backup or a fixed health score.
- Receipt history now refuses to overwrite corrupt or unreadable data; the write gate checks risk and capability, and an unverified write stops the batch.
- AI and network diagnostics distinguish private LAN, carrier NAT and global or malformed addresses. Regression checks run offline.
- Added the display preset copy, two-sample clock check and standard Mac USB handoff. None resets protected iPhone settings.
- PR builds and pushes to main run checks with read-only repository permissions. See the [readiness notes](docs/audit/READINESS-20NOV.md).

## 0.3.0 (3) — Device utilities
- Compare a reported status clock to actual system time, and check a local preset log for the two exact display settings; this does not reset SpringBoard.
- Create and undo Assay scenes; export new palette artwork at the display’s native resolution.
- File Vault checkpoints selected documents and verifies restored copies without overwriting originals.
- Signet matches a public signing certificate to profiles for specified bundle IDs without requesting a private key.
- Failed receipt items no longer count as verified changes. Old engine readings are cleared when you switch engines.

## Unreleased · Build 7 audit
- Applied the supplied Fold masters, reduced decorative copy, strengthened caption contrast and removed ambiguous evidence abbreviations.
- Added Home Screen layout recipes with a manual placement checklist, Palette Lab, scene exchange, local crash review and a saved test bench.
- Tightened undo: only verified changes from the selected engine, with newer overlapping edits and uncertain history refused.
- Added `docs/audit/REQUESTS.md`, a request-to-code audit that distinguishes source, fixture, simulator and device evidence.

## Unreleased · Build 6 review
- Signet reads bounded per-target entitlement evidence from executables, with explicit Unknown states for unsupported or malformed binaries.
- Added a verified Assay build library, preset import/export review, optional Assay-only privacy lock and supporter purchase client. No App Store, TestFlight or signed-device verification yet.
- Repeat File Vault checkpoints reuse verified blobs without writing duplicate payloads.

## Unreleased · Studio and Lab integration
- **Analyse with Minis**: review an allowlisted snapshot, optionally add receipt summaries or counts from an imported backup log, then share or export. A local read-only MCP server compares user-approved exports. No pairing file or model key required.
- **Engine status** now distinguishes public iPhone checks from unimplemented system writes. The review sheet allows previews, not live writes, on real-device engines.
- Added [four feature test cards](docs/features/README.md): Bluetooth notebook, local network inventory, Signet IPA inspection and Alchemy chat. Simulator coverage is not live hardware or provider verification.
- Added an explicit, advice-only AI second opinion in Diagnose; keyword matching still works offline.
- Scoped custom AI credentials and hosted consent to their configured endpoints; credentials are never sent over HTTP.

## 0.2.0 — Phase 1 · Safety core
- **New** Every change goes through one pipeline: current value re-read, exact diff shown, written, read back, receipt kept.
- **New** Undo history: per-change undo, and Restore to before Assay. Changes that couldn't be read first are listed as not undoable.
- **New** Device check produces findings with evidence; Diagnose matches a described or picked problem to a cause with confidence.
- **New** Fix sheet with dry run, risk tier, "I understand" gate for Caution, and a "Is it fixed?" check only you can answer.
- **Changed** UI rebuilt on native iOS components: system tab bar, grouped lists, vector mark. Removed gradients, glows, shimmer, floating tiles, blend modes and springs.
- **Fixed** iPhone-only target (was also advertising iPad).

## 0.1.0 — Phase 0 · Foundation (in progress)
- **New** Fold design system: five themes (Light, Dark, Millennium, Pinstripe, Wallpaper match), springs, haptics, tags, pills, rings.
- **New** App shell with a morphing floating tab bar, search launcher and toasts.
- **New** Onboarding with your engine choice: Mac companion (fastest) or iPhone only (most private), plus a Demo engine.
- **New** Home: greeting, device chip, health and backup cards, Studio carousel, Needs-you queue.
- **New** Lab device passport from real iOS APIs, every value tagged Observed or Unknown.
- **New** Appearance with live theme previews; Engine settings.
- **Honest** Modules not built yet say so, with their roadmap phase.
- **CI** Manual-only workflow: simulator screenshots or unsigned IPA.
