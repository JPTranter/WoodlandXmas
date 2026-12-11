"""Number the text layer's runs so each can be compared against the design it came from.

python gen/text_runs_boxes.py --img docs/layers/text_1x.png --out out/runs_numbered.png
"""

import argparse
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from PIL.Image import Resampling


def runs(ink, col_gap=4, row_gap=1):
    h, w = ink.shape
    rows = ink.sum(1)
    bands, s = [], None
    for y, v in enumerate(rows):
        if v and s is None:
            s = y
        elif not v and s is not None:
            bands.append((s, y - 1))
            s = None
    if s is not None:
        bands.append((s, h - 1))
    out = []
    for y0, y1 in bands:
        cols = ink[y0 : y1 + 1].any(0)
        x = 0
        while x < w:
            if not cols[x]:
                x += 1
                continue
            end, gap = x, 0
            x2 = x
            while x2 < w:
                if cols[x2]:
                    end, gap = x2, 0
                else:
                    gap += 1
                    if gap > col_gap:
                        break
                x2 += 1
            sub = ink[:, x : end + 1]
            ys = np.where(sub.any(1))[0]
            ys = ys[(ys >= y0) & (ys <= y1)]
            if len(ys):
                out.append((x, int(ys.min()), end, int(ys.max())))
            x = end + 1
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--img", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--thresh", type=int, default=24)
    ap.add_argument("--zoom", type=int, default=3)
    a = ap.parse_args()

    im = Image.open(a.img).convert("RGBA")
    ink = np.array(im)[..., 3] > a.thresh
    rs = runs(ink)
    rs.sort(key=lambda r: (r[1], r[0]))

    bg = Image.new("RGBA", im.size, (60, 45, 30, 255))
    bg.alpha_composite(im)
    Z = a.zoom
    big = bg.convert("RGB").resize((im.width * Z, im.height * Z), Resampling.NEAREST)
    d = ImageDraw.Draw(big)
    lf = ImageFont.load_default()
    print("%2s  %-24s %-8s %-8s" % ("#", "box x0..x1  y0..y1", "w x h", "h/H"))
    for i, (x0, y0, x1, y1) in enumerate(rs, 1):
        d.rectangle([x0 * Z, y0 * Z, x1 * Z, y1 * Z], outline=(0, 255, 255), width=1)
        d.text((x0 * Z + 1, y0 * Z - 10), str(i), font=lf, fill=(0, 255, 255))
        print(
            "%2d  x %3d..%-3d  y %3d..%-3d  %3d x %-3d"
            % (i, x0, x1, y0, y1, x1 - x0 + 1, y1 - y0 + 1)
        )
    big.save(a.out)
    print("->", a.out, big.size)
    return 0


if __name__ == "__main__":
    sys.exit(main())
