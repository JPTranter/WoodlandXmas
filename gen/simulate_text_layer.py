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
import make_bevel_font as M  # noqa: E402

ROOT = os.path.dirname(HERE)
FONT = r"C:\Users\jptra\Projects\garmin-faces\VenuSq2Readouts\gen\fonts-src\Urbanist.ttf"

# ONE RUN PER STRING, as the face draws them. The design's bright-ink box is the anchor and every READING is
# held at the 26 px floor even where the design set it smaller (80 %, the date, the sun times). Units keep the
# design's size: a unit is not a reading.
# SIZE IS A RATIO OF PANEL HEIGHT, taken from the design itself, not a fixed px floor. The body of the design's
# readings sits at 5.0-7.2 % of 360; the clock is 18.3 %; the units 3.9-5.0 %. Only `80%` was an outlier at
# 3.9 %, so it is lifted to the 5.0 % norm. Every run is CENTRED on the design's own ink box, both axes, so a
# wider string grows symmetrically instead of drifting to one side.
PANEL_H = 360.0
RUNS = [
    # label, string, design ink box (x0, y0, x1, y1), ink height as % of panel height
    ("battery", "80%", (253, 35, 289, 48), 5.00),
    ("date", "Wed 31", (113, 59, 202, 79), 5.83),
    ("clock", "23:59", (48, 101, 270, 166), 18.33),
    ("hr", "140", (45, 193, 101, 218), 7.22),
    ("hr-unit", "bpm", (109, 205, 145, 222), 5.00),
    ("steps", "45,678", (46, 244, 125, 267), 6.67),
    ("dist", "99.9", (195, 244, 245, 262), 5.28),
    ("dist-unit", "km", (254, 249, 277, 262), 3.89),
    ("temp", "21.0", (124, 281, 170, 298), 5.00),
    ("temp-unit", "°C", (178, 284, 196, 298), 4.17),
    ("rise", "06:12", (41, 306, 104, 323), 5.00),
    ("set", "18:47", (216, 306, 278, 323), 5.00),
]

OPTS = dict(
    top=M.hex_rgb("#E1C48D"),
    mid=M.hex_rgb("#E9CC96"),
    bottom=M.hex_rgb("#B29055"),
    spec=M.hex_rgb("#FFF7D6"),
    dark=M.hex_rgb("#593717"),
    bevel=True,
    shadow=M.hex_rgb("#0A0A06"),
    shadow_alpha=250,
    shadow_dx=2,
    shadow_dy=5,
    shadow_blur=3.6,
    outline=True,
    outline_px=2,
    outline_blur=1.3,
    outline_strength=0.95,
    outline_colour=(18, 10, 4),
    bevel_px=1,
    emboss=True,
    emboss_k=0.35,
)


# the design's colon is heavier than Urbanist's: 14 px dots against 11, so that run is set 27 % larger
# the design's colon is heavier than Urbanist's (14 px dots against 11), so its mask is dilated
# instead of scaled: scaling matched the dots but pushed the colon 12 px out of its box
RUN_SCALE = {}
# the design's face is a bold raised plate: the clock is set Bold and dilated, the values SemiBold, and the
# small runs stay Medium so a 1 px rim cannot eat a 4 px stroke
RUN_INSTANCE = {"clock": "Bold"}
RUN_DIL = {"clock": 1}
RUN_DILATE = {}
# a dilated glyph gets taller, and the auto-fit below would shrink the font to cancel that out, so this
# run keeps its design ink height and is allowed to grow
NO_FIT = set()  # auto-fit handles every run now that dilation survives the crop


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
            bx0, by0, bx1, by1 = bright_box(c)
            return c, bx0, by0, bx1 - bx0 + 1, by1 - by0 + 1
        font = M.load_font(FONT, ink_h, inst)
        c = M.compose(string, font, opts)
        arr = np.array(c)
        ys, xs = np.where(arr[..., 3] > 8)
        box = c.crop((int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1))
        bx0, by0, bx1, by1 = bright_box(box)
        best = (box, bx0, by0, bx1 - bx0 + 1, by1 - by0 + 1)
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
        sub = nb3[y0 : y1 + 1, x0 : x1 + 1]
        m = (sub[..., 3] > 200) & (sub[..., :3].mean(2) > 120)
        ys, xs = np.where(m)
        if not len(ys):
            return None
        return (
            x0 + xs.min(),
            y0 + ys.min(),
            int(xs.max() - xs.min() + 1),
            int(ys.max() - ys.min() + 1),
        )

    layer = Image.new("RGBA", (320, 360), (0, 0, 0, 0))
    rows = []
    for label, s, (x0, y0, x1, y1), pct in RUNS:
        ink = design_ink(x0, y0, x1, y1)
        if ink is None:
            ix0, iy0, iw, ih = x0, y0, x1 - x0 + 1, y1 - y0 + 1
        else:
            ix0, iy0, iw, ih = ink

        ih = max(6, int(round(pct * PANEL_H / 100.0)))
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
        glyphs, gdx, gdy, gwide, ghigh = render_at(s, ih, opts, fit=label not in NO_FIT)
        # a scaled run is centred in its own box
        # centre on the design's ink centre, sit the ink bottom on the design's ink bottom
        gw = gwide  # the BRIGHT ink, not the composite: the shadow is not ink
        gh = ghigh
        # CENTRED on the design's ink box, both axes: a wider string grows out from the same centre
        px = ix0 + (iw - gw) // 2
        py = iy0 + (ih - gh) // 2
        layer.alpha_composite(glyphs, (max(px - gdx, 0), max(py - gdy, 0)))
        rows.append(
            (
                label,
                s,
                (ix0, iy0, ix0 + iw - 1, iy0 + ih - 1),
                glyphs.width - gdx,
                glyphs.height - gdy,
            )
        )

    layer.save(a.out)
    print(
        "%-8s %-10s %-22s %-14s %s"
        % ("group", "string", "NB3 box (x0 y0 x1 y1)", "NB3 w x h", "mine ink w x h")
    )
    for label, s, (x0, y0, x1, y1), w, h in rows:
        bw, bh = x1 - x0 + 1, y1 - y0 + 1
        print(
            "%-8s %-10s %-22s %3d x %-3d     %3d x %-3d  %s"
            % (
                label,
                s,
                "%d %d %d %d" % (x0, y0, x1, y1),
                bw,
                bh,
                w,
                h,
                "ok" if abs(h - bh) <= 2 else "h off by %+d" % (h - bh),
            )
        )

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
    for i, (title, im) in enumerate(
        [("NB3 text layer", left), ("mine", right), ("NB3 cyan / mine red", over)]
    ):
        x = 10 + i * (320 * Z + 10)
        d.text((x, 8), title, font=lf, fill=(235, 235, 235))
        sheet.paste(im.convert("RGB").resize((320 * Z, 360 * Z), Resampling.NEAREST), (x, 34))
    sheet.save(a.compare)
    print("\nlayer   ->", a.out)
    print("compare ->", a.compare, sheet.size)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
