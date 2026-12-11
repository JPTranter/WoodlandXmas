"""Render my atlas type INTO the design's own text boxes, then compare box for box.

The 20 runs of `docs/layers/text_1x.png` were labelled from `out/runs_numbered.png`; each group below is
placed at the box NB3 put it in, with the ink height NB3 gave it. If my type is faithful, my box and the
design's agree; if it is not, the mismatch is a number rather than an opinion.

    python gen/simulate_text_layer.py --out out/sim_text_layer.png
"""

import argparse
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from PIL.Image import Resampling

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import make_bevel_font as M          # noqa: E402

ROOT = os.path.dirname(HERE)
FONT = r"C:\Users\jptra\Projects\VenuSq2Readouts\gen\fonts-src\Urbanist.ttf"

# every RUN of the design's own text layer, labelled from out/runs_numbered.png
# (label, string, box x0, y0, x1, y1) in panel px
GROUPS = [
    ("battery",  "80%",     (252, 34, 290, 50)),
    ("date-w",   "Wed",     (112, 58, 167, 82)),
    ("date-d",   "31",      (176, 59, 203, 82)),
    ("clock-2",  "2",       (47, 100, 93, 166)),
    ("clock-3",  "3",       (99, 100, 144, 167)),
    ("clock-c",  ":",       (153, 113, 166, 158)),
    ("clock-5",  "5",       (175, 101, 220, 167)),
    ("clock-9",  "9",       (226, 100, 271, 167)),
    ("hr-1",     "1",       (44, 193, 56, 220)),
    ("hr-40",    "40",      (63, 192, 102, 221)),
    ("hr-unit",  "bpm",     (109, 204, 146, 224)),
    ("steps",    "45,678",  (42, 243, 123, 269)),
    ("dist",     "99.9",    (195, 243, 246, 265)),
    ("dist-unit", "km",     (253, 248, 278, 264)),
    ("temp-21",  "21",      (123, 280, 146, 300)),
    ("temp-dot0", ".0",     (152, 280, 170, 300)),
    ("temp-unit", "°C", (177, 283, 197, 300)),
    ("rise",     "06:1",    (40, 305, 86, 326)),
    ("rise-2",   "2",       (92, 305, 105, 325)),
    ("set",      "18:47",   (216, 305, 279, 326)),
]

OPTS = dict(top=M.hex_rgb("#E1C48D"), mid=M.hex_rgb("#E9CC96"), bottom=M.hex_rgb("#B29055"),
            spec=M.hex_rgb("#FFF7D6"), dark=M.hex_rgb("#593717"), bevel=True,
            shadow=M.hex_rgb("#0A0A06"), shadow_alpha=250, shadow_dx=2, shadow_dy=5, shadow_blur=3.6,
            outline=True, outline_px=2, outline_blur=1.3, outline_strength=0.95, outline_colour=(18, 10, 4),
            bevel_px=1, emboss=True, emboss_k=0.35)


# the design's colon is heavier than Urbanist's: 14 px dots against 11, so that run is set 27 % larger
# the design's colon is heavier than Urbanist's (14 px dots against 11), so its mask is dilated
# instead of scaled: scaling matched the dots but pushed the colon 12 px out of its box
RUN_SCALE = {}
# the design's face is a bold raised plate: the clock is set Bold and dilated, the values SemiBold, and the
# small runs stay Medium so a 1 px rim cannot eat a 4 px stroke
RUN_INSTANCE = {"clock-2": "Bold", "clock-3": "Bold", "clock-5": "Bold", "clock-9": "Bold"}
RUN_DIL = {"clock-2": 1, "clock-3": 1, "clock-5": 1, "clock-9": 1}
RUN_DILATE = {"clock-c": 2}
# a dilated glyph gets taller, and the auto-fit below would shrink the font to cancel that out, so this
# run keeps its design ink height and is allowed to grow
NO_FIT = set()   # auto-fit handles every run now that dilation survives the crop


def bright_box(c):
    """The GLYPH's ink box inside a composite that also carries a shadow."""
    a = np.array(c)
    m = (a[..., 3] > 200) & (a[..., :3].mean(2) > 120)
    ys, xs = np.where(m)
    return int(xs.min()), int(ys.min()), int(xs.max()), int(ys.max())


