"""Split the accents layer into the FUNCTIONAL pieces the face needs.

The accents came back as one still with the heart-zone capsules already lit and the body-battery arc already
drawn at one level. A face cannot use that: the capsules must light 1..5 with the zone, and the arc must show
the battery. So the layer is cut into:

    XmasArc<0..10>      the top arc at 11 battery levels (body battery)
    XmasCapU<0..4>      the five capsules, unlit
    XmasCapL<0..4>      the five capsules, lit

    python gen/make_xmas_accents.py

The capsules are one shape drawn five times at a 23 px pitch; the lit and unlit colours are sampled from the
artwork's own lit and unlit capsules, so the treatment stays the design's.
"""

import os

import numpy as np
from PIL import Image
from PIL.Image import Resampling

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
LAYER = os.path.join(ROOT, "docs", "layers", "accents_1x.png")
DRAW = os.path.join(ROOT, "ciq", "resources", "drawables")
XML = os.path.join(DRAW, "drawables.xml")
MC = os.path.join(ROOT, "ciq", "source", "XAccents.mc")

ARC_BOX = (78, 23, 242, 61)  # the top arc component
CAP_Y = 189
CAP_H = 36
CAP_X0 = 165
CAP_PITCH = 23
CAP_W = 22
STEPS = 11  # battery states: 0..10


def save(img, rid, name, ids):
    img.save(os.path.join(DRAW, name))
    ids.append((rid, name))


