"""Ask models that did NOT make the render to compare my type against the design's layer.

    python gen/ask_review.py --img out/text_compare.png --models anthropic/claude-opus-5.5 google/gemini-3.1-pro-preview

The reply is a claim list, not evidence: every element claim is checked against gen/simulate_text_layer.py's
own measured table before it is relayed.
"""

import argparse
import base64
import json
import os
import re
import sys
import urllib.error
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ENDPOINT = "https://openrouter.ai/api/v1/chat/completions"

PROMPT = """This image holds THREE panels of the same watch face, left to right, each a 320 x 360 panel at 3x:

PANEL 1 - the reference: typography drawn by an image model for the design.
PANEL 2 - a reproduction: the same strings set in a real font (Urbanist Medium), placed at the reference's
          own positions and heights, with a gradient, bevel and shadow added.
PANEL 3 - an overlay: PANEL 1 tinted cyan, PANEL 2 tinted red, both at the same positions. Where they
          coincide the result is neutral grey; where the reference alone has ink it is cyan; where the
          reproduction alone has ink it is red.

Compare PANEL 2 against PANEL 1 element by element. The elements are:
clock digits, the clock colon, Wed, 31, 140, bpm, 45,678, 99.9, km, 21, .0, the degree-C unit, 06:12,
18:47, 80%.

For EACH element report, in this exact form:
ELEMENT: <name>
SIZE: same | mine larger | mine smaller (say roughly by how much, in panel px)
POSITION: same | mine shifted (left/right/up/down) by roughly N panel px
LOOK: what still differs in the rendering (weight, bevel, gradient, shadow, letterform)

Then finish with:
VERDICT: is the reproduction faithful enough to stand in for the reference at 1:1 on a 320 x 360 screen?
WORST: the three largest mismatches, ranked.
FALSE-CLAIM-RISK: anything you are unsure about, rather than guessing."""


def api_key():
    key = os.environ.get("OPENROUTER_API_KEY")
    if not key:
        for line in open(os.path.expanduser("~/.hermes/.env"), encoding="utf-8", errors="ignore"):
            m = re.match(r"\s*OPENROUTER_API_KEY\s*=\s*(.+?)\s*$", line)
            if m:
                key = m.group(1).strip().strip('"').strip("'")
                break
    return key


def ask(model, img_path, prompt):
    b64 = base64.b64encode(open(img_path, "rb").read()).decode()
    body = {
        "model": model,
        "max_tokens": 4000,
        "messages": [
            {
                "role": "user",
                "content": [
                    {"type": "text", "text": prompt},
                    {"type": "image_url", "image_url": {"url": "data:image/png;base64," + b64}},
                ],
            }
        ],
    }
    req = urllib.request.Request(
        ENDPOINT,
        data=json.dumps(body).encode(),
        headers={
            "Authorization": "Bearer " + api_key(),
            "Content-Type": "application/json",
            "User-Agent": "hermes",
        },
        method="POST",
    )
    try:
        with urllib.request.urlopen(req, timeout=420) as r:
            payload = json.loads(r.read().decode())
    except urllib.error.HTTPError as e:
        return "HTTP %s: %s" % (e.code, e.read().decode()[:400])
    msg = payload["choices"][0]["message"]
    t = msg.get("content")
    if isinstance(t, list):
        t = "".join(p.get("text", "") for p in t if isinstance(p, dict))
    return t


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--img", required=True)
    ap.add_argument(
        "--models",
        nargs="+",
        default=["anthropic/claude-opus-5.5", "google/gemini-3.1-pro-preview"],
    )
    ap.add_argument("--out", default=None)
    a = ap.parse_args()
    text = ""
    for m in a.models:
        print("\n" + "=" * 78 + "\n" + m + "\n" + "=" * 78)
        r = ask(m, a.img, PROMPT)
        print(r)
        text += "\n\n## %s\n\n%s" % (m, r)
    if a.out:
        open(a.out, "w", encoding="utf-8").write(text)
        print("\nsaved ->", a.out)
    return 0


if __name__ == "__main__":
    sys.exit(main())
