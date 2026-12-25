#!/usr/bin/env python3
"""Write the pages that show a folder of screenshots: python3 scripts/screens_page.py docs/app-screens

A file name starts with a number, which says where the picture goes, and may end with a theme, a text size or "contrast".
"""
import pathlib
import re
import sys

LOOKS = {"light": "", "dark": ", dark", "millennium": ", Millennium", "pinstripe": ", Pinstripe", "wallpaper": ", Wallpaper match"}

# What each picture is called. The order here is the order on the page.
NAMES = {
    "onboarding": "First run", "home": "Home", "old-home": "Home, Millennium", "home-checked": "Home, after a check", "home-lower": "Home, further down",
    "scenes": "Scenes", "scenes-library": "Scenes", "scenes-saved": "Scenes, three saved", "scenes-active": "Scenes, one in use", "scene-editor": "Editing a scene",
    "scene-review": "Before you switch", "palette-lab": "Palette Lab", "layout": "Layout planner", "layout-saved": "Saved layouts",
    "layout-review": "A saved layout", "layout-guide": "Placing the icons", "scene-transfer": "Sharing scenes", "scene-import": "Reading a scene file",
    "studio": "Studio", "gild": "Gild", "gild-lower": "Gild, further down", "gild-unread": "Gild, values not read", "tweak": "One setting",
    "setting-staged": "One setting, staged", "staged": "Staged changes", "preset": "A preset", "preset-files": "Preset files", "preset-import": "Reading a preset file",
    "canvas": "Canvas", "canvas-replaced": "Canvas, a picture replaced", "cards": "Cards", "card-picture": "Cards, with a picture",
    "alchemy": "Alchemy", "alchemy-no-key": "Alchemy, without a key", "alchemy-setup": "What goes along", "alchemy-consent": "Before anything is sent",
    "alchemy-chat": "Alchemy, a demo reply", "ai-provider": "An AI provider",
    "signet": "Signet", "old-signet": "Signet, Pinstripe", "signet-opening": "Signet, before a file", "signet-error": "A file it can’t read", "signet-lower": "Signet, further down",
    "signet-target": "One extension", "signet-matrix": "Entitlement matrix", "signet-diff": "Requested vs allowed", "signet-expiry": "Profile expiry",
    "signet-receipt": "Build receipt", "signer-preflight": "Signer preflight", "preflight": "Signer preflight, checked", "apple-team": "Developer team",
    "team": "Before Apple is asked", "team-profile": "A profile, ready to save", "build-library": "Assay builds", "builds-listed": "Choosing a build",
    "builds": "A checked build",
    "lab": "Lab", "lab-checked": "Lab, after a check", "lab-lower": "Lab, further down", "diagnose": "Diagnose", "symptom": "One problem",
    "fix": "Review a fix", "fix-review": "Review a fix", "review": "Review a fix", "fix-running": "A fix, running", "fix-dry-run": "A dry run",
    "fix-result": "A fix, read back", "result": "A fix, read back", "receipt": "A receipt", "history": "Undo history",
    "clock": "Clock check", "clock-evidence": "Clock & Lock Screen", "clock-wait": "Clock check, one reading", "clock-result": "Clock check, two readings",
    "bluetooth": "Bluetooth", "ble-device": "A Bluetooth device", "ble-connected": "Connected", "ble-write": "Writing a value", "ble-sent": "After writing",
    "ble-log": "The session log", "network": "Local network", "network-scope": "Before you start", "network-typed": "An address you type",
    "network-lost": "Connect time", "network-expired": "A certificate", "network-report": "The report, before it goes", "crash-review": "Crash review", "crash": "Crash review", "crash-example": "A crash report, read",
    "bench": "Test bench", "bench-run": "Test bench, after a run", "minis": "Minis report", "minis-review": "Reading the report", "minis-reviewed": "Minis report, reviewed",
    "file-vault": "File Vault", "display-preset": "Display preset", "preset-read": "Display preset, read", "usb-handoff": "USB backup", "mac-helper": "The Mac helper",
    "usb-pending": "A request, saved", "usb-completed": "Backup completed", "usb-failed": "Backup failed",
    "more": "More", "appearance": "Appearance", "engine": "Engine", "privacy-lock": "Privacy lock", "supporter": "Support Assay",
    "onboarding-engine": "First run, choosing an engine", "locked": "Locked", "surfaces": "Widgets and Live Activities", "surfaces-tinted": "Widgets, tinted",
}

