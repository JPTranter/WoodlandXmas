"""Ask Nano Banana 3 for a seasonal re-dress of the CURRENT plate, keeping the readout geometry.

The plate carries no readouts: the numbers, units and marks are drawn as glyph bitmaps on top of it, at
positions fixed by XLayout. So a seasonal plate is only usable if every ornament and every clear field stays
where it is - the prompt says so, and the reference image is the plate itself, not the finished face.

    python tools/nb3_seasons.py                    # spring, autumn, winter
    python tools/nb3_seasons.py --only christmas newyear easter   # the dated plates
    python tools/nb3_seasons.py --only spring
    python tools/nb3_seasons.py --no-generate      # re-process the masters already in out/seasons

Writes out/seasons/<season>_master.png (the model's canvas) and docs/plates/<season>_320x360.png (+ a 2x
preview), which is the size Connect IQ draws at.
"""

import argparse
import base64
import json
import os
import re
import sys
import urllib.error
import urllib.request

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MODEL = "google/gemini-nano-banana-3"
PLATE = os.path.join(ROOT, "docs", "layers", "plate_1x.png")
OUT = os.path.join(ROOT, "out", "seasons")
PLATES = os.path.join(ROOT, "docs", "plates")
PANEL = (320, 360)

PREAMBLE = """The attached image is the FINISHED carved-wood plate of a watch face, in its summer state, at the
size it is drawn. Repaint ONLY its seasonal dressing and keep everything else identical:

- keep the border, the scrollwork, the recessed field shapes and the position, scale and count of every
  ornament exactly as they are;
- keep the three clear zones in the middle empty - that is where the watch prints its numbers;
- keep the same light direction, the same mid-brown wood value and the same carved highlights, so a cream
  or gold numeral still reads on it;
- do NOT add, remove, move or resize any ornament, and do not add a border outside the existing one;
- NO text, NO numbers, NO letters, NO reading icons (no heart, no sun with an arrow, no thermometer, no
  battery outline, no envelope), NO gauge, NO capsules, NO extra metal fittings, no drop shadow outside
  the plate;
- opaque, filling the canvas EDGE TO EDGE: there is no margin, no frame, no mat, no background and no
  vignette around the outside - the outermost pixels are wood, and the rounded corner wedges are wood too;
- the whole canvas, the same aspect as the attachment.

SEASON DRESSING: """

SEASONS = {
    "spring": """early spring. Fresh pale-green moss and unfurling fern replace the pine, blossom sprigs
(small white and soft-pink five-petal flowers) sit where the cones were, a few tiny green buds on the
twigs, and the recesses hold fresh leaf litter. Warm, low morning light; keep the wood grain visible.""",
    "autumn": """late autumn. The sprays carry turning leaves in amber, rust and ochre, two or three small
acorns sit in the recesses, a scatter of fallen leaves lies in the field shapes, and thin bare twigs
replace the pine needles. Low golden afternoon light; keep the wood grain visible.""",
    "winter": """snowy winter. A settled layer of snow on the top edges of the sprays, the border and the
scrollwork, frost filigree in the recesses, a few small snowflakes, and pale cool light. Everything still
reads as the same carving under the snow; keep the wood grain visible in the unswept areas.""",
}


