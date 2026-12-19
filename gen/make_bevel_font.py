"""Bake the design's metal type into the glyph atlas: vertical gradient, 1 px bevel, soft shadow.

Why baked and not drawn: Connect IQ's `drawText` paints a font's glyph in ONE colour, so a gradient fill is
impossible at draw time, and a bevel faked by three offset draws costs three passes per text run every
frame. The atlas is generated offline, so the whole treatment costs nothing at runtime - the face draws one
bitmap glyph per character, exactly as it does now.

The treatment is measured off the chosen design's own text layer (see the numbers in --help defaults):
a vertical fill gradient, a 1 px specular rim on the TOP-LEFT edges, a 1 px dark rim on the BOTTOM-RIGHT
edges, and a soft outer shadow.

    python gen/make_bevel_font.py --out out/bevel_proof.png
    python gen/make_bevel_font.py --font ../WoodlandXmas/.../Urbanist.ttf
"""

import argparse
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageOps
from PIL.Image import Resampling

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FONT_CANDIDATES = [
    os.path.join(ROOT, "gen", "fonts-src", "Urbanist.ttf"),
    os.path.join(ROOT, "..", "VenuSq2Readouts", "gen", "fonts-src", "Urbanist.ttf"),
    r"C:\Users\jptra\Projects\garmin-faces\VenuSq2Readouts\gen\fonts-src\Urbanist.ttf",
]
PLATE = [os.path.join(ROOT, "docs", "layers", "plate_1x.png")]


def hex_rgb(s):
    s = s.lstrip("#")
    return tuple(int(s[i : i + 2], 16) for i in (0, 2, 4))


def load_font(path, ink_h, instance="Medium"):
    """Size a TTF so a digit's INK height is exactly ink_h px, then pin the instance."""
    size = ink_h * 2
    for _ in range(20):
        f = ImageFont.truetype(path, size)
        if instance:
            try:
                f.set_variation_by_name(instance)
            except Exception:
                pass
        im = Image.new("L", (size * 2, size * 3), 0)
        ImageDraw.Draw(im).text((10, 10), "0", font=f, fill=255)
        bb = im.getbbox()
        if bb:
            h = bb[3] - bb[1]
            if abs(h - ink_h) <= 1:
                return f
            size = max(6, int(round(size * ink_h / h)))
    return f


def mask_of(text, font):
    im = Image.new("L", (1600, 400), 0)
    ImageDraw.Draw(im).text((20, 20), text, font=font, fill=255)
    bb = im.getbbox()
    return im.crop(bb) if bb else im


def gradient_fill(mask, stops, texture=None):
    """Vertical gradient clipped by the glyph mask. stops = [(t, rgb), ...]; optional texture multiply."""
    mask = np.array(mask)
    h, w = mask.shape
    g = np.zeros((h, w, 3), np.float32)
    for y in range(h):
        t = y / max(h - 1, 1)
        lo, hi = stops[0], stops[-1]
        for i in range(len(stops) - 1):
            if stops[i][0] <= t <= stops[i + 1][0]:
                lo, hi = stops[i], stops[i + 1]
                break
        span = max(hi[0] - lo[0], 1e-6)
        f = (t - lo[0]) / span
        g[y, :, :] = [lo[1][c] + (hi[1][c] - lo[1][c]) * f for c in range(3)]
    if texture is not None:
        tex = np.array(texture.convert("L").resize((w, h)), np.float32)
        norm = tex / max(tex.mean(), 1.0)
        norm = np.clip(0.72 + 0.56 * (norm - 1.0) + 0.28, 0.72, 1.18)
        g = np.clip(g * norm[..., None], 0, 255)
    a = (mask.astype(np.float32) / 255.0)[..., None]
    out = np.dstack([g, a * 255]).astype(np.uint8)
    return Image.fromarray(out, "RGBA")


