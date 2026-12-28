#!/usr/bin/env python3
"""Read, validate and compare CursorStudio Mousecape files without applying them."""
import argparse
import json
import math
from pathlib import Path
import plistlib
import re
import struct
import sys
import zipfile

ALIASES = {
    "Arrow": ("Arrow", "ArrowS", "ArrowCtx", 24),
    "Help": (40,),
    "AppStarting": (4,),
    "Wait": ("Wait",),
    "Crosshair": (7, 8),
    "IBeam": ("IBeam", "IBeamS", "IBeamXOR"),
    "No": (3,),
    "SizeNS": (21, 22, 23, 31, 32, 36),
    "SizeWE": (17, 18, 19, 27, 28, 38),
    "SizeNWSE": (33, 34, 35),
    "SizeNESW": (29, 30, 37),
    "SizeAll": ("Move", 11, 39),
    "Hand": (13, 12),
}
ROLE_ORDER = ("Arrow", "Help", "AppStarting", "Wait", "Crosshair", "IBeam",
              "Pen", "No", "SizeNS", "SizeWE", "SizeNWSE", "SizeNESW",
              "SizeAll", "UpArrow", "Hand")
RATES = {"Help": 8, "AppStarting": 6, "Wait": 6, "Crosshair": 7}
PNG_SIGNATURE = b"\x89PNG\r\n\x1a\n"


def identifier(alias):
    prefix = "com.apple.cursor." if isinstance(alias, int) else "com.apple.coregraphics."
    return prefix + str(alias)


ROLE_IDS = {role: {identifier(a) for a in aliases} for role, aliases in ALIASES.items()}
ALL_IDS = set().union(*ROLE_IDS.values())
ARROW_ID = identifier("Arrow")


def require(condition, message):
    if not condition:
        raise ValueError(message)


def read_cape(path):
    with path.open("rb") as file:
        cape = plistlib.load(file)
    require(isinstance(cape, dict) and isinstance(cape.get("Cursors"), dict),
            f"{path}: missing cursor dictionary")
    return cape


def preview_rows(path, style):
    html = path.read_text(encoding="utf-8-sig")
    match = re.search(r"^const schemes=(.*);\s*$", html, re.MULTILINE)
    require(match is not None, "Missing YT preview JSON")
    schemes = json.loads(match.group(1))
    require(1 <= style <= len(schemes), "Style index is out of range")
    rows = schemes[style - 1]["data"]
    actual = [row["file"].rsplit("-", 1)[-1].split(".")[0] for row in rows]
    require(tuple(actual) == ROLE_ORDER, "Preview roles are missing or out of order")
    return dict(zip(actual, rows))


def dimensions(data):
    require(isinstance(data, bytes) and data.startswith(PNG_SIGNATURE)
            and data[12:16] == b"IHDR" and len(data) >= 33,
            "Missing PNG header")
    return struct.unpack(">II", data[16:24])


def check_cursor(key, row, count, duration, spot=None):
    require(row.get("FrameCount") == count, f"{key}: wrong frame count")
    require(math.isclose(row["FrameDuration"], duration, abs_tol=1e-6),
            f"{key}: wrong frame duration")
    require(row["PointsWide"] == row["PointsHigh"] == 48, f"{key}: wrong point size")
    hot = [row["HotSpotX"], row["HotSpotY"]]
    require(all(isinstance(v, (float, int)) and 0 <= v < 48 for v in hot),
            f"{key}: hotspot out of bounds")
    if spot is not None:
        require(hot == spot, f"{key}: hotspot differs from preview")
    reps = row["Representations"]
    require(len(reps) == 2, f"{key}: expected two image representations")
    for image, width in zip(reps, (48, 96)):
        require(dimensions(image) == (width, width * count),
                f"{key}: wrong size or vertically-packed frame count")


