"""Ask Claude for a SEVERITY-LABELLED review of named files.

Different from `ask_claude_ideas.py`: that one is a STUCK packet for a known failure and returns ranked
approaches. This one sends file contents plus a question and returns findings, each with a severity, the
line that proves it, the concrete fix and the check that proves the fix.

    python tools/ask_claude_review.py --question "review the i18n path" \
        --files ciq/source/XData.mc ciq/source/XmasView.mc ciq/manifest.xml \
        --out out/review-i18n.md

The key comes from ~/.hermes/.env (OPENROUTER_API_KEY) and is never printed.
"""

import argparse
import json
import os
import re
import sys
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

PROMPT = """You are reviewing code for an engineer. Answer the QUESTION below against the FILES provided.

Return:

1. **Findings**, one per defect, most severe first. Each finding gets:
   - a severity label: `BLOCKER` (wrong on a user's wrist), `MAJOR` (wrong for a whole class of user),
     `MINOR` (wrong but survivable), `NIT` (wording);
   - one sentence naming the mechanism;
   - the exact evidence: file, function, and the line or constant that proves it;
   - the concrete fix, as Monkey C or a file to add - not "consider handling this";
   - the CHECK that proves the fix, phrased so its result is a value, a file or a command output.
2. **Implementation order**: the findings in the order that leaves the repo consistent after each one.
3. **What you could not judge** from the packet, and the specific input that would settle it.

Rules: cite only what is in the packet - never invent an API or a device behaviour; if a fix needs an API
you cannot confirm exists, say which document would confirm it. No praise, no restating the question, no
code dumps beyond the fix itself.

=== QUESTION ===
{question}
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


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--question", required=True)
    ap.add_argument("--files", nargs="+", required=True)
    ap.add_argument("--out")
    ap.add_argument("--model", default="anthropic/claude-opus-5.5")
    ap.add_argument("--max-tokens", type=int, default=16000)
    a = ap.parse_args()

    parts = [
        PROMPT.format(
            question=(
                open(a.question, encoding="utf-8", errors="replace").read()
                if os.path.exists(a.question)
                else a.question
            )
        )
    ]
    total = 0
    for f in a.files:
        p = f if os.path.isabs(f) else os.path.join(ROOT, f)
        text = open(p, encoding="utf-8", errors="replace").read()
        total += len(text)
        parts.append("=== FILE %s (%d chars) ===\n%s" % (f.replace("\\", "/"), len(text), text))

    body = {
        "model": a.model,
        "max_tokens": a.max_tokens,
        "messages": [{"role": "user", "content": "\n\n".join(parts)}],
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
    print("%d file(s), %d chars -> %s" % (len(a.files), total, a.model))
    with urllib.request.urlopen(req, timeout=900) as r:
        payload = json.loads(r.read().decode())
    choice = payload["choices"][0]
    reply = (choice.get("message") or {}).get("content") or ""
    print("finish:", choice.get("finish_reason"), "| usage:", payload.get("usage"))
    if not reply:
        sys.exit("empty reply")
    if a.out:
        out = a.out if os.path.isabs(a.out) else os.path.join(ROOT, a.out)
        os.makedirs(os.path.dirname(out), exist_ok=True)
        open(out, "w", encoding="utf-8").write(reply.rstrip() + "\n")
        print("wrote", out)
    else:
        print("\n" + reply)


if __name__ == "__main__":
    main()
