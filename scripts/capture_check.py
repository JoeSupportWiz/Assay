#!/usr/bin/env python3
"""Look at simulator screenshots without an image library.

  capture_check.py same A.png B.png   succeeds if both show exactly the same picture
  capture_check.py page A.png B.png   succeeds if both show the same page, whatever iOS does with its status bar and home indicator
  capture_check.py page A.png B.png 0.2   the same, with up to a fifth of the lines different: glass is never drawn twice alike
  capture_check.py empty A.png        succeeds if there is nothing between the navigation bar and the tab bar
"""
import struct
import sys
import zlib


def parts(path):
    """Size, bytes per pixel and packed pixels of a PNG. Dates and other notes in the file are left out."""
    with open(path, "rb") as file:
        data = file.read()
    at, packed, size = 8, [], None
    while at + 8 <= len(data):
        length, kind = struct.unpack(">I4s", data[at:at + 8])
        body = data[at + 8:at + 8 + length]
        if kind == b"IHDR":
            width, height, depth, colour = struct.unpack(">IIBB", body[:10])
            size = (width, height, {0: 1, 2: 3, 4: 2, 6: 4}[colour] * depth // 8)
        elif kind == b"IDAT":
            packed.append(body)
        at += length + 12
    return size, b"".join(packed)


def page(path):
    """The lines between the status bar and the home indicator."""
    (width, height, pixel), packed = parts(path)
    rows, line = zlib.decompress(packed), 1 + width * pixel
    return [rows[y * line:(y + 1) * line] for y in range(height // 15, height * 19 // 20)]


def apart(one, other):
    """The share of a page's lines that differ between two pictures."""
    first, second = page(one), page(other)
    return sum(a != b for a, b in zip(first, second)) / len(first) if len(first) == len(second) else 1


def busy(path):
    """The share of lines, in the middle two thirds of the screen, that hold anything but plain ground."""
    (width, height, pixel), packed = parts(path)
    rows, line = zlib.decompress(packed), 1 + width * pixel
    middle = range(height // 6, height * 5 // 6)
    # PNG stores a line as its difference from the pixels beside or above it, so plain ground is all noughts after the first pixel.
    plain = sum(rows.count(0, y * line + 1 + pixel, (y + 1) * line) == line - 1 - pixel for y in middle)
    return 1 - plain / len(middle)


if __name__ == "__main__":
    if sys.argv[1:2] == ["same"] and len(sys.argv) == 4:
        sys.exit(parts(sys.argv[2]) != parts(sys.argv[3]))
    if sys.argv[1:2] == ["page"] and len(sys.argv) in (4, 5):
        sys.exit(apart(sys.argv[2], sys.argv[3]) > float((sys.argv[4:] or [0])[0]))
    if sys.argv[1:2] == ["empty"] and len(sys.argv) == 3:
        sys.exit(busy(sys.argv[2]) > 0.02)
    sys.exit(__doc__)
