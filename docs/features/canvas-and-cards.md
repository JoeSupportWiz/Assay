# Canvas and Cards

<p align="center">
  <img src="../app-screens/23-canvas-light.png" width="240" alt="Canvas with the sample artwork open.">
  <img src="../app-screens/65-canvas-replaced.png" width="240" alt="A layer with its replacement, ready to export.">
  <img src="../app-screens/24-cards-light.png" width="240" alt="Cards, with three colourways and an export button.">
</p>

## Canvas

Swaps the pictures inside a wallpaper project and saves the result as a new copy. **Studio → Canvas**

1. Look at the sample, or choose a ZIP-based project such as a `.tendies` file.
2. Pick a picture and tap **Choose a replacement**. It’s cropped from the centre to the original’s size.
3. Export the copy, open it in your wallpaper app and check it there. The file you opened stays as it was.

- Canvas shows PNG, JPEG, HEIC and WebP pictures, and replaces PNG ones.
- Animation files are counted and never run. There’s no timeline editor.
- Projects can be up to 96 MB, with 3,000 entries of up to 8 MB each. Everything you don’t replace keeps its contents; the ZIP’s own dates and flags are written afresh.
- Assay doesn’t install wallpapers and hasn’t tested how iOS plays an edited copy.

## Cards

Designs card art and exports it as a 1600 × 1000 PNG. **Studio → Cards**

Choose Dune, Fjord or Iris, write a title and a caption, and turn the contour lines on or off. You can lay your own picture over the colours, up to 20 MB. Assay remembers the words and colours. The picture is used only while the page is open.

It’s artwork. It doesn’t make a Wallet pass or change a payment card.

## In the code

`App/Features/Canvas`, `App/Features/CardArt` and `App/Features/Art`. Checks: `tests/canvas` swaps a picture in the sample, reads it back and confirms that everything else is unchanged.
