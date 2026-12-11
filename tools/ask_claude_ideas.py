"""Ask Claude (or any OpenRouter model) for IDEAS when a problem is stuck.

Not a code review: the packet is a statement of the problem, what has already been tried and what the
evidence says, and the model returns a ranked set of cheap, concrete approaches with the check that
proves each one. Use it when the next step is unclear, not when the next step is known.

    python tools/ask_claude_ideas.py --problem out/stuck.md --n 5
    python tools/ask_claude_ideas.py --problem out/stuck.md --evidence out/_now.png --model anthropic/claude-opus-5.5

The key comes from ~/.hermes/.env (OPENROUTER_API_KEY) and is never printed.
"""

import argparse
import base64
import json
import os
import re
import sys
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

PROMPT = """You are helping an engineer who is STUCK. Do not review code and do not restate the problem.

THE PROBLEM, the attempts already made, and the evidence are below. Return:

1. **The most likely cause**, in one paragraph, naming the specific mechanism (not "it may vary").
2. **5 ranked approaches**, each: the idea in one sentence, the concrete change (file, function, or
   command), its cost (minutes / a rebuild / a hardware action), and THE CHECK that proves it worked.
   Order them by information gained per minute, not by elegance.
3. **What NOT to do next**, with the reason.
4. **The experiment that would settle it fastest**, phrased so its result is a number or a filename.

Rules: cite only what appears in the packet. If something essential is missing, list what and why it
matters instead of guessing. No praise, no filler, no code dumps.

=== PROBLEM AND ATTEMPTS ===
{problem}
"""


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


def image_part(path):
    ext = os.path.splitext(path)[1].lower()
    mime = {".png": "image/png", ".jpg": "image/jpeg", ".jpeg": "image/jpeg"}.get(ext)
    if not mime:
        return None
    with open(path, "rb") as f:
        b64 = base64.b64encode(f.read()).decode()
    return {"type": "image_url", "image_url": {"url": "data:%s;base64,%s" % (mime, b64)}}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument(
        "--problem", required=True, help="markdown/txt with the problem, attempts, evidence"
    )
    ap.add_argument("--evidence", nargs="*", default=[], help="images to attach (png/jpg)")
    ap.add_argument("--out", help="write the reply here")
    ap.add_argument("--model", default="anthropic/claude-opus-5.5")
    ap.add_argument("--max-tokens", type=int, default=16000)
    ap.add_argument("--effort", default="low")
    # accepted for compatibility with how the request is phrased ("give me five ideas"); the count is
    # fixed in the prompt. An unknown flag aborted the whole run once, so the spelling is tolerated.
    ap.add_argument("--n", type=int, default=5, help="accepted and ignored: the prompt asks for 5")
    a = ap.parse_args()

    problem = open(a.problem, encoding="utf-8", errors="replace").read()
    text = PROMPT.format(problem=problem)
    content = [{"type": "text", "text": text}]
    for e in a.evidence:
        p = image_part(e)
        if p is None:
            print("skipping non-image evidence:", e)
            continue
        content.append({"type": "text", "text": "evidence: %s" % os.path.basename(e)})
        content.append(p)

    body = {
        "model": a.model,
        "max_tokens": a.max_tokens,
        "reasoning": {"effort": a.effort},
        "messages": [{"role": "user", "content": content}],
    }
    req = urllib.request.Request(
        "https://openrouter.ai/api/v1/chat/completions",
        data=json.dumps(body).encode(),
        headers={
            "Authorization": "Bearer " + api_key(),
            "Content-Type": "application/json",
            "User-Agent": "hermes",
        },
        method="POST",
    )
    print("problem: %d chars, %d image(s) -> %s" % (len(problem), len(content) // 2, a.model))
    with urllib.request.urlopen(req, timeout=900) as r:
        payload = json.loads(r.read().decode())
    choice = payload["choices"][0]
    reply = (choice.get("message") or {}).get("content") or ""
    print("finish:", choice.get("finish_reason"), "| usage:", payload.get("usage"))
    if not reply:
        sys.exit("empty reply")
    if a.out:
        open(
            os.path.join(ROOT, a.out) if not os.path.isabs(a.out) else a.out, "w", encoding="utf-8"
        ).write(reply.rstrip() + "\n")
        print("wrote", a.out)
    else:
        print("\n" + reply)


if __name__ == "__main__":
    main()
