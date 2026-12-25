"""What the capture script asks of a screenshot: has it settled, is it empty, and is it still the same page?"""
import pathlib
import struct
import sys
import tempfile
import unittest
import zlib

sys.dont_write_bytecode = True
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[2] / "scripts"))
import capture_check  # noqa: E402

WIDTH, HEIGHT = 40, 120


def png(marks=(), note=b""):
    """A page of plain paper with a dark stroke on each line in `marks`."""
    def chunk(kind, body):
        return struct.pack(">I", len(body)) + kind + body + struct.pack(">I", zlib.crc32(kind + body))
    lines = b""
    for y in range(HEIGHT):
        row = [bytes((243, 242, 238, 255))] * WIDTH
        if y in marks:
            row[10:20] = [bytes((14, 14, 16, 255))] * 10
        flat = b"".join(row)
        # Each pixel as its difference from the one before it, the way iOS writes plain ground.
        lines += b"\x01" + flat[:4] + bytes((flat[i] - flat[i - 4]) % 256 for i in range(4, len(flat)))
    head = chunk(b"IHDR", struct.pack(">IIBBBBB", WIDTH, HEIGHT, 8, 6, 0, 0, 0))
    return b"\x89PNG\r\n\x1a\n" + head + chunk(b"tEXt", b"Date\0" + note) + chunk(b"IDAT", zlib.compress(lines)) + chunk(b"IEND", b"")


class CaptureCheck(unittest.TestCase):
    def setUp(self):
        self.folder = tempfile.TemporaryDirectory()
        self.addCleanup(self.folder.cleanup)

    def file(self, name, data):
        path = pathlib.Path(self.folder.name, name)
        path.write_bytes(data)
        return str(path)

    def test_bars_alone_are_an_empty_page(self):
        bars = self.file("bars.png", png(marks=[*range(4, 12), *range(106, 116)]))
        self.assertEqual(capture_check.busy(bars), 0)

    def test_a_few_words_are_not(self):
        words = self.file("words.png", png(marks=range(50, 56)))
        self.assertGreater(capture_check.busy(words), 0.02)

    def test_the_same_picture_taken_later_is_the_same(self):
        first, second = self.file("a.png", png([60], b"9:41:00")), self.file("b.png", png([60], b"9:41:01"))
        self.assertEqual(capture_check.parts(first), capture_check.parts(second))

    def test_a_moved_line_is_a_change(self):
        first, second = self.file("a.png", png([60])), self.file("b.png", png([61]))
        self.assertNotEqual(capture_check.parts(first), capture_check.parts(second))

    def test_the_status_bar_and_the_home_indicator_do_not_make_another_page(self):
        first, second = self.file("a.png", png([4, 60, 116])), self.file("b.png", png([5, 60, 117]))
        self.assertNotEqual(capture_check.parts(first), capture_check.parts(second))
        self.assertEqual(capture_check.apart(first, second), 0)

    def test_a_moved_line_is_a_small_difference(self):
        first, second = self.file("a.png", png([60])), self.file("b.png", png([61]))
        self.assertTrue(0 < capture_check.apart(first, second) < 0.1)

    def test_another_page_is_a_large_one(self):
        first, second = self.file("a.png", png(range(20, 50))), self.file("b.png", png(range(60, 100)))
        self.assertGreater(capture_check.apart(first, second), 0.5)


if __name__ == "__main__":
    unittest.main()