def bevel(mask, spec, dark, px=1):
    """A `px`-wide specular rim on the top-left edges and the same on the bottom-right."""
    m = np.array(mask) > 128
    m_down_right = m.copy()
    m_up_left = m.copy()
    for k in range(1, px + 1):
        d = np.zeros_like(m)
        d[:-k, :-k] = m[k:, k:]
        u = np.zeros_like(m)
        u[k:, k:] = m[:-k, :-k]
        m_down_right &= d
        m_up_left &= u
    light = m & ~m_up_left  # up-left neighbour outside: the TOP-LEFT edge
    darkr = m & ~m_down_right  # down-right neighbour outside: the BOTTOM-RIGHT edge
    h, w = m.shape
    rgb = np.zeros((h, w, 3), np.uint8)
    rgb[light] = spec
    rgb[darkr] = dark
    al = np.zeros((h, w), np.uint8)
    al[light | darkr] = 255
    return Image.fromarray(np.dstack([rgb, al]), "RGBA")


def emboss_shade(mask, fill_rgb, spec, dark, k=0.55, radius=0.8):
    """Directional shade from the glyph's own height field: soft, and it cannot hollow thin strokes.

    A hard 1 px rim covers ~60 % of a 5 px stroke, which is why a rim-based bevel turned small text into
    outlines. This shades the FILL instead, using the blurred mask's gradient, so the interior stays the
    fill colour and the light falls only where the surface turns.
    """
    h = np.array(mask.filter(ImageFilter.GaussianBlur(radius)), np.float32) / 255.0
    gy, gx = np.gradient(h)
    lam = (gx + gy) / np.sqrt(2.0)  # RAISED: brightness where the surface climbs toward the light
    lam = np.clip(lam * k * 6.0, -1.0, 1.0)
    base = np.array(fill_rgb.convert("RGB"), np.float32)
    spec_a = np.clip(lam, 0, 1)[..., None]
    dark_a = np.clip(-lam, 0, 1)[..., None]
    out = (
        base
        + (np.array(spec, np.float32) - base) * spec_a * 0.55
        + (np.array(dark, np.float32) - base) * dark_a * 0.55
    )
    out = np.clip(out, 0, 255).astype(np.uint8)
    al = np.array(fill_rgb.getchannel("A"))
    return Image.fromarray(np.dstack([out, al]), "RGBA")


def soft_shadow(mask, colour, alpha, dx, dy, blur):
    """Pad to the shadow's own reach: a fixed 8 px canvas clipped the tail as soon as dy/blur grew."""
    pad = int(max(4, abs(dx), abs(dy)) + 3 * max(float(blur), 1.0) + 4)
    m = Image.new("L", (mask.width + 2 * pad, mask.height + 2 * pad), 0)
    m.paste(mask, (pad + dx, pad + dy))
    m = m.filter(ImageFilter.GaussianBlur(blur))
    a = m.point(lambda v: int(v * alpha / 255))
    rgb = Image.new("RGBA", m.size, colour + (0,))
    rgb.putalpha(a)
    return rgb, pad


def compose_mask(mask, opts):
    """Run the whole treatment on an arbitrary MASK, returning (image, ink_dx, ink_dy).

    ink_dx/ink_dy say where the glyph's ink sits inside the returned image, so a caller can place the ink at a
    known origin while the shadow and halo fall outside it."""
    return _compose_mask(mask, opts)


def compose(text, font, opts):
    mask = mask_of(text, font)
    return _compose_mask(mask, opts)[0]


