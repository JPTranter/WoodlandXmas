"""Render the face at MIN, MID and MAX of every reading, then build one contact sheet.

A layout can pass at the fixture values and fail at 0 or at 199 bpm - the widest string, the tallest
digit, the marker at either end of its rail. This writes each profile into DevData.mc, builds, pushes,
captures 1:1 through tools/capture_face.py, and restores DevData.mc afterwards.

    python tools/sweep_values.py                 # min, mid, max -> out/sweep_*.png + out/sweep_sheet.png
    python tools/sweep_values.py --profiles us   # a 12-hour statute (US-style) fixture
    python tools/sweep_values.py --only max
    python tools/sweep_values.py --no-sheet
"""

import argparse
import os
import re
import subprocess
import sys

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
DEVDATA = os.path.join(ROOT, "ciq", "source", "DevData.mc")
OUT = os.path.join(ROOT, "out")

# MIN = the shortest/narrowest sensible reading, MAX = the widest/worst case the display must survive.
PROFILES = {
    "min": {
        "TIME": '"00:00"',
        "MERIDIEM": '""',
        "LANG": '"eng"',
        "DOW": "1",
        "DAY": "1",
        "HR": "42",
        "STEPS": "0",
        "DIST": "0",
        "ZONE": "0",
        "BATTERY": "0",
        "STRESS": "0",
        "SUNRISE": '"04:59"',
        "SUNSET": '"16:59"',
        "WEATHER": "0",
        "HAS_WEATHER": "false",
        "FAHRENHEIT": "false",
        "IMPERIAL": "false",
        "UNREAD": "false",
    },
    "mid": {
        "TIME": '"12:34"',
        "MERIDIEM": '""',
        "LANG": '"eng"',
        "DOW": "4",
        "DAY": "15",
        "HR": "120",
        "STEPS": "12345",
        "DIST": "1234000",
        "ZONE": "3",
        "BATTERY": "55",
        "STRESS": "50",
        "SUNRISE": '"06:12"',
        "SUNSET": '"18:47"',
        "WEATHER": "210",
        "HAS_WEATHER": "true",
        "FAHRENHEIT": "false",
        "IMPERIAL": "false",
        "UNREAD": "true",
    },
    "max": {
        "TIME": '"23:59"',
        "MERIDIEM": '""',
        "LANG": '"eng"',
        "DOW": "1",
        "DAY": "31",
        "HR": "199",
        "STEPS": "98765",
        "DIST": "9990000",
        "ZONE": "5",
        "BATTERY": "100",
        "STRESS": "100",
        "SUNRISE": '"07:59"',
        "SUNSET": '"21:59"',
        "WEATHER": "459",
        "HAS_WEATHER": "true",
        "FAHRENHEIT": "false",
        "IMPERIAL": "false",
        "UNREAD": "true",
    },
    # the WIDEST 12-hour case: "12:59" plus "pm" is the longest am/pm string the clock can carry
    "uswide": {
        "TIME": '"12:59"',
        "MERIDIEM": '"pm"',
        "LANG": '"eng"',
        "DOW": "1",
        "DAY": "31",
        "HR": "199",
        "STEPS": "98765",
        "DIST": "9990000",
        "ZONE": "5",
        "BATTERY": "100",
        "STRESS": "100",
        "SUNRISE": '"12:59"',
        "SUNSET": '"11:59"',
        "WEATHER": "698",
        "HAS_WEATHER": "true",
        "FAHRENHEIT": "true",
        "IMPERIAL": "true",
        "UNREAD": "true",
    },
    # a 12-hour, statute user (US / UK miles / some Canadians): the clock loses its leading zero and
    # gains am/pm, the sun row goes 12-hour too, and the value is labelled in the unit it is in
    "us": {
        "TIME": '"3:05"',
        "MERIDIEM": '"pm"',
        "LANG": '"eng"',
        "DOW": "4",
        "DAY": "15",
        "HR": "120",
        "STEPS": "12345",
        "DIST": "9990000",
        "ZONE": "3",
        "BATTERY": "55",
        "STRESS": "50",
        "SUNRISE": '"7:59"',
        "SUNSET": '"4:45"',
        "WEATHER": "698",
        "HAS_WEATHER": "true",
        "FAHRENHEIT": "true",
        "IMPERIAL": "true",
        "UNREAD": "true",
    },
}


def apply_profile(src, values):
    out = src
    for key, val in values.items():
        out, n = re.subn(r"(const %s\s*=\s*)[^;]+;" % key, lambda m: m.group(1) + val + ";", out)
        if n != 1:
            raise SystemExit("could not set %s (matched %d times)" % (key, n))
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", choices=sorted(PROFILES))
    ap.add_argument(
        "--profiles",
        nargs="+",
        choices=sorted(PROFILES),
        help="explicit profiles to render (default: min mid max)",
    )
    ap.add_argument("--settle", type=float, default=8.0)
    ap.add_argument("--no-sheet", action="store_true")
    ap.add_argument("--no-build", action="store_true", help="reuse the current build per profile")
    a = ap.parse_args()

    original = open(DEVDATA, encoding="utf-8").read()
    if "const PREVIEW = true;" not in original:
        raise SystemExit(
            "DevData.PREVIEW is not true - a preview sweep must not touch a release fixture"
        )
    names = a.profiles or ([a.only] if a.only else ["min", "mid", "max"])
    shots = []
    try:
        for name in names:
            open(DEVDATA, "w", encoding="utf-8", newline="\n").write(
                apply_profile(original, PROFILES[name])
            )
            print("--- %s ---" % name, flush=True)
            out = os.path.join(OUT, "sweep_%s.png" % name)
            cmd = [
                sys.executable,
                os.path.join(HERE, "capture_face.py"),
                "--out",
                out,
                "--settle",
                str(a.settle),
            ]
            if not a.no_build:
                cmd.append("--push")
            subprocess.run(cmd, check=True, cwd=ROOT)
            shots.append((name, out))
    finally:
        open(DEVDATA, "w", encoding="utf-8", newline="\n").write(original)
        print("DevData.mc restored")

    if a.no_sheet or len(shots) < 2:
        return 0

    sheet = os.path.join(OUT, "sweep_sheet.png")
    ims = [(n, Image.open(p).convert("RGB")) for n, p in shots]
    w, h = ims[0][1].size
    scale = 2
    gap, label = 12, 22
    sheet_img = Image.new(
        "RGB", (len(ims) * (w * scale + gap) + gap, h * scale + label + gap * 2), (18, 18, 18)
    )
    d = ImageDraw.Draw(sheet_img)
    x = gap
    for name, im in ims:
        sheet_img.paste(im.resize((w * scale, h * scale), Image.LANCZOS), (x, gap + label))
        d.text((x, gap), "%s values" % name.upper(), fill=(235, 220, 190))
        x += w * scale + gap
    sheet_img.save(sheet)
    print("sheet ->", sheet)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
