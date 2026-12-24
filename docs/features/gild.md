# Gild

Eighteen iOS settings, each with a picture of what it does, the risk and the way back.

**Where:** **Studio → Gild**

<p align="center">
  <img src="../app-screens/09-gild-light.png" width="240" alt="Gild, with presets and settings drawn as small phones.">
  <img src="../app-screens/10-tweak-light.png" width="240" alt="One setting: a picture, its value on the sample device and what it can cause.">
  <img src="../app-screens/11-staged-light.png" width="240" alt="Four settings staged, with a Review button.">
</p>

## Use it

1. Browse by category, or search by name, description or key.
2. Turn a setting on or off to stage it. Nothing changes yet.
3. Tap **Review** to read every value before and after, then apply it to the sample device. You get a [receipt](diagnose.md#receipts-and-undo).

Presets stage several settings at once: **Quiet Home**, **Screen recording** and **Desk mode**.

Each setting has an iOS range. Outside it, Assay says “Needs iOS 18 or later” or “Not verified after iOS 26” and won’t stage it. **More → Expert mode** shows the domain and key behind each one.

On a real iPhone Assay can’t read these settings or apply them. You can still look through them, stage a set and save it as a file.

## Preset files

**Import or export** saves whatever you’ve staged as a JSON file, or reads one that somebody sent you. An import shows each change before you stage it. It never applies anything.

An import can only name settings in the catalogue. Unknown or repeated names, wrong types, values out of range and settings outside the current iOS range are refused, and so is anything over 64 KB or 64 changes. An export holds the exact text you typed and no device data.

## In the code

`App/Core/Catalog.swift` is the catalogue. The screens are in `App/Features/Gild` and `App/Features/PresetFiles`. Checks: `tests/preset-files`.