def _compose_mask(mask, opts):
    shadow_img, shadow_pad = (None, 0)
    if opts["shadow_alpha"]:
        shadow_img, shadow_pad = soft_shadow(
            mask,
            opts["shadow"],
            opts["shadow_alpha"],
            opts["shadow_dx"],
            opts["shadow_dy"],
            opts["shadow_blur"],
        )
    if opts.get("mask_dilate"):
        dil = int(opts["mask_dilate"])
        # the mask is cropped tight, so a filter cannot grow past the crop: pad, filter, re-crop
        pad = 2 * dil + 2
        grow = ImageOps.expand(mask, border=pad, fill=0).filter(ImageFilter.MaxFilter(2 * dil + 1))
        mask = grow.crop(grow.getbbox())
    B = 8 + shadow_pad
    canvas = Image.new("RGBA", (mask.width + 2 * B, mask.height + 2 * B), (0, 0, 0, 0))
    if shadow_img is not None:
        canvas.alpha_composite(shadow_img, (B - shadow_pad, B - shadow_pad))
    stops = [(0.0, opts["top"])]
    if opts.get("mid"):
        stops.append((0.40, opts["mid"]))
    stops.append((1.0, opts["bottom"]))
    fill = gradient_fill(mask, stops, opts.get("texture"))
    if opts.get("outline"):
        # the design's contour is a SOFT halo, not a hard ring: dilate, blur, and let the fill sit on top.
        # A hard 1 px ring reads as a sticker outline; a blurred one reads as carved metal standing off wood.
        dil = int(opts.get("outline_px", 2))
        pad = 2 * dil + 4
        grow = ImageOps.expand(mask, border=pad, fill=0).filter(ImageFilter.MaxFilter(2 * dil + 1))
        if opts.get("outline_blur"):
            grow = grow.filter(ImageFilter.GaussianBlur(float(opts["outline_blur"])))
        ring = np.array(grow, np.uint8)
        oc = opts.get("outline_colour", (20, 11, 5))
        o = np.zeros((ring.shape[0], ring.shape[1], 4), np.uint8)
        o[..., 0], o[..., 1], o[..., 2] = oc
        o[..., 3] = (ring.astype(np.float32) * float(opts.get("outline_strength", 0.95))).astype(
            np.uint8
        )
        canvas.alpha_composite(Image.fromarray(o, "RGBA"), (B - pad, B - pad))
    if opts.get("emboss"):
        shaded = emboss_shade(mask, fill, opts["spec"], opts["dark"], opts.get("emboss_k", 0.55))
        canvas.alpha_composite(shaded, (B, B))
        if opts.get("bevel"):
            bv = bevel(mask, opts["spec"], opts["dark"], opts.get("bevel_px", 1))
            canvas.alpha_composite(bv, (B, B))
    elif opts["bevel"]:
        bv = bevel(mask, opts["spec"], opts["dark"], opts.get("bevel_px", 1))
        canvas.alpha_composite(bv, (B, B))
    a = np.array(canvas)
    m = (a[..., 3] > 200) & (a[..., :3].mean(2) > 120)
    if m.any():
        ys, xs = np.where(m)
        return canvas, int(xs.min()), int(ys.min())
    return canvas, 0, 0


