"""Render the date row for every language the face carries, one real build each, and measure the fit.

The date is the only row with language text on it, and a bitmap atlas is a closed character set: a table can
be complete in code and still overflow the plate or land on a frame. This builds each language into the face
(DevData.LANG), captures it 1:1 through tools/capture_face.py, crops the date row and measures its ink against
the design's own box (x 110..205, 96 px wide).

    python tools/sweep_languages.py                    # every language in gen/make_days.py
    python tools/sweep_languages.py --langs deu fre    # a subset
    python tools/sweep_languages.py --only-sheet       # re-make the sheets from existing captures

Writes out/lang_<code>.png (full panel), out/lang_<code>_row.png (date row, 4x), and
out/lang_sheet.png (labelled contact sheet) + out/lang_fit.png (measured widths).
"""

import argparse
import os
import re
import subprocess
import sys

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, os.path.join(ROOT, "gen"))
from make_days import LANGUAGES  # noqa: E402

DEVDATA = os.path.join(ROOT, "ciq", "source", "DevData.mc")
OUT = os.path.join(ROOT, "out")
ROW = (0, 52, 320, 88)  # the date row band in the 320x360 panel, for the crop only
DESIGN = (110, 205)  # the design's own date ink box, measured on docs/layers/text_1x.png
GLYPHS = os.path.join(ROOT, "ciq", "source", "XGlyphs.mc")
LAYOUT = os.path.join(ROOT, "ciq", "source", "XLayout.mc")


def set_const(src, key, value):
    out, n = re.subn(r"(const %s\s*=\s*)[^;]+;" % key, lambda m: m.group(1) + value + ";", src)
    if n != 1:
        raise SystemExit("could not set %s (matched %d times)" % (key, n))
    return out


def small_metrics():
    """char -> advance, from the atlas the face actually draws with."""
    s = open(GLYPHS, encoding="utf-8").read()
    body = re.search(r"const SMALL_METRIC = \{(.*?)\n    \};", s, re.S).group(1)
    return {
        int(k): int(v.strip("[ ").split(",")[2]) for k, v in re.findall(r"(\d+) => \[(.*?)\]", body)
    }


def date_cx():
    """The date's centre: the view centres the row, so the span it draws starts half a width left of this."""
    s = open(LAYOUT, encoding="utf-8").read()
    return int(re.search(r"const DATE_CX\s*=\s*(\d+)", s).group(1))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--langs", nargs="+", choices=sorted(LANGUAGES))
    ap.add_argument("--only-sheet", action="store_true")
    ap.add_argument("--settle", type=float, default=8.0)
    ap.add_argument("--dow", default="4", help="day-of-week fixture, 1=Sunday (4=Wednesday)")
    a = ap.parse_args()

    original = open(DEVDATA, encoding="utf-8").read()
    if "const PREVIEW = true;" not in original:
        if not a.only_sheet:
            raise SystemExit(
                "DevData.PREVIEW is not true - a language sweep must not touch a release fixture"
            )
    codes = a.langs or list(LANGUAGES)

    if not a.only_sheet:
        try:
            for code in codes:
                open(DEVDATA, "w", encoding="utf-8", newline="\n").write(
                    set_const(set_const(original, "LANG", '"%s"' % code), "DOW", a.dow)
                )
                print("--- %s ---" % code, flush=True)
                subprocess.run(
                    [
                        sys.executable,
                        os.path.join(HERE, "capture_face.py"),
                        "--out",
                        os.path.join(
                            OUT, "lang_%s%s.png" % (code, "" if a.dow == "4" else "_d" + a.dow)
                        ),
                        "--push",
                        "--settle",
                        str(a.settle),
                    ],
                    check=True,
                    cwd=ROOT,
                )
        finally:
            open(DEVDATA, "w", encoding="utf-8", newline="\n").write(original)
            print("DevData.mc restored")

    # crops + fit table
    M = small_metrics()
    CX = date_cx()
    rows, fit = [], []
    for code in codes:
        p = os.path.join(OUT, "lang_%s%s.png" % (code, "" if a.dow == "4" else "_d" + a.dow))
        if not os.path.exists(p):
            continue
        im = Image.open(p).convert("RGB")
        im.crop(ROW).resize(((ROW[2] - ROW[0]) * 4, (ROW[3] - ROW[1]) * 4), Image.LANCZOS).save(
            os.path.join(OUT, "lang_%s%s_row.png" % (code, "" if a.dow == "4" else "_d" + a.dow))
        )
        date = "%s 15" % LANGUAGES[code][int(a.dow) - 1]
        w = sum(M.get(ord(c), 6) for c in date)
        x0 = CX - w // 2
        x1 = x0 + w
        stamp = ""
        if x0 < DESIGN[0] or x1 > DESIGN[1]:
            stamp = "outside the box %d..%d" % (DESIGN[0], DESIGN[1])
        fit.append((code, date, "%d px" % w, "%d..%d" % (x0, x1), stamp))
        rows.append((code, date, im))
    for f in fit:
        print("%-5s %-12s %-8s %-12s %s" % f)
    if fit:
        widest = max(fit, key=lambda r: int(r[2].split()[0]))
        print(
            "widest: %s %r at %s (design box ends at %d)"
            % (widest[0], widest[1], widest[2], DESIGN[1])
        )

    if rows:
        cw, ch = 320, 360
        cols = 4
        sheet = Image.new(
            "RGB",
            (cols * (cw + 8) + 8, ((len(rows) + cols - 1) // cols) * (ch + 26) + 8),
            (18, 18, 18),
        )
        d = ImageDraw.Draw(sheet)
        for i, (code, date, im) in enumerate(rows):
            x = 8 + (i % cols) * (cw + 8)
            y = 8 + (i // cols) * (ch + 26)
            sheet.paste(im, (x, y + 18))
            d.text((x, y), "%s  (%s)" % (code, date), fill=(235, 220, 190))
        sheet.save(os.path.join(OUT, "lang_sheet.png"))
        print("sheet -> out/lang_sheet.png")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
