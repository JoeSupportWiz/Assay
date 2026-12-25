# Scenes

Saves a look for Assay, a theme and five colours, so you can compare it, switch to it and switch back.

**Where:** the **Scenes** tab

<p align="center">
  <img src="../app-screens/60-scenes-saved.png" width="240" alt="The look in use, with saved scenes side by side below it.">
  <img src="../app-screens/61-scene-review.png" width="240" alt="Assay now, and Assay with this scene.">
  <img src="../app-screens/61-scene-editor.png" width="240" alt="Editing a scene: its name, theme and palette.">
</p>

## Use it

1. Tap **Save this look**, or **New scene**. Name it and choose a theme and a palette. Notes about wallpaper, icons and widgets are there if you want them.
2. Tap **Save**. Nothing changes yet.
3. Open the scene to see **Now** beside **With this scene**, then tap **Activate scene**.
4. **Undo activation** in Scenes puts the last look back.

| To | Do this |
| --- | --- |
| Make a wallpaper | Open a scene, choose **Paper** or **Gradient** and export a PNG at your screen’s size. Set it in iOS yourself. |
| Take colours from a picture | Use [Palette Lab](palette-lab.md) in the editor. |
| Plan where icons go | Use the [Layout planner](layout-planner.md). |
| Send a scene to someone | Use [Scene files](scene-files.md). |

## Good to know

- A scene changes how Assay looks. iOS doesn’t let apps read or set your wallpaper, icons or widgets, so those stay yours to arrange.
- Undo covers the latest activation. It goes once you change the look some other way.
- Editing or deleting a scene leaves the look you’re using alone.
- Scenes are kept on this phone. If the library can’t be read, Assay says so and doesn’t write over it.

## In the code

`App/Features/Scenes`. `SceneLibraryState.swift` holds the rules for saving, activating and undoing. Checks: `tests/scenes`.
