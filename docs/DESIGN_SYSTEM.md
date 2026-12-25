# How the interface is built

The [original design spec](archive/DESIGN_SPEC.md) is where Assay’s look came from. This page describes what the app does today, and what to reach for when you add a screen. The code is in `App/DesignSystem`.

## The idea

The Fold mark is flat sheets pulled apart at 30 degrees. Every screen opens the thing it is about in the same way, and everything around it is plain, native iOS.

- **Solid** means Assay read it. **Half solid** means it was worked out. **Dashed** means iOS doesn’t say, or nothing has been written yet.
- A part is only drawn when there is a fact behind it. No sample charts, no scores.
- Depth is a crisp second sheet, 5 points across and 6 down. No shadows, glows or blurred shapes.

## What makes a page

1. One thing gets the top of the page and the most room: a picture of the setting, the signal on a ruler, the receipt, the two clock readings.
2. At most one featured surface, for the page’s own answer. Many pages need none.
3. Rows sit in slabs with hairlines between them. Never a card inside a card.
4. Rows fade out under the clock, under the navigation bar, above the main action and, from iOS 26, above the tab bar. The main action is pinned above the tab bar and names what happens. When it can’t be used, the reason stands beside it. When there is nothing to do, there is no bar.
5. A result appears next to the thing that caused it. Mark it with `.outcome()`: VoiceOver reads it out, and the page scrolls to it if it landed out of sight.
6. An empty page says what goes there and offers the one action that fills it.

## The pieces

| Use | For |
|---|---|
| `Page("Title", second:, hue:, art:, desk:)` | Every screen: the ground, margins, two-line heading and toolbar title. `hue` and `art` give a tool its colour and drawing; `desk` runs that colour down behind the first thing on the page. A tool shares the colour of the one it belongs to: everything for signing is butter. Most settings, sheets and pages deeper inside a tool stay plain. A page about one device has a colour, and Preset files, Mac helper and Privacy lock have a drawing too |
| `SheetPage { Page… }` | A page in a sheet. Present it with `.environment(\.theme, t)`, because sheets don’t inherit the theme |
| `Slab("Title", note:, demo:)` | A group of rows with its small print and, once per card, its Demo stamp |
| `RowLink`, `RowPush`, `RowAction`, `RowRemove`, `ValueRow`, `ChoiceRow`, `FieldRow`, `PickerRow`, `StepRow`, `Notice`, `WorkingRow` | The rows. Plain `Toggle` and `DisclosureGroup` pick up the same style |
| `PictureLine { … }` | A picture beside its words, or above them once the text is too large to share the line |
| `EmptyPlate` | An empty state with its one action |
| `.pinned(when:, docked:) { … }` | The main action. Use `when:` to take it away. Branching around the page instead rebuilds it, which drops the keyboard and the scroll position. `docked` is for a bar that asks a question: a hairline ends the page above it |
| `BarNote("…")` | The line above the main action: what it needs, or what it did. Two short sentences break between them |
| `RowAction(…, asking:)`, `RowRemove`, or `.confirmationDialog` on the button that asks | Before something is thrown away on purpose. From iOS 26 the question opens from the view it is attached to, so never attach it to the page. Use an `.alert` when a tap elsewhere would lose work, or when the button is gone by then |
| `.leaves(when: done)` | Closing a page or sheet from code. Don’t read `dismiss` in a pushed page: if the page also holds links, iOS can redraw it for ever and it never appears |
| `PrimaryButtonStyle`, `SecondaryButtonStyle`, `SmallButtonStyle(tone:)`, `CardButtonStyle`, `ChipStyle` in a `ChipRow` | Buttons |
| `.featureSurface()`, `.workSurface()`, `.tileSurface(hue)`, `.accentSurface()`, `.slabSurface()` | Ink with the offset sheet; the person’s own picture on that sheet; a module’s colour; butter for work in progress; plain paper |
| `EvidenceMark`, `RiskMark`, `ValuePill`, `Tag`, `DemoStamp` | How Assay knows, how risky it is, what a value is. Each always has its word. A tick is only for something that was read back or verified |
| `Slip`, with a `SlipHead` and a `HallmarkRow` of `Hallmark`s | A receipt, or a report on its way to being one. Dashed until it has happened. The head and the marks stack once the text is large |
| `Fingerprint` | A long digest in groups of eight, copied by touching and holding |
| `SettingPicture`, `SymptomPicture`, `ToolArt`, `ArtTile`, `SceneFigure`, `PageFigure` | The drawings. Enlarge them with `scale:` or a frame |
| `.typeStyle(role)`, `.figureStyle(size)` | All text. Both follow Dynamic Type |
| `"com.example.app".breakable` | A long name or identifier, so that it breaks after a dot, a slash, a hyphen, an underscore or @, or before a capital inside a word. Without it, iOS adds a hyphen that isn’t part of the name. Only for text nobody can copy |

Colours come from the theme: `t.ink` and `t.ink2` for text, `t.ink3` for chevrons and rules only, `t.card`, `t.line`, `t.tile(hue)`. The pastels and the mark live in `SharedSurfaces/Brand.swift`, so the widgets draw with the same ones.

## Themes

Light, Dark, Millennium, Pinstripe and Wallpaper match. Take corners from `t.listCorner`, `t.tileRadius` and `t.cardRadius`, and clip pills with `t.pill`, and a new screen works in all five. The two homage themes bring their own type, title bar and controls. Wallpaper match builds everything from five colours and nudges them until text is readable.

## Motion

`Motion.settle` for a change of state, `Motion.press` for a touch, `Motion.open` for something being taken apart, `Motion.crossOver` for another look on the whole screen. Once, briefly, to explain what changed. Nothing loops, floats or bounces. What a page reads as it opens is there at once, and only what changes later settles in. With Reduce Motion on, both `settle` and `open` happen at once, so no screen has to check for it.

## Words

UK English, short, verbs first. Say what is true and what isn’t known. An error says what happened and what to do next. Red is only for removing something, and for a change that failed. No exclamation marks and no promises about later versions.

## Accessibility

Dynamic Type everywhere, with one column where two would crowd. At the very largest sizes a pinned bar stops growing, because a bar can’t scroll, and a question it would ask moves onto the page. 44 point targets. Colour is never the only sign. With Increase Contrast on, `Theme.clearer` makes the grey text stronger and gives every card, row and quiet button an edge. Around anything that isn’t a card, use `t.edge(_:)`, which follows it. Pictures and swatches ignore Smart Invert, because their colours are the point. Drawings are hidden from VoiceOver when the words beside them say the same.

## Adding a screen

1. Build it from `Page` and `Slab`. Read `HomeView`, `FixViews` and `CanvasRootView` first.
2. Keep models free of SwiftUI. The tests in `tests/` compile many of them on their own with plain `swiftc`.
3. Give CI a way in: a route in `App/Core/PreviewRoutes.swift`, `-state your-name` through `AssayPreviewArguments.state`, or `.previewPage("your-name")` for a page behind a tap. None of these exist in release builds.
4. Add the capture to `scripts/screenshots.sh`, run **Actions › Assay iOS CI** with the `pages`, `states` or `themes` set, and look at it in light, dark and at a large text size.
