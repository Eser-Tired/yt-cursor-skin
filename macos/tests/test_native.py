"""Run with python3 macos/tests/test_native.py on Apple silicon. No external packages."""
import base64
import copy
import json
from pathlib import Path
import plistlib
import struct
import subprocess
import tempfile
import unittest
import uuid
import zlib

ROOT = Path(__file__).resolve().parents[2]
LABELS = "正常选择 帮助选择 后台运行 忙碌 精确选择 文本选择 手写输入 不可用 垂直调整 水平调整 对角调整一 对角调整二 移动 候选选择 链接选择".split()
ROLES = "Arrow Help AppStarting Wait Crosshair IBeam Pen No SizeNS SizeWE SizeNWSE SizeNESW SizeAll UpArrow Hand".split()
RATES = {"Help": 8, "AppStarting": 6, "Wait": 6, "Crosshair": 7}
PNG_SIGNATURE = b"\x89PNG\r\n\x1a\n"


def chunk(tag, data):
    return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data))


def artwork(index, frame, width=96, height=96):
    # An opaque, frame-specific top-left stamp and a translucent bottom-right one.
    upper = bytes([16 * index, 16 * frame, 222, 255])
    lower = bytes([255, 0, 0, 128])
    clear = b"\0" * 4
    pixels = bytearray()
    for y in range(height):
        pixels.append(0)
        if y < height // 3:
            pixels += upper * 32 + clear * (width - 32)
        elif y >= height * 2 // 3:
            pixels += clear * (width - 32) + lower * 32
        else:
            pixels += clear * width
    header = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    return PNG_SIGNATURE + chunk(b"IHDR", header) + chunk(b"IDAT", zlib.compress(pixels)) + chunk(b"IEND", b"")