def check_theme(cape, rows=None, arrow_only=False):
    require(cape.get("Version") == 2.0 and cape.get("HiDPI") is True
            and cape.get("Animate") is True, "Unexpected CursorStudio metadata")
    require(isinstance(cape.get("CapeName"), str) and cape["CapeName"].strip()
            and isinstance(cape.get("Identifier"), str) and cape["Identifier"],
            "Missing theme name or identifier")
    cursors = cape["Cursors"]
    expected = {ARROW_ID} if arrow_only else ALL_IDS
    require(set(cursors) == expected, f"Wrong cursor IDs (expected {len(expected)})")
    if arrow_only:
        require(rows is None, "--arrow-only expects a standalone PNG export")
        check_cursor(ARROW_ID, cursors[ARROW_ID], 1, 1.0)
        return
    for role, keys in ROLE_IDS.items():
        row = rows[role] if rows else None
        rate = RATES.get(role, 0)
        count = 12 if rate else 1
        duration = rate / 60 if rate else 1.0
        if row:
            require(len(row["frames"]) == count and row["rate"] == rate,
                    f"{role}: unexpected preview animation")
        first = cursors[next(iter(keys))]
        for key in keys:
            require(cursors[key] == first, f"{key}: differs from role alias")
            check_cursor(key, cursors[key], count, duration,
                         row["hots"][1] if row else None)


def compare(previous, current, changed_roles):
    old, new = previous["Cursors"], current["Cursors"]
    require(old.keys() == new.keys(), "Cursor ID set changed")
    actual = {key for key in old if old[key] != new[key]}
    expected = set().union(*(ROLE_IDS[role] for role in changed_roles))
    require(actual == expected, f"Unexpected changed IDs: {sorted(actual ^ expected)}")
    print(f"Changed cursor IDs: {len(actual)}; preserved: {len(old) - len(actual)}")


def check_live(theme, live):
    """System dump can contain extra native cursors and re-encoded PNG data."""
    for key, expected in theme["Cursors"].items():
        require(key in live["Cursors"], f"System dump lacks {key}")
        actual = live["Cursors"][key]
        for field in ("FrameCount", "HotSpotX", "HotSpotY", "PointsWide", "PointsHigh"):
            require(actual.get(field) == expected[field], f"Live {key}: wrong {field}")
        require(math.isclose(actual["FrameDuration"], expected["FrameDuration"], abs_tol=1e-6),
                f"Live {key}: wrong FrameDuration")
    print(f"System dump metadata matches {len(theme['Cursors'])} cursor IDs")


def verify(args):
    cape = read_cape(args.cape)
    rows = preview_rows(args.preview, args.style) if args.preview else None
    check_theme(cape, rows, args.arrow_only)
    if args.name is not None:
        require(cape["CapeName"] == args.name, "Theme name differs")
    if args.previous:
        compare(read_cape(args.previous), cape, args.changed)
    if args.live:
        check_live(cape, read_cape(args.live))
    if args.archive:
        with zipfile.ZipFile(args.archive) as archive:
            require(archive.testzip() is None, "ZIP CRC check failed")
            matches = [name for name in archive.namelist() if name.endswith(".cape")]
            require(len(matches) == 1 and archive.read(matches[0]) == args.cape.read_bytes(),
                    "ZIP does not contain this exact cape")
    print(f"PASS {cape['CapeName']} · {len(cape['Cursors'])} IDs")


def rename(args):
    cape = read_cape(args.cape)
    require(args.name.strip(), "Theme name must not be blank")
    cape["CapeName"] = args.name
    with args.output.open("xb") as file:
        plistlib.dump(cape, file, fmt=plistlib.FMT_XML)
    print(args.output)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    check = commands.add_parser("verify", help="validate a complete YT cape or PNG arrow export")
    check.add_argument("cape", type=Path)
    check.add_argument("--preview", type=Path)
    check.add_argument("--style", type=int, default=1)
    check.add_argument("--name")
    check.add_argument("--previous", type=Path)
    check.add_argument("--changed", nargs="*", default=[], choices=tuple(ALIASES))
    check.add_argument("--live", type=Path, help="existing Mousecape dump")
    check.add_argument("--archive", type=Path)
    check.add_argument("--arrow-only", action="store_true")
    check.set_defaults(run=verify)
    change = commands.add_parser("rename", help="write new cape with only its name updated")
    change.add_argument("cape", type=Path)
    change.add_argument("output", type=Path)
    change.add_argument("--name", required=True)
    change.set_defaults(run=rename)
    args = parser.parse_args()
    try:
        args.run(args)
    except (OSError, ValueError, KeyError, TypeError, IndexError, struct.error,
            plistlib.InvalidFileException, zipfile.BadZipFile) as error:
        print(f"FAIL: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
