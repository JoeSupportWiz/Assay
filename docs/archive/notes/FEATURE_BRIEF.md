# Assay feature agent brief (read fully before writing code)

You are building ONE feature of Assay, a native SwiftUI iPhone app (iOS 17+), in a private repo at /var/minis/workspace/assay.
You work in a sandbox shell on a phone. There is NO Xcode and NO full type-checker here. You can only syntax-check.

## Hard boundaries
- Create files ONLY inside your own folder: App/Features/<YourFeature>/ and, if you need models, App/Core/<YourFeature>*.swift (prefix every type with your feature name to avoid collisions).
- DO NOT edit any existing file. Do not touch AppModel.swift, AppShell.swift, StudioView.swift, LabView.swift, MoreView.swift, anything in App/DesignSystem or SharedSurfaces, Catalog.swift, project.yml, scripts or docs outside docs/features/<yourfeature>.md.
- DO NOT run git. The lead merges your files.
- Never print or store secrets. Never claim a capability that iOS doesn't allow. No fake data presented as real: anything simulated must carry a visible "Demo" tag.

## How to check your work (fast, ~1s)
    /usr/local/swift/bin/swift-frontend -frontend -parse -swift-version 5 <files...>
This only parses. Be extra careful with types, optionals, and API names you can't compile. Prefer simple, well-known SwiftUI APIs (Toggle, Button, NavigationLink(value:), TextField, Picker, DisclosureGroup) inside the pieces in docs/DESIGN_SYSTEM.md. Avoid anything iOS 18+ only. Avoid macros/@Previewable.

## Design rules
Read [docs/DESIGN_SYSTEM.md](../../DESIGN_SYSTEM.md) before you write a view. In short:
- Build every screen from `Page`, `Slab` and the rows in `App/DesignSystem/Page.swift`. `Page` is a scroll view, so nothing inside it is a `List`, `Form` or `Section`.
- The one main action goes in `.pinned(when:) { Button("Do the thing") { }.buttonStyle(PrimaryButtonStyle()) }`. Never branch around the page to add or remove it.
- One featured surface per page at most. No glows, shadows on cards, blur, blend modes, bounce, looping animation, floating tiles or shimmer.
- Plain labels. No cute greetings. UK English.
- Always pair colour with text. Evidence: `EvidenceMark` or `Tag(style: .observed | .inferred(Int?) | .unknown)`. Risk: `RiskMark(tier)` or `Tag(style: tier.tag)`.
- Text: `.typeStyle(role)` with `t.ink` or `t.ink2` from `@Environment(\.theme) private var t`. `t.ink3` is for chevrons and rules, never for words.
- Anything the real device or network might not provide must say so ("Not available", "Needs …"), never invent values. Sample data is stamped Demo.

## Existing APIs you may CALL (read the files for exact signatures)
- App/DesignSystem/Page.swift: Page, SheetPage, Slab, every row, EmptyPlate, .pinned(when:). Controls.swift: button and chip styles, SearchField. Marks.swift: EvidenceMark, RiskMark, Tag, DemoStamp. Surfaces.swift, Typography.swift, Motion.swift (Motion, Haptics), Receipt.swift (Slip), Artwork.swift and Drawings/ for pictures.
- App/DesignSystem/Theme.swift: Theme. SharedSurfaces/Brand.swift: Palette, ModuleHue (.lilac .sky .mint .butter .peach), FoldMark.
- App/Core/Models.swift: Fact, Evidence (.observed/.inferred(Int)/.unknown), DeviceSnapshot.
- App/Core/Operations.swift: PlistValue, PrefKey, Tier, Change, OperationPlan, Receipt, ReceiptStore.
- App/Core/AppModel.swift: `@Environment(AppModel.self) private var model` gives model.engine, model.snapshot, model.receipts, model.activePlan (set it to an OperationPlan to open the standard review/apply/undo sheet — USE THIS for anything that changes the device), model.show(Toast(...)), model.userName, model.expertMode.
- App/Engine/DeviceEngine.swift: DeviceEngine protocol, OperationRunner.
Any change to the device MUST go through `model.activePlan = OperationPlan(...)` so it gets preview, dry run, read-back, receipt and undo. Never write to the device directly.

## What to deliver
1. Swift files, each starting with `import SwiftUI` (and others you need). Top-level entry: ONE public root view named `<Feature>RootView` (no init params; reads `@Environment(AppModel.self)`), plus any models/services it needs.
2. Keep file count small (2–6 files). Prefer correctness over breadth. Every screen must have loading, empty, error and "not available on this engine" states where relevant.
3. docs/features/<yourfeature>.md: what it does, what is real vs demo vs not-yet-possible, how to test it, known limits.
4. A final message listing: files created, the root view name, any new `AppModel` properties/routes you NEED the lead to add (exact code), and anything you were unsure compiles.

Run the parse check on every file you create and fix every error before finishing.
