"""Capture the WoodlandXmas face 1:1 from the simulator window.

`ciq/face_shot.py` finds the panel by a FLAT substrate colour, which a wood plate does not have.
This instead masks the plate's own family (brown: r > g > b above a floor), takes that region's bbox,
checks the 0.889 aspect, and crops to 320x360 - the same numbers every design decision is quoted in.

    python tools/capture_face.py --out out/face.png
    python tools/capture_face.py --out out/face.png --push     # build+push first
"""

import argparse
import os
import subprocess
import sys
import time

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, os.path.join(ROOT, "ciq"))
import simshot  # noqa: E402

PANEL = (320, 360)


def wood_bbox(rgb):
    """The SCREEN, as the block where wood-coloured pixels are dense.

    A raw bbox of "warm" pixels covers the strap and case as well (measured 522x922 in a 739x1215 window,
    aspect 0.566 - every warm-colour variant did). Density per row and per column fixes that: the strap
    carries a few warm pixels per row, the plate carries hundreds, so the spans where the count clears a
    threshold ARE the screen. Measured on venusq2m: rows 310..668 (359 px), columns 132..450 (319 px) =
    the 320x360 panel, one pixel of edge anti-aliasing lost at each side.
    """
    a = rgb.astype(int)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    lum = (r * 299 + g * 587 + b * 114) // 1000
    mask = (lum > 55) & (lum < 170) & ((r - b) > 40) & ((r - g) > 18)
    rows, cols = mask.sum(1), mask.sum(0)
    if rows.max() < 50:
        return None, int(mask.sum())
    r_lo, r_hi = int(np.argmax(rows > 50)), int(len(rows) - 1 - np.argmax(rows[::-1] > 50))
    c_lo, c_hi = int(np.argmax(cols > 50)), int(len(cols) - 1 - np.argmax(cols[::-1] > 50))
    return (c_lo, r_lo, c_hi, r_hi), int(mask.sum())


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=os.path.join(ROOT, "out", "face.png"))
    ap.add_argument("--scale", type=int, default=2)
    ap.add_argument("--push", action="store_true", help="build + push before capturing")
    ap.add_argument("--prg", default=os.path.join(ROOT, "ciq", "out", "WoodlandXmas.prg"))
    ap.add_argument("--settle", type=float, default=20.0)
    args = ap.parse_args()

    sdk = simshot.SDK
    if args.push:
        subprocess.run(
            [sys.executable, os.path.join(HERE, "make.py"), "build"], check=True, cwd=ROOT
        )
        # One long-lived simulator, and a push that creates no console: the simulator window is only
        # started when none is up, and the foreground is handed back afterwards. Starting it through
        # monkeydo every run is what put a terminal over the user's windows.
        win = simshot.ensure_running("venusq2m")
        fg = simshot.foreground()
        simshot.quiet_launch(
            [os.path.join(sdk, "bin", "monkeydo.bat"), args.prg, "venusq2m"],
            cwd=os.path.join(ROOT, "ciq"),
            hidden_console=True,
        )
        print("monkeydo launched; settling %.0f s" % args.settle)
        time.sleep(args.settle)
        simshot.deactivate(win)
        # monkeydo's java deployer allocates its own console even under CREATE_NO_WINDOW; send it back too.
        moved = simshot.deactivate_titled("monkeybrains")
        print(simshot.keep_focus(fg) + ("  [hid %d java window(s)]" % moved if moved else ""))

    wins = simshot.windows(simshot.WINDOW_TITLE)
    if not wins:
        raise SystemExit("simulator window not found - start it with connectiq.bat")
    h, title, box = wins[0]
    shot = simshot.grab_window(h, box)
    if shot is None or not shot.getbbox():
        raise SystemExit("PrintWindow returned nothing; run from an interactive shell")
    shot = simshot.content_bbox(shot)
    rgb = np.array(shot.convert("RGB"))

    rect, n = wood_bbox(rgb)
    if rect is None:
        shot.save(os.path.join(ROOT, "out", "_window.png"))
        raise SystemExit("no plate region found (%d px) - window saved to out/_window.png" % n)
    x0, y0, x1, y1 = rect
    w, hh = x1 - x0 + 1, y1 - y0 + 1
    aspect = w / float(hh)
    want = PANEL[0] / float(PANEL[1])
    if abs(aspect - want) / want > 0.05:
        shot.save(os.path.join(ROOT, "out", "_window.png"))
        raise SystemExit(
            "plate rect %dx%d aspect %.3f != %.3f - window saved to out/_window.png"
            % (w, hh, aspect, want)
        )
    face = shot.crop((x0, y0, x1 + 1, y1 + 1)).resize(PANEL, Image.LANCZOS)
    face.save(args.out)
    big = os.path.splitext(args.out)[0] + "_%dx.png" % args.scale
    face.resize((PANEL[0] * args.scale, PANEL[1] * args.scale), Image.LANCZOS).save(big)
    print(
        "plate %d,%d-%d,%d (%dx%d, aspect %.3f) -> %s + %s"
        % (x0, y0, x1, y1, w, hh, aspect, args.out, big)
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