IN_USE = [
    ("Home, Lab and receipts", range(41, 50)),
    ("Gild", range(50, 60)),
    ("Scenes, Canvas and Cards", range(60, 66)),
    ("Alchemy", range(70, 75)),
    ("Signet and signing", (*range(75, 80), 92, 93, 94)),
    ("Bluetooth and the network", range(80, 90)),
    ("Checks, copies and backups", (*range(66, 70), 90, 91, 95)),
    ("First run, lock and widgets", range(96, 99)),
]

PAGES = [
    ("README.md", "Pages", "Every screen", "Taken by CI in the iOS Simulator, so the clock says 9:41. Unless a page says otherwise, the values come from the sample device. "
     "[Take them yourself](../TESTING.md#photograph-the-app)."),
    ("in-use.md", "In use", "Screens in use", "What the pages look like once something has happened: a check has run, a file has been read, an answer has come back."),
    ("themes-and-sizes.md", "Themes and sizes", "Themes and sizes", "The same pages in the other three themes, with large text, with Increase Contrast, and on the smallest and the largest iPhone."),
]


def place(stem):
    """(page, section, order in the section, caption) for one file name."""
    number, _, name = stem.partition("-")
    number = int(number) if number.isdigit() else 99
    look = name.rpartition("-")[2]
    look = look if look in LOOKS else ""
    name = name.removesuffix("-" + look) if look else name
    if size := re.match("(smallest|largest)-", name):
        page, section, name = 2, f"The {size[1]} iPhone", name[size.end():]
    elif text := re.search("-(large|largest)-text$|-accessibility$", name):
        page, section, name = 2, "The largest text iOS has" if text[1] == "largest" else "Large text", name[:text.start()]
    elif name.endswith("-contrast"):
        page, section, name = 2, "Increase Contrast", name.removesuffix("-contrast")
    elif look and LOOKS[look][2:3].isupper():
        page, section = 2, "Millennium, Pinstripe and Wallpaper match"
    elif number < 41:
        page, section = 0, "Light and dark"
    else:
        page, section = 1, next((title for title, numbers in IN_USE if number in numbers), "More")
    caption = NAMES.get(name, name.replace("-", " ").capitalize()) + LOOKS.get(look, "")
    order = list(NAMES).index(name) if name in NAMES else len(NAMES)
    return page, section, (order, name, list(LOOKS).index(look) if look else 0), caption


def table(shots, across):
    cells = [f'<td align="center" valign="top"><img src="{stem}.png" width="200" alt="{caption}"><br><sub>{caption}</sub></td>' for _, stem, caption in sorted(shots)]
    rows = ("<tr>" + "".join(cells[i:i + across]) + "</tr>" for i in range(0, len(cells), across))
    return "<table>\n" + "\n".join(rows) + "\n</table>\n"


def main(folder):
    sections = [{} for _ in PAGES]
    sections[1] = {title: [] for title, _ in IN_USE}
    sections[2] = {title: [] for title in ("Millennium, Pinstripe and Wallpaper match", "Large text", "The largest text iOS has", "Increase Contrast", "The smallest iPhone", "The largest iPhone")}
    for path in folder.glob("*.png"):
        page, section, order, caption = place(path.stem)
        sections[page].setdefault(section, []).append((order, path.stem, caption))
    there = [number for number, found in enumerate(sections) if any(found.values())]
    for number, (file, _, title, intro) in enumerate(PAGES):
        if number and number not in there:
            continue
        text = f"# {title}\n\n{intro}\n"
        if len(there) > 1:
            text += "\n" + " · ".join(f"**{PAGES[n][1]}**" if n == number else f"[{PAGES[n][1]}]({PAGES[n][0]})" for n in there) + "\n"
        for section, shots in sections[number].items():
            if shots:
                heading = f"\n## {section}\n" if number else ""
                text += f"{heading}\n{table(shots, 3 if section.startswith('Millennium') else 4)}"
        (folder / file).write_text(text, encoding="utf-8")


if __name__ == "__main__":
    main(pathlib.Path(sys.argv[1]))
