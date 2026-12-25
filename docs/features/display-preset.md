# Display preset copy

Turns two display switches off in a copy of a GoldenNugget preset, so the preset stops bringing them back.

**Where:** **Lab → Edit a display preset copy**. It isn’t there in Demo: choose **iPhone only** or **Mac companion** under **More → Engine** first.

<p align="center">
  <img src="../app-screens/67-display-preset.png" width="240" alt="The page before a preset is chosen.">
  <img src="../app-screens/67-preset-read.png" width="240" alt="A preset with one switch to turn off and one already off.">
</p>

Choose a preset you exported from GoldenNugget Mobile, or its `autosave.json`. Assay looks at two entries and nothing else.

| Switch | What it does | Key |
| --- | --- | --- |
| Recording clock override | Keeps the status bar at 9:41 | `SBShowStatusBarOverridesForRecording` |
| Red or green unlock line | Draws a line across the Lock Screen | `SBShowAuthenticationEngineeringUI` |

If either is on, Assay saves a new file with both off. Every other byte stays the same, and your original isn’t touched.

## Limits

- It edits a file, not the iPhone. It doesn’t undo a change that has already been made.
- It reads version 2 JSON presets up to 2 MB. A file with repeated fields or an entry it doesn’t expect is refused.

## In the code

`App/Features/DisplayPreset/DisplayPresetCopy.swift`. Checks: `tests/display-preset`.
