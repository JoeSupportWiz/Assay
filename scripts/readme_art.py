#!/usr/bin/env python3
"""Draw the README pictures from the simulator screens. Needs Pillow and the Inter typeface.

  python3 scripts/readme_art.py                         reads docs/app-screens, writes docs/images
  python3 scripts/readme_art.py --screens DIR --out DIR --fonts DIR

Every phone in these pictures is a capture of the running app. Nothing is mocked up.
"""
import argparse
import math
import re
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
FONTS = ["/usr/share/fonts/opentype/inter", "/usr/share/fonts/inter", "/Library/Fonts", str(Path.home() / "Library/Fonts")]
FINE = 2                                    # drawn at twice the size, then brought down
ACROSS, UP = math.cos(math.pi / 6), 0.5     # the Fold mark's angle: upright sheets seen at 30 degrees

INK, PAPER = "#111113", "#F3F2EE"
DESK = "#E5E3DC"                            # a shade under the app's own paper, so that pale screens stand out on it
FIELD = {"peach": "#FFD6BF", "mint": "#BDF3D7", "butter": "#FFE58A"}
SLATE = "#1D1D21"


class Picture:
    def __init__(self, width, height, ground):
        self.size = (width, height)
        self.image = Image.new("RGBA", (width * FINE, height * FINE), ground)

    def put(self, layer, x, y):
        """Lay a picture down at x, y. Whatever hangs over the edge is cut off."""
        x, y = round(x * FINE), round(y * FINE)
        left, top = max(0, -x), max(0, -y)
        right, bottom = min(layer.width, self.image.width - x), min(layer.height, self.image.height - y)
        if right > left and bottom > top:
            self.image.alpha_composite(layer.crop((left, top, right, bottom)), (x + left, y + top))

    def text(self, x, y, words, font, colour, spacing=0.0):
        pen = ImageDraw.Draw(self.image)
        x, y = x * FINE, y * FINE
        for letter in words:
            pen.text((x, y), letter, font=font, fill=colour, anchor="ls")
            x += font.getlength(letter) + spacing * font.size

    def save(self, path, corner=0):
        image = self.image.resize(self.size, Image.LANCZOS)
        if corner:
            image.putalpha(rounded(*self.size, corner))
        if path.suffix == ".webp":
            image.save(path, quality=90, method=6)
        else:
            image.convert("RGB").save(path, optimize=True)
        print(f"{path.name:28} {self.size[0]} x {self.size[1]}  {path.stat().st_size // 1024} KB")


def rounded(width, height, corner):
    mask = Image.new("L", (width * 3, height * 3), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, width * 3 - 1, height * 3 - 1), corner * 3, fill=255)
    return mask.resize((width, height), Image.LANCZOS)


def filled(layer, colour):
    """The same outline in one flat colour."""
    flat = Image.new("RGBA", layer.size, colour)
    flat.putalpha(layer.getchannel("A"))
    return flat


def screen(name, width):
    """One capture with the phone's corners."""
    image = Image.open(SCREENS / f"{name}.png").convert("RGBA")
    width = round(width * FINE)
    image = image.resize((width, round(image.height * width / image.width)), Image.LANCZOS)
    image.putalpha(rounded(*image.size, round(width * 0.104)))
    return image


def sheet(picture, name, width, x, y, edge, depth):
    """An upright sheet on the mark's angle, with a crisp edge."""
    flat = screen(name, width)
    rise = flat.width * UP
    size = (math.ceil(flat.width * ACROSS) + 4, math.ceil(flat.height + rise) + 4)
    slope = UP / ACROSS
    face = flat.transform(size, Image.AFFINE, (1 / ACROSS, 0, -2 / ACROSS, slope, 1, -2 - rise - 2 * slope), Image.BICUBIC)
    body = filled(face, edge)
    for step in range(depth * FINE, 0, -1):
        picture.put(body, x - step * ACROSS / FINE, y - step * UP / FINE)
    picture.put(face, x, y)