def main():
    acc = Image.open(LAYER).convert("RGBA")
    ids = []

    # ---- the arc: ONE rail (outline + mid line) plus a circle marker that travels along it.
    # The artwork shipped the rail with its progress drawn as a filled left portion and a solid disc
    # sitting on the mid line. The user's rule: the rail is ALWAYS the full outline + mid line, and the
    # CIRCLE on the mid line is the only thing that moves. So the disc is removed here, and the view
    # draws a filled circle at the battery's fraction along the rail's own fitted centreline.
    arc = acc.crop(ARC_BOX)
    a = np.array(arc).astype(int)
    ink = a[..., 3] > 40
    xs = np.where(ink.any(0))[0]
    x0, x1 = xs.min(), xs.max()
    mid_x = (x0 + x1) / 2.0

    # locate the disc: its columns carry far more opaque px than the hollow rail (measured 16 vs 9)
    density = ink.sum(0)
    typical = np.median(density[density > 0])
    disc_cols = np.where(density > typical + 4)[0]
    if len(disc_cols) == 0:
        raise SystemExit("no disc found in the arc - the marker geometry cannot be derived")
    d_lo, d_hi = disc_cols.min(), disc_cols.max()
    disc_rows = np.where(ink[:, d_lo : d_hi + 1].any(1))[0]

    # remove it by mirroring the rail about its own centre (the art is symmetric, the disc is not)
    clean = a.copy()
    for x in range(d_lo, d_hi + 1):
        src = int(round(2 * mid_x - x))
        src = max(0, min(a.shape[1] - 1, src))
        clean[:, x] = a[:, src]
    # the mirror brings the rail's own mid-line dash phase with it, which is invisible at this size

    # The artwork's mid line is BRIGHTER before the marker and dimmer after it - a progress boundary
    # frozen where the marker used to be, which reads as a colour step in the middle of the rail. The
    # view redraws the line, so both tones are measured here and the boundary is placed at the reading.
    mid_mask = np.zeros_like(ink)
    for xm in range(clean.shape[1]):
        ysm = np.where(clean[:, xm, 3] > 40)[0]
        if len(ysm) < 3:
            continue
        tm, bm = ysm.min(), ysm.max()
        inner = [ym for ym in range(tm + 3, bm - 2) if clean[ym, xm, 3] > 40]
        if not inner:
            continue
        for ym in inner:
            mid_mask[ym, xm] = True
    disc_mid_x = int(round((d_lo + d_hi) / 2.0))
    xs_mid = np.arange(clean.shape[1])[None, :]
    lit_px = clean[mid_mask & (xs_mid < disc_mid_x)][:, :3]
    dim_px = clean[mid_mask & (xs_mid >= disc_mid_x)][:, :3]
    line_lit = tuple(int(v) for v in lit_px.mean(0)) if len(lit_px) else (215, 192, 150)
    line_dim = tuple(int(v) for v in dim_px.mean(0)) if len(dim_px) else (186, 157, 114)
    print(
        "mid line: lit %s (%d px), dim %s (%d px), boundary at x %d"
        % (line_lit, len(lit_px), line_dim, len(dim_px), disc_mid_x)
    )

    # A single, uniform line tone in the BITMAP: the frozen lit/dim boundary is what showed as a colour
    # step, so the bitmap now carries the EMPTY state only and the view paints the travelled part.
    # Ticks keep the artwork's own pixels.

    # the disc's colour is what the runtime marker is painted with
    disc_px = a[disc_rows[0] : disc_rows[-1] + 1, d_lo : d_hi + 1]
    disc_op = disc_px[disc_px[..., 3] > 200][:, :3]
    # the marker must READ against the mid line it travels on, and the mean of the disc is only a few units
    # brighter than the line - which drew an invisible dot on the wrist. Take the disc's brightest half for
    # the fill, and the rail's darkest ink for a 1 px ring.
    lum = disc_op @ np.array([299, 587, 114]) / 1000.0
    bright_half = disc_op[lum >= np.median(lum)]
    mark_rgb = tuple(int(v) for v in bright_half.mean(0))
    rail_rgb = clean[ink][:, :3]
    rail_lum = rail_rgb @ np.array([299, 587, 114]) / 1000.0
    ring_rgb = tuple(int(v) for v in rail_rgb[rail_lum <= np.percentile(rail_lum, 5)].mean(0))
    # the artwork's marker is about a twelfth of the rail's width, measured on its own disc
    mark_r = max(4, int(round((d_hi - d_lo + 1) / 2.0)))

    # fit the rail's centreline (the mid line) so the marker can travel along it
    pen_pts = []
    for x in range(clean.shape[1]):
        ys = np.where(clean[:, x, 3] > 40)[0]
        if len(ys) < 3:
            continue
        t, b = ys.min(), ys.max()
        inner = [y for y in ys if t + 3 <= y <= b - 3]
        if inner:
            pen_pts.append((x, float(np.mean(inner))))
    P = np.array(pen_pts, float)
    A = np.c_[P[:, 0], P[:, 1], np.ones(len(P))]
    bb = -(P[:, 0] ** 2 + P[:, 1] ** 2)
    D, E, F = np.linalg.lstsq(A, bb, rcond=None)[0]
    ccx, ccy = -D / 2, -E / 2
    cr = np.sqrt(ccx * ccx + ccy * ccy - F)
    ang0 = np.degrees(np.arctan2(P[0, 1] - ccy, P[0, 0] - ccx))
    ang1 = np.degrees(np.arctan2(P[-1, 1] - ccy, P[-1, 0] - ccx))
    resid = np.abs(np.hypot(P[:, 0] - ccx, P[:, 1] - ccy) - cr)
    print(
        "rail fit: centre (%.1f, %.1f) R %.1f, %.1f..%.1f deg, residual mean %.2f max %.2f px"
        % (ccx, ccy, cr, ang0, ang1, resid.mean(), resid.max())
    )

    # Uniform line tone, ticks untouched: the line is whatever lies within 2 px of the FITTED centreline,
    # a tick is what reaches beyond it. The artwork's own lit/dim boundary is removed here - it sat where
    # its marker was drawn, and the view now paints the travelled part at the reading.
    for xm in range(clean.shape[1]):
        if abs(xm - ccx) > cr:
            continue
        y_fit = ccy - np.sqrt(max(0.0, cr * cr - (xm - ccx) ** 2))
        for ym in range(max(0, int(y_fit) - 2), min(clean.shape[0], int(y_fit) + 3)):
            if clean[ym, xm, 3] > 40:
                clean[ym, xm, :3] = line_dim

    # 10 % smaller (the user's instruction), scaled about the rail's own centre so it stays put
    SHRINK = 0.9
    base = Image.fromarray(clean.astype("uint8"), "RGBA")
    old_w, old_h = base.size
    new_w, new_h = int(round(old_w * SHRINK)), int(round(old_h * SHRINK))
    prem = np.array(base, dtype=float)
    prem[..., :3] *= prem[..., 3:4] / 255.0  # premultiply before an alpha resize
    small = Image.fromarray(np.clip(prem, 0, 255).astype("uint8"), "RGBA").resize(
        (new_w, new_h), Resampling.LANCZOS
    )
    sm = np.array(small, dtype=float)
    sm[..., :3] = np.where(sm[..., 3:4] > 0, sm[..., :3] * 255.0 / np.maximum(sm[..., 3:4], 1), 0)
    base = Image.fromarray(np.clip(sm, 0, 255).astype("uint8"), "RGBA")
    save(base, "XmasArcBase", "xmas_arc_base.png", ids)

    sx, sy = new_w / float(old_w), new_h / float(old_h)
    # keep the rail's panel centre where it was: the artwork sat at ARC_BOX origin
    old_cx_panel = ARC_BOX[0] + old_w / 2.0
    old_cy_panel = ARC_BOX[1] + old_h / 2.0
    arc_x = int(round(old_cx_panel - new_w / 2.0))
    arc_y = int(round(old_cy_panel - new_h / 2.0))

    # ---- the five capsules: one shape, two treatments
    tiles = [
        np.array(
            acc.crop((CAP_X0 + i * CAP_PITCH, CAP_Y, CAP_X0 + i * CAP_PITCH + CAP_W, CAP_Y + CAP_H))
        ).astype(int)
        for i in range(5)
    ]
    shape = tiles[0][..., 3] > 40  # the artwork's own capsule shape
    lit_src, unlit_src = tiles[0], tiles[4]  # the layer shipped 3 lit and 2 unlit
    for i in range(5):
        for tag, src, rid in (("U", unlit_src, "XmasCapU%d" % i), ("L", lit_src, "XmasCapL%d" % i)):
            out = np.zeros_like(src)
            out[shape] = src[shape]  # keep the artwork's own shading
            save(
                Image.fromarray(out.astype("uint8"), "RGBA"),
                rid,
                "xmas_cap_%s_%d.png" % (tag.lower(), i),
                ids,
            )

    # ---- register, and emit the tables
    xml = open(XML, encoding="utf-8").read()
    add = "\n".join(
        '    <bitmap id="%s" filename="%s"/>' % (r, f) for r, f in ids if 'id="%s"' % r not in xml
    )
    if add:
        xml = xml.replace("  </drawables>", add + "\n  </drawables>")
        open(XML, "w", encoding="utf-8", newline="\n").write(xml)

    lines = [
        "// GENERATED by gen/make_xmas_accents.py - the functional accents.",
        "module XAccents {",
        "    // body battery: ONE rail (outline + mid line); the circle travels the mid line 0..100 %",
        "    const ARC_BASE = Rez.Drawables.XmasArcBase;",
        "    // heart zone: capsule i is lit when the zone is above i",
        "    const CAP_LIT = [",
    ]
    for i in range(5):
        lines.append("        Rez.Drawables.XmasCapL%d," % i)
    lines += ["    ];", "    const CAP_OFF = ["]
    for i in range(5):
        lines.append("        Rez.Drawables.XmasCapU%d," % i)
    lines += [
        "    ];",
        "    const ARC_X = %d;" % arc_x,
        "    const ARC_Y = %d;" % arc_y,
        "    // the fitted centreline, in the rail bitmap's own px",
        "    const CIRCLE_CX = %d;" % round(ccx * sx),
        "    const CIRCLE_CY = %d;" % round(ccy * sy),
        "    const CIRCLE_R = %d;" % round(cr * (sx + sy) / 2.0),
        "    const ANG0 = %d;" % round(ang0),
        "    const ANG1 = %d;" % round(ang1),
        "    const MARK_R = %d;" % max(5, int(round(mark_r * (sx + sy) / 2.0))),
        "    const MARK_RING = 0x%02X%02X%02X;" % ring_rgb,
        "    const LINE_LIT = 0x%02X%02X%02X;" % line_lit,
        "    const LINE_DIM = 0x%02X%02X%02X;" % line_dim,
        "    const LINE_R = 2;",
        # dc.setColor wants 0xRRGGBB, NOT an RGB565 word: a packed 565 value renders as a
        # completely different hue (marker rgb (206,176,125) is 0xCEB07D; packed 565 gave
        # 0x00CD8F and the marker drew teal-green on a gold rail).
        "    const MARK_COLOUR = 0x%02X%02X%02X;" % mark_rgb,
        "    const CAP_X = %d;" % CAP_X0,
        "    const CAP_Y = %d;" % CAP_Y,
        "    const CAP_PITCH = %d;" % CAP_PITCH,
        "}",
    ]
    open(MC, "w", encoding="utf-8", newline="\n").write("\n".join(lines) + "\n")
    print(
        "rail %dx%d at (%d,%d), marker rgb %s; capsules 5 lit + 5 unlit; wrote %s"
        % (new_w, new_h, arc_x, arc_y, mark_rgb, MC)
    )
    print("arc box %s, capsules from x %d pitch %d" % (ARC_BOX, CAP_X0, CAP_PITCH))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