def broken_styles(style):
    # All chunks have correct CRCs, but the final frame of one animation cannot be decoded.
    header = chunk(b"IHDR", struct.pack(">IIBBBBB", 96, 96, 8, 6, 0, 0, 0))
    rows = bytes(1 + 4 * 96) * 96
    compressed = zlib.compress(rows)
    for stream in (b"not zlib", compressed[:-1], zlib.compress(rows[:len(rows) // 2]),
                   zlib.compress(rows + b"x"), zlib.compress(b"\x05" + rows[1:]), compressed + b"x"):
        image = PNG_SIGNATURE + header + chunk(b"IDAT", stream) + chunk(b"IEND", b"")
        damaged = copy.deepcopy(style)
        damaged["data"][3]["frames"][-1] = base64.b64encode(image).decode()
        yield damaged


def scheme():
    entries = []
    for index, role in enumerate(ROLES):
        rate = RATES.get(role, 0)
        label = LABELS[index]
        frames = [base64.b64encode(artwork(index, j)).decode() for j in range(12 if rate else 1)]
        entries.append(dict(label=label, file=f"{index+1:02}-{label}-{role}.{'ani' if rate else 'cur'}",
                            rate=rate, frames=frames, poster=frames[0],
                            hots=[[0, 0], [index, 47 - index], [0, 0], [0, 0]]))
    return dict(name="01-水彩贴纸风", data=entries)


def preview(path, styles, heading="试验用图"):
    html = (ROOT / "assets/preview.html").read_text(encoding="utf-8")
    payload = json.dumps(styles, ensure_ascii=False, separators=(",", ":")).replace("<", "\\u003c")
    path.write_text(html.replace("{{title}}", heading).replace("/*payload*/", payload), encoding="utf-8")


# Independent expectations, in source role order. Pen and UpArrow have no Mac alias.
ALIASES = [
    ("Arrow", "ArrowS", "ArrowCtx", 24), (40,), (4,), ("Wait",), (7, 8),
    ("IBeam", "IBeamS", "IBeamXOR"), (), (3,), (21, 22, 23, 31, 32, 36),
    (17, 18, 19, 27, 28, 38), (33, 34, 35), (29, 30, 37), ("Move", 11, 39), (), (13, 12)
]


def identifier(alias):
    return f"com.apple.cursor.{alias}" if isinstance(alias, int) else f"com.apple.coregraphics.{alias}"


def pixels(png, width, count):
    """Read 8-bit RGBA rows independently, including all five PNG filters."""
    assert png.startswith(PNG_SIGNATURE)
    pos = len(PNG_SIGNATURE)
    stream = bytearray()
    while pos < len(png):
        size, tag = struct.unpack(">I4s", png[pos:pos + 8])
        data = png[pos + 8:pos + 8 + size]
        if tag == b"IHDR":
            assert struct.unpack(">IIBBBBB", data) == (width, width * count, 8, 6, 0, 0, 0)
        if tag == b"IDAT":
            stream += data
        pos += 12 + size
    raw = zlib.decompress(stream)
    stride = width * 4
    assert len(raw) == (stride + 1) * width * count
    rows = []
    previous = bytearray(stride)
    for start in range(0, len(raw), stride + 1):
        mode = raw[start]
        row = bytearray(raw[start + 1:start + stride + 1])
        for i, value in enumerate(row):
            left = row[i - 4] if i >= 4 else 0
            up = previous[i]
            corner = previous[i - 4] if i >= 4 else 0
            if mode == 4:
                p = left + up - corner
                predictor = min((left, up, corner), key=lambda n: abs(n - p))
            else:
                predictor = (0, left, up, (left + up) // 2)[mode]
            row[i] = (value + predictor) % 256
        rows.append(row)
        previous = row
    return lambda x, y: tuple(rows[y][4 * x:4 * x + 4])


def check_cursor(cursor, index, rate, hotspot):
    count = 12 if rate else 1
    assert cursor["FrameCount"] == count
    assert abs(cursor["FrameDuration"] - (rate / 60 if rate else 1)) < 1e-9
    assert cursor["PointsWide"] == cursor["PointsHigh"] == 48
    assert (cursor["HotSpotX"], cursor["HotSpotY"]) == hotspot
    assert len(cursor["Representations"]) == 2
    for width, png in zip((48, 96), cursor["Representations"]):
        pixel = pixels(png, width, count)
        for j in range(count):
            y = j * width
            assert pixel(8, y + 8) == (16 * index, 16 * j, 222, 255), (index, width, j, pixel(8, y + 8))
            assert pixel(width - 8, y + width - 8) == (255, 0, 0, 128)
            assert pixel(width - 8, y + 8)[3] == pixel(8, y + width - 8)[3] == 0


def check_theme(cape):
    assert cape["Version"] == cape["MinimumVersion"] == 2.0
    assert cape["CapeVersion"] == 1.0 and cape["Author"] and cape["CapeName"]
    cursors = cape["Cursors"]
    assert "com.apple.cursor.40" in cursors
    assert cape["Animate"] is True and cape["HiDPI"] is True and cape["Cloud"] is False
    assert set(cursors) == {identifier(a) for group in ALIASES for a in group}
    for index, group in enumerate(ALIASES):
        if group:
            original = cursors[identifier(group[0])]
            assert all(cursors[identifier(alias)] == original for alias in group)
            check_cursor(original, index, RATES.get(ROLES[index], 0), (index, 47 - index))


class NativeTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        temp = tempfile.TemporaryDirectory(prefix="yt-cursor-")
        cls.addClassCleanup(temp.cleanup)
        cls.folder = Path(temp.name)
        build = cls.folder / "build"
        subprocess.run(["bash", "macos/build.sh", build], cwd=ROOT, check=True)
        app = build / "YT-Cursor.app"
        subprocess.run(["codesign", "--verify", "--deep", "--strict", app], check=True)
        cls.binary = app / "Contents/MacOS/CursorStudio"
        cls.first = scheme()
        cls.second = scheme()
        cls.second["name"] = "02-剪纸浮雕风"
        cls.second["data"][0]["hots"][1] = [36, 31]
        cls.bad = scheme()
        cls.bad["data"][4]["frames"][-1] = "bm90IFBORw=="

    def setUp(self):
        temp = tempfile.TemporaryDirectory(dir=self.folder)
        self.addCleanup(temp.cleanup)
        self.tmp = Path(temp.name)
        self.html = self.tmp / "光标 试用.html"
        self.output = self.tmp / "test.cape"

    def cli(self, *args, success=True):
        result = subprocess.run([self.binary, *args], capture_output=True, text=True, timeout=15)
        if success:
            self.assertEqual(result.returncode, 0, result.stderr)
        else:
            self.assertGreater(result.returncode, 0, (args, result.stdout, result.stderr))
            self.assertTrue(result.stderr.strip())
            self.assertNotIn("Fatal error", result.stderr)
        return result.stdout.strip()

    def test_whole_theme(self):
        preview(self.html, [self.first])
        self.assertEqual(self.cli("--check", self.html, self.output), "15")
        cape = plistlib.loads(self.output.read_bytes())
        check_theme(cape)
        self.assertIn("水彩贴纸风", cape["CapeName"])
        uuid.UUID(cape["Identifier"].split(".")[-1])

    def test_escaped_title_and_assignment_lookalike(self):
        for heading, title in [("Mimi &amp; Jax &lt;3 &gt; &amp;lt;", "Mimi & Jax <3 > &lt;"),
                               ("Cat const schemes=abc", "Cat const schemes=abc")]:
            with self.subTest(heading=heading):
                preview(self.html, [self.first], heading)
                self.cli("--export", self.html, self.output)
                self.assertIn(title, plistlib.loads(self.output.read_bytes())["CapeName"])
                self.output.unlink()

    def test_role_from_filename_then_legacy_label(self):
        style = copy.deepcopy(self.first)
        style["data"].reverse()
        style["data"][0]["label"] = LABELS[1]
        del style["data"][1]["file"]
        del style["data"][3]["file"]
        preview(self.html, [style])
        self.cli("--export", self.html, self.output)
        check_theme(plistlib.loads(self.output.read_bytes()))

    def test_multiple_styles_and_unique_identifiers(self):
        preview(self.html, [self.first, self.second, self.bad])
        self.cli("--export", self.html, self.output)
        first = plistlib.loads(self.output.read_bytes())
        check_theme(first)
        other = self.tmp / "second.cape"
        self.cli("--export", self.html, other, "2")
        second = plistlib.loads(other.read_bytes())
        self.assertNotEqual(first["Identifier"], second["Identifier"])
        self.assertIn("剪纸浮雕风", second["CapeName"])
        self.assertEqual(second["Cursors"][identifier("Arrow")]["HotSpotX"], 36)
        self.cli("--export", self.html, self.tmp / "bad.cape", "3", success=False)

    def test_png_arrow_keeps_aspect(self):
        source = self.tmp / "蓝色.png"
        source.write_bytes(artwork(3, 0, height=48))
        self.assertEqual(self.cli("--check", source, self.output), "1")
        cape = plistlib.loads(self.output.read_bytes())
        self.assertIn("蓝色", cape["CapeName"])
        self.assertEqual(list(cape["Cursors"]), [identifier("Arrow")])
        arrow = cape["Cursors"][identifier("Arrow")]
        self.assertEqual((arrow["FrameCount"], arrow["HotSpotX"], arrow["HotSpotY"]), (1, 0, 0))
        for width, png in zip((48, 96), arrow["Representations"]):
            pixel = pixels(png, width, 1)
            self.assertEqual(pixel(4, 4), (48, 0, 222, 255))
            self.assertEqual(pixel(width - 4, width // 2 - 4), (255, 0, 0, 128))
            self.assertEqual(pixel(width - 4, width - 4)[3], 0)

    def test_editor(self):
        preview(self.html, [self.first, self.second, self.bad, *broken_styles(self.first)])
        test = self.tmp / "editor"
        subprocess.run(["swiftc", "macos/Theme.swift", "macos/Cape.swift", "macos/tests/EditorTests.swift",
                        "-o", test], cwd=ROOT, check=True)
        subprocess.run([test, self.html, self.tmp], check=True)
        for filename, index, hotspot in [("animated", 1, (43, 7)), ("pen", 6, (6, 41)), ("up", 13, (13, 34))]:
            cursors = plistlib.loads((self.tmp / f"{filename}.cape").read_bytes())["Cursors"]
            self.assertEqual(list(cursors), [identifier("Arrow")])
            check_cursor(cursors[identifier("Arrow")], index, RATES.get(ROLES[index], 0), hotspot)
        edited = plistlib.loads((self.tmp / "edited.cape").read_bytes())
        check_cursor(edited["Cursors"][identifier(40)], 1, 8, (43, 7))

    def test_malformed_pages(self):
        arrow = self.first["data"][0]
        help_cursor = self.first["data"][1]
        invalid = [
            self.bad["data"], [], [arrow] * 16, [arrow, arrow], [dict(arrow, frames=[])],
            [dict(help_cursor, frames=help_cursor["frames"] * 6)],
            [dict(help_cursor, rate=0)], [dict(arrow, rate=-1)], [dict(arrow, hots=[[1, 1]])],
            [dict(arrow, hots=[[1, 1], [0, 48]])], [dict(arrow, hots=[[1, 1], [0, -1]])],
            [dict(arrow, file="00-invalid-Empty.cur")], [dict(arrow, file=None, label="未知选择")],
            [dict(arrow, frames=["!"])], [dict(arrow, frames=[base64.b64encode(artwork(1, 1)[:-30]).decode()])],
            [self.first["data"][6], self.first["data"][13]],
        ]
        for i, entries in enumerate(invalid):
            with self.subTest(case=i):
                preview(self.html, [dict(data=entries)])
                self.cli("--export", self.html, self.output, success=False)
                self.assertFalse(self.output.exists())
        for text in ("", "const schemes=[];", "const schemes=alert('hello');", "const schemes=[{}];"):
            self.html.write_text(text)
            self.cli("--check", self.html, self.output, success=False)
            self.assertFalse(self.output.exists())

    def test_incomplete_scanlines_and_invalid_streams(self):
        for index, style in enumerate(broken_styles(self.first)):
            with self.subTest(case=index):
                preview(self.html, [style])
                dest = self.tmp / f"broken{index}.cape"
                self.cli("--export", self.html, dest, success=False)
                self.assertFalse(dest.exists())

    def test_split_interlaced_indexed_png(self):
        # A 3x3, 2-bit indexed Adam7 image has six nonempty rows, each with one packed byte.
        header = chunk(b"IHDR", struct.pack(">IIBBBBB", 3, 3, 2, 3, 0, 0, 1))
        palette = chunk(b"PLTE", bytes.fromhex("2266ee ffffff"))
        stream = zlib.compress(bytes.fromhex("0000 0100 0200 0300 0400 0000"))
        chunks = b"".join(chunk(b"IDAT", bytes([b])) for b in stream)
        path = self.tmp / "indexed.png"
        path.write_bytes(PNG_SIGNATURE + header + palette + chunks + chunk(b"IEND", b""))
        self.assertEqual(self.cli("--check", path, self.output), "1")

    def test_corrupt_png_chunks(self):
        image = bytearray(artwork(3, 1))
        offset = image.index(b"IDAT")
        image[offset + 4] ^= 91  # ImageIO can report a complete image despite a damaged IDAT.
        cursor = copy.deepcopy(self.first["data"][3])
        cursor["frames"][-1] = base64.b64encode(image).decode()
        preview(self.html, [dict(data=[cursor])])
        self.cli("--export", self.html, self.output, success=False)
        self.assertFalse(self.output.exists())
        image[offset - 4:offset] = b"\xff" * 4
        broken = self.tmp / "bad.png"
        broken.write_bytes(image)
        self.cli("--export", broken, self.output, success=False)
        self.assertFalse(self.output.exists())

    def test_rate_must_fit_renderer_clock(self):
        help_cursor = self.first["data"][1]
        for rate in [2**32, 2**63 - 1]:
            preview(self.html, [dict(data=[dict(help_cursor, rate=rate)])])
            self.cli("--export", self.html, self.output, success=False)
            self.assertFalse(self.output.exists())

    def test_offscreen_smoke(self):
        self.cli("--smoke")

    def test_limits_and_invalid_arguments(self):
        source = self.tmp / "invalid.png"
        source.write_bytes(artwork(1, 1, width=4097, height=8))
        self.cli("--export", source, self.output, success=False)
        with source.open("wb") as file:
            file.truncate(64 * 1024 * 1024)
        self.cli("--export", source, self.output, success=False)
        preview(self.html, [self.first])
        for args in [("--export",), ("--check", self.html), ("--wrong", self.html, self.output),
                     ("--export", self.html, self.tmp / "out.txt"), ("--check", self.html, self.output, "1"),
                     ("--export", self.html, self.output, "0"), ("--export", self.html, self.output, "2"),
                     ("--export", self.html, self.output, "x"), ("--export", self.html, self.output, "1", "2")]:
            self.cli(*args, success=False)
        self.assertFalse(self.output.exists())
        self.output.write_bytes(b"keep")
        for mode in ("--export", "--check"):
            self.cli(mode, self.html, self.output, success=False)
            self.assertEqual(self.output.read_bytes(), b"keep")
        link = self.tmp / "link.cape"
        link.symlink_to(self.output)
        self.cli("--export", self.html, link, success=False)
        self.assertEqual(self.output.read_bytes(), b"keep")


if __name__ == "__main__":
    unittest.main(verbosity=2)
