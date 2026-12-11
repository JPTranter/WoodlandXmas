"""Capture the running simulator's watch face, cropped to the 320x360 panel.

simshot.py captures the whole simulator window; judging a layout change needs the panel alone, at a
known scale. This trims the window capture to the device screen and writes it at 1x (320x360) and 2x.

The panel is found by colour, not by eye. The face's substrate (Layout.BG) is a flat olive-grey the
watch case and the simulator chrome do not produce, so the widest horizontal band of that colour IS
the screen. The band's aspect is the check: it must be 320/360 = 0.889, and a wrong rectangle is
refused rather than saved - a silently wrong crop looks like a rendering bug.

Usage:
    python face_shot.py                    # capture what the simulator shows now -> out/face.png
    python face_shot.py --build --push     # build, push venusq2m, then capture
    python face_shot.py --out out/after.png --scale 3
"""
import argparse
import os
import subprocess
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import simshot  # grab_window / windows / content_bbox / SDK

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
PANEL = (320, 360)
SUBSTRATE = (164, 178, 156)   # Layout.BG 0xA4B29C; the simulator renders it bit-exact
TOL = 8


def find_panel(img, substrate=SUBSTRATE):
    """Return (x0, y0, x1, y1) of the device screen inside a window capture, or None."""
    px = img.load()
    W, H = img.size
    tr, tg, tb = substrate

    def near(x, y):
        r, g, b = px[x, y]
        return abs(r - tr) <= TOL and abs(g - tg) <= TOL and abs(b - tb) <= TOL

    rows = [sum(1 for x in range(W) if near(x, y)) for y in range(H)]
    band = [y for y, c in enumerate(rows) if c > W * 0.25]
    if not band:
        return None
    y0, y1 = band[0], band[-1]
    cols = [sum(1 for y in range(y0, y1 + 1) if near(x, y)) for x in range(W)]
    cband = [x for x, c in enumerate(cols) if c > (y1 - y0) * 0.5]
    if not cband:
        return None
    return cband[0], y0, cband[-1], y1


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--device", default="venusq2m")
    ap.add_argument("--prg", default=os.path.join(HERE, "out", "LcdReadouts.prg"))
    ap.add_argument("--out", default=os.path.join(HERE, "out", "face.png"))
    ap.add_argument("--scale", type=int, default=2)
    ap.add_argument("--build", action="store_true")
    ap.add_argument("--push", action="store_true")
    ap.add_argument("--settle", type=float, default=6.0)
    ap.add_argument("--colour", default="164,178,156",
                    help="the dominant panel colour to find the screen by, R,G,B")
    args = ap.parse_args()

    substrate = tuple(int(v) for v in args.colour.split(","))

    if args.build:
        print("building…")
        subprocess.run([os.path.join(simshot.SDK, "bin", "monkeyc.bat"), "-d", args.device,
                        "-f", "monkey.jungle", "-o", args.prg, "-y",
                        os.path.join(HERE, "keys", "developer_key.der")], cwd=HERE, check=True)
    if args.push:
        print("pushing…")
        try:
            subprocess.run([os.path.join(simshot.SDK, "bin", "monkeydo.bat"), args.prg,
                            args.device], cwd=HERE, check=True, timeout=180)
        except subprocess.TimeoutExpired:
            print("monkeydo still attached (normal while the app runs); capturing anyway")
        time.sleep(args.settle)

    wins = simshot.windows(simshot.WINDOW_TITLE)
    if not wins:
        raise SystemExit("simulator window not found — start it with connectiq.bat")
    h, title, box = wins[0]
    shot = simshot.grab_window(h, box)
    if shot is None or not shot.getbbox():
        raise SystemExit("PrintWindow returned nothing; run from an interactive shell")
    shot = simshot.content_bbox(shot)

    rect = find_panel(shot, substrate)
    if rect is None:
        raise SystemExit("could not find the face substrate in the capture — is the face up?")
    x0, y0, x1, y1 = rect
    w, hh = x1 - x0 + 1, y1 - y0 + 1
    aspect = w / float(hh)
    want = PANEL[0] / float(PANEL[1])
    if abs(aspect - want) / want > 0.05:
        raise SystemExit("panel rect %dx%d aspect %.3f is not the screen's %.3f — refusing"
                         % (w, hh, aspect, want))
    face = shot.crop((x0, y0, x1 + 1, y1 + 1)).resize(PANEL, Image.LANCZOS)
    stem = os.path.splitext(args.out)[0]
    face.save(args.out)
    face.resize((PANEL[0] * args.scale, PANEL[1] * args.scale), Image.LANCZOS).save(
        stem + "_%dx.png" % args.scale)
    print("%s  panel %d,%d-%d,%d (%dx%d, aspect %.3f) -> %s + %s_%dx.png"
          % (args.out, x0, y0, x1, y1, w, hh, aspect, args.out, stem, args.scale))


if __name__ == "__main__":
    main()
