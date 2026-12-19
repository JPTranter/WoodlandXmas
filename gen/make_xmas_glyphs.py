"""Generate the Christmas face's glyph BITMAPS with the metal treatment baked in.

A Connect IQ `.fnt` atlas is alpha-only: `drawText` paints every glyph in ONE colour, so a gradient, a bevel
and a drop shadow cannot survive that route. Each glyph is therefore emitted as its own RGBA drawable with the
treatment baked, plus a metrics table (offset within the image, advance) so the view can lay out a string.

    python gen/make_xmas_glyphs.py

Emits:
    ciq/resources/drawables/xgf_<size>_<index>.png
    ciq/resources/drawables/drawables.xml   (bitmap ids appended)
    ciq/source/XGlyphs.mc                   (char -> bitmap, char -> [xoff, yoff, adv])
"""

import os
import sys

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import make_bevel_font as M  # noqa: E402

FONT = r"C:\Users\jptra\Projects\garmin-faces\VenuSq2Readouts\gen\fonts-src\Urbanist.ttf"
DRAW = os.path.join(ROOT, "ciq", "resources", "drawables")
XML = os.path.join(DRAW, "drawables.xml")
MC = os.path.join(ROOT, "ciq", "source", "XGlyphs.mc")

SIZES = {
    # bpm / km / degreeC, plus the letters a statute profile needs: mi, °F, and am/pm beside the clock
    "unit": (13, "SemiBold", "bpmk°C iFa"),
    # the battery, 20 % down from the 21 px small atlas
    "batt": (17, "SemiBold", "0123456789%"),
    #        ink  instance   charset
    "time": (66, "Bold", "0123456789:"),
    "val": (26, "SemiBold", "0123456789:.,°Cbpkm "),
    "small": (
        21,
        "SemiBold",
        # the weekday abbreviations of every Latin-script language the Venu Sq 2 lists, appended in one
        # block so no existing character moves: eng deu dut dan nob swe fin fre spa ita por ces pol hun
        # hrv slo slv est lav lit ron tur ind zsm vie
        "0123456789:.,%°C- "
        + "".join(dict.fromkeys("SunMonTueWedThuFriSat"))
        + "kmbp"
        + "ADEHIJKLNOPRVcfgjlqsvwxzÇáâåéöøúčśŠš",
    ),
}

OPTS = dict(
    top=M.hex_rgb("#E1C48D"),
    mid=M.hex_rgb("#E9CC96"),
    bottom=M.hex_rgb("#B29055"),
    spec=M.hex_rgb("#FFF7D6"),
    dark=M.hex_rgb("#593717"),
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
    emboss=True,
    emboss_k=0.35,
)


def glyph_mask(font, ch, ink):
    """Mask of one glyph plus its position relative to the drawing origin (the ascender line)."""
    pad = ink * 2
    canvas = Image.new("L", (pad * 2, pad * 2 + ink * 2), 0)
    ImageDraw.Draw(canvas).text((pad, pad), ch, font=font, fill=255)
    bb = canvas.getbbox()
    if bb is None:
        return None, 0, 0
    return canvas.crop(bb), bb[0] - pad, bb[1] - pad


def main():
    existing = open(XML, encoding="utf-8").read()
    new_ids, mc_rows = [], {}
    for name, (ink, inst, chars) in SIZES.items():
        # de-duplicate EVERY atlas: a repeated character emits two rows with the same key, and a
        # duplicate key in a Monkey C dictionary literal is a defect waiting for the next edit
        chars = "".join(dict.fromkeys(chars))
        font = M.load_font(FONT, ink, inst)
        opts = dict(OPTS)
        opts["bevel"] = ink >= 40  # a 1 px rim hollows a small stroke
        opts["bevel_px"] = 1
        base_gy = None  # the reference glyph's ink offset from the drawing origin
        glyph_gy, glyph_dy = {}, {}
        rows = []
        for i, ch in enumerate(chars):
            mask, gx, gy = glyph_mask(font, ch, ink)
            adv = int(round(font.getlength(ch)))
            if mask is None:  # the space: advance only
                rows.append((ch, None, gx, gy, 0, 0, adv))
                continue
            o = opts
            if mask.height < 9:  # a comma or a full stop: a 2 px outline would swallow the mark
                o = dict(
                    opts,
                    outline_px=1,
                    outline_blur=0.8,
                    emboss_k=0.20,
                    top=M.hex_rgb("#FFF4D2"),
                    mid=M.hex_rgb("#F2DFAE"),
                    bottom=M.hex_rgb("#D9B87C"),
                )
            img, dx, dy = M.compose_mask(mask, o)
            glyph_gy[ch] = gy
            glyph_dy[ch] = dy
            # where the ink sits relative to the drawing origin, and relative to the DIGITS' ink top
            ink_x = gx - dx
            ink_y = gy - dy
            if ch == "0":
                base_gy = gy
            rid = "Xgf%s%d" % (name.capitalize(), i)
            fn = "xgf_%s_%d.png" % (name, i)
            img.save(os.path.join(DRAW, fn))
            new_ids.append((rid, fn))
            rows.append((ch, rid, ink_x, ink_y, img.width, img.height, adv))
        # yoff = where to DRAW the image so the ink lands at the string's ink top:
        #   ink_y_offset_from_reference_glyph  minus  where the ink sits inside the image
        base = base_gy if base_gy is not None else 0
        fixed = []
        for ch, rid, x, y, w, h, adv in rows:
            g = glyph_gy.get(ch, base)
            dy = glyph_dy.get(ch, 0)
            fixed.append((ch, rid, x, (g - base) - dy, w, h, adv))
        mc_rows[name] = fixed
        print("%-6s ink %2d  %d glyphs" % (name, ink, len(rows)))

    # drawables.xml
    add = "\n".join(
        '    <bitmap id="%s" filename="%s"/>' % (r, f)
        for r, f in new_ids
        if 'id="%s"' % r not in existing
    )
    if add:
        existing = existing.replace("</drawables>", add + "\n  </drawables>")
        open(XML, "w", encoding="utf-8", newline="\n").write(existing)

    # XGlyphs.mc
    lines = [
        "// GENERATED by gen/make_xmas_glyphs.py - glyph bitmaps and metrics, one table per size.",
        "// yoff is measured from the DIGITS' ink top, so a string is drawn at its ink-top corner.",
        "module XGlyphs {",
    ]
    for name, rows in mc_rows.items():
        N = name.upper()
        lines.append("    const %s_GLYPH = {" % N)
        for ch, rid, x, y, w, h, adv in rows:
            if rid:
                lines.append("        %d => Rez.Drawables.%s," % (ord(ch), rid))
        lines.append("    };")
        lines.append("    // char => [xoff, yoff, advance]")
        lines.append("    const %s_METRIC = {" % N)
        for ch, rid, x, y, w, h, adv in rows:
            lines.append("        %d => [%d, %d, %d]," % (ord(ch), x, y, adv))
        lines.append("    };")
    lines.append("}")
    os.makedirs(os.path.dirname(MC), exist_ok=True)
    open(MC, "w", encoding="utf-8", newline="\n").write("\n".join(lines) + "\n")
    print("wrote", MC, "and", len(new_ids), "bitmaps")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