# Plates that belong to a DATE rather than a season. Same pipeline, same gate: these are also re-dresses of
# the one carving, so XLayout's measured rows still apply.
EVENTS = {
    "christmas": """Christmas week. Deep settled snow on the sprays and the border, holly with bright red
berries, two or three pine cones, and small red ribbon loops tucked into the recesses; a warm candlelit tone
in the wood so the plate reads festive rather than merely cold. Everything still reads as the same carving.""",
    "newyear": """New Year's Eve. A thin frost over the carving, a scatter of small gold star sparks and a few
fine gold ribbons in the recesses, midnight-blue shadow in the deepest cuts, and a warm highlight on the top
edges of the border. NO holly, NO red berries, NO pine cones and NO snow-laden pine - the evergreen garland
becomes slim gold ribbon and bare frosted sprigs, so the plate cannot be mistaken for the Christmas one.
Restrained - sparks, not fireworks.""",
    "easter": """Easter. Fresh spring light: pale-green moss, unfurling fern and blossom sprigs where the pine
was, and three small painted eggs (one cream, one soft pink, one pale blue) tucked into the recessed fields.
Warm morning light; the wood grain stays visible and the field shapes stay clear.""",
    # Southern-hemisphere Christmas and New Year fall in high summer. No snow, no holly, no pine: the same
    # carving dressed for a hot, bright December.
    "christmas_south": """Christmas in high summer. Warm bleached wood and strong midday light. The evergreen
garland becomes eucalyptus and fern sprigs with a scatter of red flowering-gum blossoms and two small white
blossoms, sun-warmed and slightly dusty. NO snow, NO frost, NO holly, NO pine cones, NO red ribbon bows and NO
candlelight - this must read as a hot December, not a cold one. The carved field shapes stay exactly as they
are and stay clear.""",
    "newyear_south": """New Year's Eve in high summer. Warm amber and late-golden evening light on the carving,
a scatter of small gold star sparks and two fine gold ribbons in the recesses, and one small white blossom
tucked into a corner. EVERY green garland is REMOVED: no holly, no pine, no pine cones, no evergreen branches,
no green foliage of any kind - the sprays are replaced by thin gold ribbon, bare dry grass stems and the carved
wood itself. NO frost, NO snow, NO midnight-blue shadow. The plate must read warm, dry and gold, never green.
The carved field shapes stay exactly as they are and stay clear.""",
}


def api_key():
    key = os.environ.get("OPENROUTER_API_KEY")
    if not key:
        for line in open(os.path.expanduser("~/.hermes/.env"), encoding="utf-8", errors="ignore"):
            m = re.match(r"\s*OPENROUTER_API_KEY\s*=\s*(.+?)\s*$", line)
            if m:
                key = m.group(1).strip().strip('"').strip("'")
                break
    if not key:
        sys.exit("no OPENROUTER_API_KEY")
    return key


def post(body, timeout=900):
    req = urllib.request.Request(
        "https://openrouter.ai/api/v1/images",
        data=json.dumps(body).encode(),
        headers={
            "Authorization": "Bearer " + api_key(),
            "Content-Type": "application/json",
            "User-Agent": "hermes",
        },
        method="POST",
    )
    try:
        with urllib.request.urlopen(req, timeout=timeout) as r:
            return r.status, json.loads(r.read().decode())
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode()[:600]


def reference():
    """The plate upscaled, so the model repaints on a big canvas instead of inventing from 320 px."""
    os.makedirs(OUT, exist_ok=True)
    # The plate has TRANSPARENT rounded corners. Flattening them to black makes the model read the plate as an
    # object on a backdrop and paint a light margin around it - which then ships as a pale rim on the wrist.
    # Composite onto the plate's own wood tone instead, so the reference is an edge-to-edge surface.
    src = Image.open(PLATE).convert("RGBA")
    rgb = Image.open(PLATE).convert("RGB")
    flat = Image.new("RGB", src.size, wood_tone(rgb))
    flat.paste(src, (0, 0), src)
    im = flat.resize((PANEL[0] * 6, PANEL[1] * 6), Image.LANCZOS)
    p = os.path.join(OUT, "_ref.png")
    im.save(p)
    return {
        "type": "image_url",
        "image_url": {
            "url": "data:image/png;base64," + base64.b64encode(open(p, "rb").read()).decode()
        },
    }


def save(payload, season):
    d = (payload.get("data") or [{}])[0]
    raw = base64.b64decode(d["b64_json"]) if d.get("b64_json") else b""
    if not raw and d.get("url"):
        with urllib.request.urlopen(d["url"], timeout=180) as r:
            raw = r.read()
    if not raw:
        return None
    ext = "png" if raw[:8] == b"\x89PNG\r\n\x1a\n" else "jpg"
    p = os.path.join(OUT, "%s_master.%s" % (season, ext))
    open(p, "wb").write(raw)
    return p