def main():
    ap = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter
    )
    ap.add_argument("--font", default=None)
    ap.add_argument("--instance", default="Medium")
    ap.add_argument("--out", default=os.path.join(ROOT, "out", "bevel_proof.png"))
    # measured on the design's own text layer
    ap.add_argument("--top", default="#E1C48D", help="fill at the top (measured)")
    ap.add_argument("--bottom", default="#BB975F", help="fill at the bottom (measured)")
    ap.add_argument(
        "--mid", default="#E9CC96", help="fill at 40%% height - the design's sheen (measured)"
    )
    ap.add_argument("--spec", default="#FFF7D6", help="specular rim, measured")
    ap.add_argument("--dark", default="#593717", help="dark rim, measured")
    ap.add_argument("--shadow", default="#1E1206")
    ap.add_argument("--flat", default="#ECD39F", help="the panel's flat ink, for comparison")
    a = ap.parse_args()

    font_path = a.font or next((p for p in FONT_CANDIDATES if os.path.exists(p)), None)
    if not font_path:
        raise SystemExit("no Urbanist.ttf found; pass --font")
    print("font:", font_path)

    plate_path = next((p for p in PLATE if os.path.exists(p)), None)
    plate = (
        Image.open(plate_path).convert("RGBA")
        if plate_path
        else Image.new("RGBA", (320, 360), (60, 40, 20, 255))
    )
    print("plate:", plate_path or "flat fallback")

    clock = "23:59"
    values = "45,678  21.0 C"
    f_clock = load_font(font_path, 62, a.instance)
    f_val = load_font(font_path, 30, a.instance)

    variants = [
        (
            "A  flat ink (what drawText gives)",
            dict(
                top=hex_rgb(a.flat),
                bottom=hex_rgb(a.flat),
                spec=None,
                dark=None,
                bevel=False,
                shadow=hex_rgb(a.shadow),
                shadow_alpha=0,
                shadow_dx=0,
                shadow_dy=0,
                shadow_blur=0,
            ),
        ),
        (
            "B  gradient only",
            dict(
                top=hex_rgb(a.top),
                mid=hex_rgb(a.mid),
                bottom=hex_rgb(a.bottom),
                spec=None,
                dark=None,
                bevel=False,
                shadow=hex_rgb(a.shadow),
                shadow_alpha=0,
                shadow_dx=0,
                shadow_dy=0,
                shadow_blur=0,
            ),
        ),
        (
            "C  gradient + 1 px bevel",
            dict(
                top=hex_rgb(a.top),
                mid=hex_rgb(a.mid),
                bottom=hex_rgb(a.bottom),
                spec=hex_rgb(a.spec),
                dark=hex_rgb(a.dark),
                bevel=True,
                shadow=hex_rgb(a.shadow),
                shadow_alpha=0,
                shadow_dx=0,
                shadow_dy=0,
                shadow_blur=0,
            ),
        ),
        (
            "D  gradient + bevel + soft shadow",
            dict(
                top=hex_rgb(a.top),
                mid=hex_rgb(a.mid),
                bottom=hex_rgb(a.bottom),
                spec=hex_rgb(a.spec),
                dark=hex_rgb(a.dark),
                bevel=True,
                shadow=hex_rgb(a.shadow),
                shadow_alpha=110,
                shadow_dx=1,
                shadow_dy=2,
                shadow_blur=1.2,
            ),
        ),
        (
            "E  + wood texture inside the glyph",
            dict(
                top=hex_rgb(a.top),
                mid=hex_rgb(a.mid),
                bottom=hex_rgb(a.bottom),
                spec=hex_rgb(a.spec),
                dark=hex_rgb(a.dark),
                bevel=True,
                shadow=hex_rgb(a.shadow),
                shadow_alpha=110,
                shadow_dx=1,
                shadow_dy=2,
                shadow_blur=1.2,
                texture=plate.crop((150, 40, 310, 150)),
            ),
        ),
    ]

    rows = []
    for label, opts in variants:
        c = compose(clock, f_clock, opts)
        v = compose(values, f_val, opts)
        strip = Image.new("RGBA", (320, 130), (0, 0, 0, 0))
        strip.alpha_composite(c, ((320 - c.width) // 2, 4))
        strip.alpha_composite(v, ((320 - v.width) // 2, 80))
        on_plate = Image.new("RGBA", (320, 360), (0, 0, 0, 0))
        on_plate.alpha_composite(plate)
        on_plate.alpha_composite(strip, (0, 130))
        rows.append((label, on_plate.convert("RGB")))

    Z = 2
    sheet = Image.new("RGB", (320 * Z * 2 + 30, 360 * Z * 2 + 60), (22, 22, 22))
    d = ImageDraw.Draw(sheet)
    label_font = ImageFont.truetype(font_path, 18)
    for i, (label, im) in enumerate(rows):
        x = 10 + (i % 2) * (320 * Z + 10)
        y = 30 + (i // 2) * (360 * Z + 25)
        sheet.paste(im.resize((320 * Z, 360 * Z), Resampling.NEAREST), (x, y))
        d.text((x, y - 22), label, font=label_font, fill=(235, 235, 235))
    os.makedirs(os.path.dirname(a.out), exist_ok=True)
    sheet.save(a.out)
    print("proof ->", a.out, sheet.size)

    # re-measure the simulation the same way the design was measured
    c = compose(clock, f_clock, variants[3][1])
    arr = np.array(c)
    m = arr[..., 3] > 200
    ys, xs = np.where(m)
    h = ys.max() - ys.min() + 1
    for pct in (10, 50, 90):
        y = ys.min() + int(h * pct / 100) - 1
        row = arr[y]
        rm = row[..., 3] > 200
        if rm.sum():
            med = np.median(row[rm][:, :3], axis=0).astype(int)
            print("  %2d%% of ink height -> #%02X%02X%02X" % (pct, *med))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