def render_at(string, box_h, opts, tol=1, fit=True):
    """Returns (composite, dx, dy): the composite keeps the shadow, dx/dy are where the INK starts,
    so the caller pastes at (box_x - dx, box_y - dy) and the shadow is free to overflow the box."""
    inst = opts.get("instance", "Medium")
    """Render the glyphs so their FINAL box height (bevel + shadow included) equals box_h."""
    ink_h = box_h
    best = None
    for _ in range(5):
        if not fit:
            font = M.load_font(FONT, ink_h, inst)
            c = M.compose(string, font, opts)
            arr = np.array(c)
            ys, xs = np.where(arr[..., 3] > 8)
            c = c.crop((int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1))
            bx0, by0, _, _ = bright_box(c)
            return c, bx0, by0
        font = M.load_font(FONT, ink_h, inst)
        c = M.compose(string, font, opts)
        arr = np.array(c)
        ys, xs = np.where(arr[..., 3] > 8)
        box = c.crop((int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1))
        bx0, by0, bx1, by1 = bright_box(box)
        best = (box, bx0, by0)
        d = (by1 - by0 + 1) - box_h
        if abs(d) <= tol:
            break
        ink_h -= d
        ink_h = max(6, ink_h)
    return best


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=os.path.join(ROOT, "out", "sim_text_layer.png"))
    ap.add_argument("--compare", default=os.path.join(ROOT, "out", "text_compare.png"))
    ap.add_argument("--zoom", type=int, default=3)
    a = ap.parse_args()

    # the design's run boxes include its own shadow; fit the INK to the design's bright ink, not the box
    nb3 = np.array(Image.open(os.path.join(ROOT, "docs", "layers", "text_1x.png")).convert("RGBA"))
    def design_ink(x0, y0, x1, y1):
        sub = nb3[y0:y1 + 1, x0:x1 + 1]
        m = (sub[..., 3] > 200) & (sub[..., :3].mean(2) > 120)
        ys, xs = np.where(m)
        if not len(ys):
            return None
        return x0 + xs.min(), y0 + ys.min(), int(xs.max() - xs.min() + 1), int(ys.max() - ys.min() + 1)

    layer = Image.new("RGBA", (320, 360), (0, 0, 0, 0))
    rows = []
    for label, s, (x0, y0, x1, y1) in GROUPS:
        ink = design_ink(x0, y0, x1, y1)
        ih, px0, py0 = (ink[3], ink[0], ink[1]) if ink else (y1 - y0 + 1, x0, y0)
        scale = RUN_SCALE.get(label, 1.0)
        if scale != 1.0:
            ih = int(round(ih * scale))
        opts = dict(OPTS)
        opts["emboss"] = True
        opts["emboss_k"] = 0.35
        # a 1 px rim covers ~60 % of a 5 px stroke: keep it for the clock only, emboss everywhere else
        opts["bevel"] = ih >= 40
        opts["bevel_px"] = 1
        opts["instance"] = RUN_INSTANCE.get(label, "SemiBold")
        if label in RUN_DILATE:
            opts["mask_dilate"] = RUN_DILATE[label]
        if label in RUN_DIL:
            opts["mask_dilate"] = RUN_DIL[label]
        glyphs, gdx, gdy = render_at(s, ih, opts, fit=label not in NO_FIT)
        # a scaled run is centred in its own box
        # align the INK to the design's box; the shadow is free to fall outside it
        layer.alpha_composite(glyphs, (max(px0 - gdx, 0), max(py0 - gdy, 0)))
        rows.append((label, s, (x0, y0, x1, y1), glyphs.width - gdx, glyphs.height - gdy))

    layer.save(a.out)
    print("%-8s %-10s %-22s %-14s %s" % ("group", "string", "NB3 box (x0 y0 x1 y1)", "NB3 w x h", "mine ink w x h"))
    for label, s, (x0, y0, x1, y1), w, h in rows:
        bw, bh = x1 - x0 + 1, y1 - y0 + 1
        print("%-8s %-10s %-22s %3d x %-3d     %3d x %-3d  %s"
              % (label, s, "%d %d %d %d" % (x0, y0, x1, y1), bw, bh, w, h,
                 "ok" if abs(h - bh) <= 2 else "h off by %+d" % (h - bh)))

    # side-by-side + overlay, on the plate so the metal reads
    plate = Image.open(os.path.join(ROOT, "docs", "layers", "plate_1x.png")).convert("RGBA")
    nb3 = Image.open(os.path.join(ROOT, "docs", "layers", "text_1x.png")).convert("RGBA")

    def on_plate(lay, tint=None):
        c = Image.new("RGBA", (320, 360), (0, 0, 0, 0))
        c.alpha_composite(plate)
        c.alpha_composite(lay)
        return c

    left = on_plate(nb3)
    right = on_plate(layer)
    # overlay: NB3 in cyan, mine in red, both at 55 % - coincidence reads grey, mismatch shows both colours
    def tinted(lay, colour):
        arr = np.array(lay)
        out = np.zeros_like(arr)
        out[..., 0], out[..., 1], out[..., 2] = colour
        out[..., 3] = (arr[..., 3] > 40) * 150
        return Image.fromarray(out)
    over = Image.new("RGBA", (320, 360), (0, 0, 0, 0))
    over.alpha_composite(plate)
    over.alpha_composite(tinted(nb3, (0, 220, 220)))
    over.alpha_composite(tinted(layer, (255, 40, 40)))

    Z = a.zoom
    sheet = Image.new("RGB", (3 * 320 * Z + 40, 360 * Z + 40), (22, 22, 22))
    d = ImageDraw.Draw(sheet)
    lf = ImageFont.truetype(FONT, 20)
    for i, (title, im) in enumerate([("NB3 text layer", left), ("mine", right), ("NB3 cyan / mine red", over)]):
        x = 10 + i * (320 * Z + 10)
        d.text((x, 8), title, font=lf, fill=(235, 235, 235))
        sheet.paste(im.convert("RGB").resize((320 * Z, 360 * Z), Resampling.NEAREST), (x, 34))
    sheet.save(a.compare)
    print("\nlayer   ->", a.out)
    print("compare ->", a.compare, sheet.size)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