def wood_tone(rgb):
    """The plate's own wood colour: the median of the interior, away from the carved frame."""
    import numpy as np

    a = np.array(rgb).astype(int)
    h, w, _ = a.shape
    return tuple(
        int(v)
        for v in np.median(a[h // 4 : 3 * h // 4, w // 4 : 3 * w // 4].reshape(-1, 3), axis=0)
    )


def plate_alpha():
    """The shipped plate's own silhouette, alpha included.

    The face draws its plate at 0,0 over a black clear, and the plate's rounded corners are TRANSPARENT. A
    seasonal render comes back opaque, so snow/leaves spill into those wedges and would ship as a pale rim on
    the wrist. Copying the reference alpha restores the exact silhouette the face was measured against.
    """
    return Image.open(PLATE).convert("RGBA").resize(PANEL, Image.LANCZOS).getchannel("A")


def gate(img):
    """Prove the silhouette is the shipped one, and that the render is not blown out."""
    import numpy as np

    a = np.array(img.convert("RGBA")).astype(int)
    ref = np.array(plate_alpha())
    same = int((a[..., 3] != ref).sum())
    opaque = a[..., 3] > 250
    wood = tuple(int(v) for v in np.median(a[..., :3][opaque].reshape(-1, 3), axis=0))
    blown = float((a[..., :3].mean(2)[opaque] > 238).mean())
    ok = same == 0 and blown < 0.05
    return ok, "alpha diffs %d, wood %s, blown %.1f%%" % (same, wood, 100 * blown)


def process(season, master):
    """Master -> the RGBA plate the face ships (reference silhouette), plus a 2x preview on black."""
    os.makedirs(PLATES, exist_ok=True)
    im = Image.open(master).convert("RGB")
    w, h = im.size
    want = PANEL[0] / float(PANEL[1])
    if abs(w / float(h) - want) / want > 0.02:
        if w / float(h) > want:
            nw = int(round(h * want))
            im = im.crop(((w - nw) // 2, 0, (w - nw) // 2 + nw, h))
        else:
            nh = int(round(w / want))
            im = im.crop((0, (h - nh) // 2, w, (h - nh) // 2 + nh))
    small = im.resize(PANEL, Image.LANCZOS)
    small.putalpha(plate_alpha())
    ok, msg = gate(small)
    print(
        "%-7s %-18s gate %-4s %s" % (season, os.path.basename(master), "OK" if ok else "FAIL", msg)
    )
    if not ok:
        return None
    p = os.path.join(PLATES, "%s_320x360.png" % season)
    small.save(p)
    # preview the way the watch shows it: on black, at 2x
    prev = Image.new("RGB", (PANEL[0] * 2, PANEL[1] * 2), (0, 0, 0))
    prev.paste(
        small.resize((PANEL[0] * 2, PANEL[1] * 2), Image.LANCZOS),
        (0, 0),
        small.resize((PANEL[0] * 2, PANEL[1] * 2), Image.LANCZOS),
    )
    prev.save(os.path.join(OUT, "%s_2x.png" % season))
    print("        -> %s" % p)
    return p


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", nargs="+", choices=sorted(list(SEASONS) + list(EVENTS)))
    ap.add_argument("--no-generate", action="store_true")
    ap.add_argument("--resolution", default="2K")
    a = ap.parse_args()
    table = dict(SEASONS)
    table.update(EVENTS)
    names = a.only or list(table)

    ref = None
    for season in names:
        master = None
        for ext in ("png", "jpg"):
            p = os.path.join(OUT, "%s_master.%s" % (season, ext))
            if a.no_generate and os.path.exists(p):
                master = p
        if master is None:
            if a.no_generate:
                print("%-7s no master in out/seasons" % season)
                continue
            if ref is None:
                ref = reference()
            status, payload = post(
                {
                    "model": MODEL,
                    "prompt": PREAMBLE + table[season],
                    "resolution": a.resolution,
                    "input_references": [ref],
                }
            )
            print(
                "%-7s HTTP %s cost %s"
                % (
                    season,
                    status,
                    (payload.get("usage") or {}).get("cost") if isinstance(payload, dict) else "-",
                )
            )
            if not (isinstance(payload, dict) and payload.get("data")):
                print("        reply:", str(payload)[:400])
                continue
            master = save(payload, season)
            if master is None:
                print("        no image bytes in the reply")
                continue
        process(season, master)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
