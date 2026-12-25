# Palette Lab

Takes five colours from a picture for a scene.

**Where:** **Scenes → Save this look**, or **New scene** once you have one, then **Take colours from a picture**

<p align="center">
  <img src="../app-screens/62-palette-lab.png" width="240" alt="Five colours beside the picture they came from.">
</p>

## Use it

1. Choose a JPEG, PNG or HEIC from Files, up to 20 MB.
2. Pull out a colour to change it, or to check black and white text on it. A changed colour stays put when you try another picture, unless you turn **Keep for the next picture** off.
3. Tap **Use these colours**. They go into the scene you’re editing, lightest first. The scene is saved separately.

## Good to know

- The picture is read on this phone and isn’t kept.
- When a picture has fewer than five distinct colours, Assay fills the gaps with tints and shades and labels them **Derived tone**.
- The contrast figure compares text with one solid colour. It can’t promise that a clock will be readable over the whole picture.

## In the code

`App/Features/PaletteLab/PaletteLabReader.swift` shrinks the picture. `PaletteLabCore.swift` groups similar colours by how often they appear and keeps the chosen ones apart. Checks: `tests/palette-lab`.
