"""Check every text run's BASELINE on a 1:1 face capture against the design's own.

The design's boxes are printed under each target so a failure names the element, not a general
"layout is off". A unit is judged against its own design box, because bpm's p descends 4 px below the
digits it belongs to - a descender is not a baseline.

    python gen/row_bottoms.py --capture out/face_new.png
    python gen/row_bottoms.py --capture out/face_new.png --tol 2
"""

import argparse
import os
import sys

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)

# Window per element, wide enough to hold ONLY that element (a window that clips a neighbour reports the
# union of the two - that alone produced a false "+5" on the distance and the HR digits). The window x
# ranges follow the BUILD's measured glyph boxes with a 3 px margin, and each target is the design's own
# box bottom, so a run that is right reads 0.
ELEMENTS = {
    "battery 80%":   (250, 28, 300, 56, 50, 34),
    "date":          (110, 54, 205, 82, 81, 58),   # stops 1 px below the design bottom: the plate's
                                                  # ornament string runs diagonally from y 82 at x 144
    "clock":         (48, 96, 250, 172, 167, 100),
    "hr digits":     (43, 190, 96, 226, 220, 193),
    "bpm":           (101, 195, 140, 226, 220, 204),
    "steps":         (44, 240, 124, 270, 264, 243),   # 264: the DIGIT baseline; the comma reaches 268
                                                   # and a comma is not a baseline
    "distance":      (194, 240, 240, 270, 264, 243),
    "km":            (243, 248, 272, 270, 264, 248),
    "temperature":   (122, 276, 172, 304, 300, 280),
    "degC":          (175, 284, 200, 306, 300, 284),
    "sunrise":       (39, 302, 104, 330, 325, 305),
    "sunset":        (214, 302, 280, 332, 325, 305),
}

# Both bases are now comparable: every target is a descender-free baseline, and the luminance cut is low
# enough to include the anti-aliased edge. The earlier 2 px "basis" fudge compensated for targets that were
# measured WITH descenders - correcting the targets made the fudge wrong.
BASIS_OFFSET = 0


# a unit (bpm / km / degrees) is HALF its value's size by design, so it is judged on its cap top
UNIT_NAMES = {"bpm", "km", "degC"}


def ink_mask(rgb):
    a = rgb.astype(int)
    lum = (a[..., 0] * 299 + a[..., 1] * 587 + a[..., 2] * 114) // 1000
    # the type is the brightest thing on the wood; the plate and its ornament stay well below
    return lum > 135


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--capture", default=os.path.join(ROOT, "out", "face_new.png"))
    ap.add_argument("--tol", type=int, default=2, help="max |delta| in panel px before it fails")
    args = ap.parse_args()

    img = Image.open(args.capture).convert("RGB")
    if img.size != (320, 360):
        raise SystemExit("capture is %s - re-capture at 1x 320x360" % (img.size,))
    ink = ink_mask(np.array(img))

    print("%-14s %-17s %-17s %6s %6s" % ("element", "design top..bottom", "build top..bottom", "dTop", "dBot"))
    bad = 0
    for name, (x0, y0, x1, y1, d_bot, d_top) in ELEMENTS.items():
        win = ink[y0:y1 + 1, x0:x1 + 1]
        ys = np.where(win.any(1))[0]
        if len(ys) == 0:
            print("%-14s %-17s %-17s" % (name, "%d..%d" % (d_top, d_bot), "NO INK"))
            bad += 1
            continue
        top, bot = y0 + int(ys.min()), y0 + int(ys.max())
        dt, db = top - d_top, bot - (d_bot - BASIS_OFFSET)
        unit = name in UNIT_NAMES
        # report WHERE the offending ink is: a window that clips an ornament reports the union and reads as
        # a baseline error, which cost a false "+7 on the date" once
        where = ""
        if abs((dt if unit else db)) > args.tol:
            xs2 = np.where(win.any(0))[0]
            where = " (ink x %d..%d)" % (x0 + int(xs2.min()), x0 + int(xs2.max()))
        judged = dt if unit else db
        flag = "" if abs(judged) <= args.tol else ("  <-- CAP TOP OFF" if unit else "  <-- BASELINE OFF")
        if abs(judged) > args.tol:
            bad += 1
        print("%-14s %-17s %-17s %6d %6d%s%s"
              % (name, "%d..%d" % (d_top, d_bot), "%d..%d" % (top, bot), dt, db, flag, where))
    print("\n%d of %d elements are off by more than %d px" % (bad, len(ELEMENTS), args.tol))
    return 0 if bad == 0 else 1


if __name__ == "__main__":
    raise SystemExit(main())
