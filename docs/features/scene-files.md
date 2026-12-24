# Scene files

Shares one scene as a small JSON file, or reads one before you save it.

**Where:** **Scenes → Share or import a scene**

<p align="center">
  <img src="../app-screens/64-scene-transfer.png" width="240" alt="Choose a scene to share, or a file to import.">
  <img src="../app-screens/64-scene-import.png" width="240" alt="A scene from a file, shown in full before it’s saved.">
</p>

**To share,** choose a scene and tap **Review export**. You see the exact contents of the file. The name is always included, so check it. Notes are left out unless you turn them on. Then **Export to Files**.

**To import,** choose a file and read every field, then **Save as new scene** or cancel. An import never activates a scene, replaces one or opens a link.

## The format

```json
{
  "schema": "assay.scene.v1",
  "name": "Evening",
  "theme": "wallpaper",
  "palette": ["#FBE5C8", "#F0B49E", "#B78198", "#725C83", "#302B45"],
  "widgetNote": "Place the clock by hand."
}
```

| Field | Rule |
| --- | --- |
| `schema` | `assay.scene.v1` |
| `name` | 1 to 80 characters, at most 320 bytes, no spaces at either end |
| `theme` | `auto`, `light`, `dark`, `millennium`, `pinstripe` or `wallpaper` |
| `palette` | Five `#RRGGBB` colours, in order |
| `wallpaperNote`, `iconNote`, `widgetNote` | Optional. Up to 2,000 characters and 8,000 bytes each |

A file is one UTF-8 object of at most 64 KB. Unknown or repeated fields, nulls, wrong types, control characters and other versions are refused. Notes may contain tabs and new lines.

It carries no picture, account, device or signature, so it doesn’t prove who made it.

## In the code

`App/Features/SceneTransfer/ScenePacket.swift`. Checks: `tests/scene-transfer`.