def mark(height, colour):
    """The Fold mark, drawn from brand/svg/symbol.svg."""
    scale = height * FINE * 4 / 71.5
    mask = Image.new("L", (math.ceil(50 * scale) + 8, math.ceil(71.5 * scale) + 8), 0)
    pen = ImageDraw.Draw(mask)
    for outline in re.findall(r' d="([^"]+)"', (ROOT / "brand/svg/symbol.svg").read_text()):
        words, points, at = re.findall(r"[MLQVHZ]|-?\d+\.?\d*", outline), [], (0.0, 0.0)
        while words:
            step = words.pop(0)
            if step == "Z":
                continue
            if step == "V":
                curve = [(at[0], float(words.pop(0)))]
            elif step == "H":
                curve = [(float(words.pop(0)), at[1])]
            elif step == "Q":
                (ax, ay), (bx, by), (cx, cy) = at, *[(float(words.pop(0)), float(words.pop(0))) for _ in range(2)]
                curve = [((1 - t) ** 2 * ax + 2 * (1 - t) * t * bx + t * t * cx,
                          (1 - t) ** 2 * ay + 2 * (1 - t) * t * by + t * t * cy) for t in (k / 12 for k in range(1, 13))]
            else:
                curve = [(float(words.pop(0)), float(words.pop(0)))]
            points += curve
            at = curve[-1]
        pen.polygon([((x - 17) * scale, (y - 5.5) * scale) for x, y in points], fill=255)
    mask = mask.resize((mask.width // 4, mask.height // 4), Image.LANCZOS)
    drawn = Image.new("RGBA", mask.size, colour)
    drawn.putalpha(mask)
    return drawn


def inter(style, size):
    for folder in FONTS:
        for name in (f"InterDisplay-{style}.otf", f"InterDisplay-{style}.ttf", f"Inter-{style}.otf", f"Inter-{style}.ttf"):
            if (Path(folder) / name).is_file():
                return ImageFont.truetype(str(Path(folder) / name), size * FINE)
    raise SystemExit("Inter isn't installed. Get it from https://rsms.me/inter or point --fonts at it.")


def cover(mode, name, size=(2000, 1000), width=467, start=(77, -333), title=(1486, 76, 122), corner=36):
    """Five tools fanned out like the mark, with the name in the open corner."""
    light = mode == "light"
    ink, quiet = (INK, "#66666D") if light else (PAPER, "#A3A3AB")
    picture = Picture(*size, DESK if light else SLATE)
    apart = width * 0.786
    for place, page in enumerate(["14-signet", "09-gild", "01-home", "12-bluetooth", "24-cards"]):
        sheet(picture, f"{page}-{mode}", width, start[0] + ACROSS * apart * place, start[1] + UP * apart * place,
              INK if light else "#5A48B8", round(width / 56))
    x, y, letter = title
    picture.put(mark(letter * 0.87, ink), x, y)
    picture.text(x + letter * 0.79, y + letter * 0.8, "Assay", inter("Bold", round(letter)), ink, -0.035)
    picture.text(x + 2, y + letter * 1.42, "Shows its work.", inter("Medium", round(letter * 0.36)), quiet, -0.015)
    picture.save(OUT / name, corner)


def row(mode, name, hue, pages, width=400, gap=78, edge=83):
    """Four screens side by side, on one of Assay's colours by day and on slate by night."""
    light = mode == "light"
    tall = round(width * 2436 / 1125)
    picture = Picture(len(pages) * width + (len(pages) - 1) * gap + 2 * edge, tall + 2 * edge, FIELD[hue] if light else SLATE)
    for place, page in enumerate(pages):
        page = page if (SCREENS / f"{page}.png").is_file() else f"{page}-{mode}"
        phone, x = screen(page, width), edge + place * (width + gap)
        picture.put(filled(phone, INK if light else "#5A48B8"), x + 9, edge + 9)
        picture.put(phone, x, edge)
    picture.save(OUT / f"{name}-{mode}.webp", 36)


def looks(name="themes", width=344, gap=56, edge=56):
    """Home in all five themes, each on its own ground."""
    grounds = [("light", "#E9E8E3"), ("dark", "#26262B"), ("millennium", "#D9D5C1"), ("pinstripe", "#A9B2BD"), ("wallpaper", "#4B2F9E")]
    strip, tall = width + gap, round(width * 2436 / 1125)
    picture = Picture(strip * len(grounds), tall + 2 * edge, PAPER)
    pen = ImageDraw.Draw(picture.image)
    for place, (theme, ground) in enumerate(grounds):
        pen.rectangle((place * strip * FINE, 0, (place + 1) * strip * FINE, picture.image.height), fill=ground)
        picture.put(screen(f"01-home-{theme}", width), place * strip + gap / 2, edge)
    picture.save(OUT / f"{name}.webp", 36)


if __name__ == "__main__":
    ask = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ask.add_argument("--screens", type=Path, default=ROOT / "docs/app-screens")
    ask.add_argument("--out", type=Path, default=ROOT / "docs/images")
    ask.add_argument("--fonts", help="folder that holds Inter")
    given = ask.parse_args()
    SCREENS, OUT = given.screens, given.out
    if given.fonts:
        FONTS.insert(0, given.fonts)
    OUT.mkdir(parents=True, exist_ok=True)
    for mode in ("light", "dark"):
        cover(mode, f"cover-{mode}.webp")
        row(mode, "make", "peach", ["60-scenes-saved" if mode == "light" else "60-scenes-saved-dark", "09-gild", "23-canvas", "24-cards"])
        row(mode, "inspect", "mint", ["42-lab-checked", "12-bluetooth", "18-clock-evidence", "14-signet"])
        row(mode, "receipts", "butter", ["04-symptom", "05-fix-review", "43-fix-result", "06-history"])
    looks()
    # The card GitHub shows when someone shares a link. Upload it under Settings, Social preview.
    cover("light", "social-preview.png", (1280, 640), 300, (24, -214), (936, 50, 82), 0)
