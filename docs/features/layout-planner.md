# Layout planner

Plans a Home Screen page around your wallpaper, then walks you through placing it icon by icon.

**Where:** **Scenes → Plan a Home Screen page**

<p align="center">
  <img src="../app-screens/63-layout.png" width="240" alt="A page that fills in as you type app names.">
  <img src="../app-screens/63-layout-guide.png" width="240" alt="Placing the page: the next icon is marked in yellow.">
</p>

## Use it

1. Pick a starter such as **Work**, **Sleep** or **Travel**, or start empty. Name the page.
2. Type the apps, one per line, in order.
3. Choose which two rows to keep clear for the wallpaper’s subject, and room for a small or medium widget.
4. Tap **Save layout**, then **Place it on your iPhone**. Assay shows the next icon and its spot, and you tick each one off.

A page has 24 places. Two clear rows leave 16, a small widget 12 and a medium one 8. Apps that don’t fit are listed and saved, never dropped.

## Good to know

- Every save is a new copy. **Restore as draft** opens an old one without changing it.
- A layout can belong to a scene. Renaming the scene doesn’t break the link. If the scene is gone, Assay says so.
- It’s a sketch. Assay can’t see which apps you have or move an icon, and it leaves out the dock and folders.

## In the code

`App/Features/LayoutStudio`. Checks: `tests/layout-studio`.
