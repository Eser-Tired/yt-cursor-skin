"""Run with python3 macos/tests/test_workflow.py on Apple silicon with Node, sharp and jszip."""
import json
from pathlib import Path
import plistlib
import shutil
import struct
import subprocess
import tempfile
import unittest
import zipfile
import zlib

from test_native import ALIASES, PNG_SIGNATURE, RATES, ROLES, ROOT, chunk, identifier


def artwork(columns, rows, color):
    """One colored tile per 128-pixel cell, separated by transparent gutters."""
    width, height = columns * 128, rows * 128
    transparent = bytes(width * 4)
    tile = bytes(16 * 4) + bytes([color, 50, 110, 255]) * 96 + bytes(16 * 4)
    raw = b"".join(b"\0" + (tile * columns if 16 <= y % 128 < 112 else transparent) for y in range(height))
    ihdr = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    return PNG_SIGNATURE + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(raw)) + chunk(b"IEND", b"")


class MacWorkflowTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        folder = tempfile.TemporaryDirectory(prefix="YT test ")
        cls.addClassCleanup(folder.cleanup)
        cls.root = Path(folder.name)
        build = cls.root / "Mac build"
        subprocess.run(["bash", "macos/build.sh", build], cwd=ROOT, check=True)
        cls.binary = build / "YT-Cursor.app/Contents/MacOS/CursorStudio"

    def setUp(self):
        project = tempfile.TemporaryDirectory(dir=self.root, prefix="光标 & test ")
        self.addCleanup(project.cleanup)
        self.project = Path(project.name)
        job = dict(character="青 & 紫", skin="纸盒", identity="透明背景的色块", prop="a box",
                   motif="ring", accent="#384aaa", ink="#111222", gold="#ffcc00",
                   styles=[14, 2, 14], hotspots={"14": {"Arrow": [32, 64]}},
                   pointer=dict(face="浅蓝", inlay="蓝", rim="紫", mark="环"),
                   executable=str(self.binary), promo=False)
        (self.project / "job.json").write_text(json.dumps(job), encoding="utf8")
        self.kit("plan")
        for style in ("14", "02"):
            source = self.project / "input" / style
            for i, key in enumerate(("master", "F", "A", "B")):
                self.assertTrue((source / f"{key}.txt").is_file())
                shape = (1, 1) if key == "master" else (2, 3)
                (source / f"{key}.png").write_bytes(artwork(*shape, 30 + i * 40))

    def kit(self, mode, *args, success=True):
        result = subprocess.run(["node", "scripts/kit.cjs", mode, self.project, *args], cwd=ROOT,
                                text=True, capture_output=True, timeout=120)
        if success:
            self.assertEqual(result.returncode, 0, result.stderr)
        else:
            self.assertNotEqual(result.returncode, 0, result.stdout)
            self.assertIn("CursorStudio", result.stderr)
        return result.stdout

    def test_mac_packages(self):
        prior = self.project / "run-previous"
        prior.mkdir()
        output = self.kit("mac", self.binary)
        run, = set(self.project.glob("run-*")) - {prior}
        self.assertFalse(list(prior.iterdir()))
        self.assertEqual(len(list(run.glob("*.zip"))), 2)
        for name in ("14-粗线表情包风", "02-剪纸浮雕风"):
            qa = run / "qa" / name[:2]
            self.assertTrue((qa / "marker.png").read_bytes().startswith(PNG_SIGNATURE))
            rows = json.loads((qa / "data.json").read_text(encoding="utf8"))["data"]
            self.assertEqual(len(rows), 15)
            self.assertEqual(len(list(qa.rglob("*.cur"))), 11)
            self.assertEqual(len(list(qa.rglob("*.ani"))), 4)
            archive, = run.glob(f"*{name}*.zip")
            folder, = [p for p in run.glob(f"*/{name}") if p.is_dir()]
            page = folder / "光标试用.html"
            self.assertIn(f"PASS {page}", output)  # Existing check-page ran on the actual file.
            preview = folder / "套装预览.png"
            self.assertTrue(preview.read_bytes().startswith(PNG_SIGNATURE))
            cape, = folder.glob("*.cape")
            files = [cape, page, preview]
            self.assertEqual(set(folder.iterdir()), set(files))
            with zipfile.ZipFile(archive) as z:
                self.assertIsNone(z.testzip())
                self.assertCountEqual(z.namelist(), [f"{name}/"] + [f"{name}/{p.name}" for p in files])
                for path in files:
                    self.assertEqual(z.read(f"{name}/{path.name}"), path.read_bytes())
            theme = plistlib.loads(cape.read_bytes())
            self.assertIn("青 & 紫", theme["CapeName"])
            self.assertIn(name, theme["CapeName"])
            self.assertEqual(theme["Version"], 2.0)
            self.assertTrue(theme["Animate"] and theme["HiDPI"])
            icons = theme["Cursors"]
            self.assertEqual(set(icons), {identifier(a) for group in ALIASES for a in group})
            if name.startswith("14"):
                self.assertEqual(rows[0]["hots"][1], [12, 24])
            for row, role, aliases in zip(rows, ROLES, ALIASES):
                rate = RATES.get(role, 0)
                count = 12 if rate else 1
                for alias in aliases:
                    icon = icons[identifier(alias)]
                    self.assertEqual(icon["FrameCount"], count)
                    self.assertAlmostEqual(icon["FrameDuration"], rate / 60 if rate else 1)
                    self.assertEqual([icon["HotSpotX"], icon["HotSpotY"]], row["hots"][1])
                    self.assertEqual(len(icon["Representations"]), 2)
                    for width, image in zip((48, 96), icon["Representations"]):
                        self.assertTrue(image.startswith(PNG_SIGNATURE))
                        self.assertEqual(struct.unpack(">II", image[16:24]), (width, width * count))

    def test_requires_explicit_external_executable(self):
        copy = self.project / "input/14/CursorStudio"
        shutil.copy(self.binary, copy)
        link = self.root / "CursorStudio"
        link.symlink_to(copy)
        self.addCleanup(link.unlink)
        source_link = self.project / "CursorStudio"
        source_link.symlink_to(self.binary)
        plain = self.root / "plain"
        plain.write_bytes(b"not executable")
        self.addCleanup(plain.unlink)
        for args in ((), ("CursorStudio",), (self.root / "missing",), (self.root,),
                     (plain,), (self.project / "job.json",), (copy,), (link,), (source_link,)):
            with self.subTest(args=args):
                self.kit("mac", *args, success=False)
                self.assertFalse(list(self.project.glob("run-*")))

    def test_no_archive_on_missing_export(self):
        self.kit("mac", "/usr/bin/true", success=False)
        self.assertFalse(list(self.project.rglob("*.zip")))


if __name__ == "__main__":
    unittest.main(verbosity=2)
