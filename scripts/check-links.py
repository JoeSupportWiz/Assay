#!/usr/bin/env python3
"""Check that every link and picture between files in this repository leads somewhere.

Reads the Markdown and HTML pages. Links to the web are left alone.
The old prototype is skipped: its pages work out their own addresses.
"""
import os
import re
import sys
from pathlib import Path
from urllib.parse import unquote

ROOT = Path(__file__).resolve().parent.parent
SKIP = (".git", "build", "Assay.xcodeproj", "docs/archive/prototype")
MARKDOWN = re.compile(r"\]\(\s*<?([^)\s>]+)>?(?:\s+\"[^\"]*\")?\s*\)")
HTML = re.compile(r"\b(?:src|href|srcset)=\"([^\"]+)\"")
CODE = re.compile(r"```.*?```|`[^`\n]*`", re.S)


def pages():
    for path in sorted(ROOT.rglob("*")):
        place = path.relative_to(ROOT).as_posix()
        if path.suffix in (".md", ".html") and not place.startswith(tuple(f"{s}/" for s in SKIP)):
            yield path


def there(path):
    """Whether a path exists with exactly this spelling. A Mac doesn't mind about capitals, but GitHub does."""
    here = ROOT
    for part in path.relative_to(ROOT).parts:
        if not here.is_dir() or part not in os.listdir(here):
            return False
        here = here / part
    return True


def anchors(path):
    """The addresses GitHub gives a page's headings."""
    seen, found = {}, set()
    for line in re.sub(r"```.*?```", "", path.read_text(encoding="utf-8"), flags=re.S).splitlines():
        heading = re.match(r"#{1,6}\s+(.*?)\s*#*$", line)
        if not heading:
            continue
        words = re.sub(r"!?\[([^\]]*)\]\([^)]*\)", r"\1", heading[1]).lower()
        name = re.sub(r"[^\w\- ]", "", words).replace(" ", "-")
        found.add(f"{name}-{seen[name]}" if name in seen else name)
        seen[name] = seen.get(name, 0) + 1
    return found


def problems(page):
    text = page.read_text(encoding="utf-8")
    if page.suffix == ".md":
        text = CODE.sub("", text)
        targets = MARKDOWN.findall(text) + HTML.findall(text)
    else:
        targets = HTML.findall(text)
    for target in targets:
        if re.match(r"[a-z][a-z0-9+.-]*:|//", target, re.I) or "${" in target:
            continue
        address, _, anchor = target.partition("#")
        address = unquote(address.partition("?")[0])
        place = page if not address else Path(os.path.normpath(page.parent / address))
        if ROOT not in (place, *place.parents):
            yield target, "leads out of the repository"
        elif not there(place):
            yield target, "isn't there"
        elif anchor and place.suffix == ".md" and anchor not in anchors(place):
            yield target, "has no such heading"


def main():
    count = broken = 0
    for page in pages():
        count += 1
        for target, why in problems(page):
            broken += 1
            print(f"{page.relative_to(ROOT)}: {target} {why}")
    if broken:
        sys.exit(f"{broken} broken links")
    print(f"Every link in {count} pages leads somewhere")


if __name__ == "__main__":
    main()
