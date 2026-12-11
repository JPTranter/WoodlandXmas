"""Send a message and/or images to the user's Telegram, using the Hermes bot credentials.

The token is read from the profile .env and is never printed.

    python tools/send_telegram.py --text "hi"
    python tools/send_telegram.py --photo a.png --photo b.png --caption-first "the sheets"
"""

import argparse
import json
import mimetypes
import os
import re
import sys
import urllib.request
import uuid

ENV = os.path.expanduser(r"~/AppData/Local/hermes/profiles/engineer/.env")
API = "https://api.telegram.org/bot%s/%s"


def creds():
    tok = chat = None
    if os.path.exists(ENV):
        for line in open(ENV, encoding="utf-8", errors="ignore"):
            m = re.match(r"\s*TELEGRAM_BOT_TOKEN\s*=\s*(.+)", line)
            if m:
                tok = m.group(1).strip().strip('"').strip("'")
            m = re.match(r"\s*TELEGRAM_ALLOWED_USERS\s*=\s*(.+)", line)
            if m:
                chat = m.group(1).strip().split(",")[0].strip()
    tok = tok or os.environ.get("TELEGRAM_BOT_TOKEN")
    chat = chat or os.environ.get("TELEGRAM_CHAT_ID")
    if not tok or not chat:
        raise SystemExit("no Telegram token/chat id found in %s" % ENV)
    return tok, chat


def call(tok, method, fields, files=None):
    boundary = "----hermes" + uuid.uuid4().hex
    body = b""
    for k, v in fields.items():
        body += ('--%s\r\nContent-Disposition: form-data; name="%s"\r\n\r\n%s\r\n'
                 % (boundary, k, v)).encode()
    for k, (fn, data) in (files or {}).items():
        ct = mimetypes.guess_type(fn)[0] or "application/octet-stream"
        body += ('--%s\r\nContent-Disposition: form-data; name="%s"; filename="%s"\r\n'
                 'Content-Type: %s\r\n\r\n' % (boundary, k, fn, ct)).encode()
        body += data + b"\r\n"
    body += ("--%s--\r\n" % boundary).encode()
    req = urllib.request.Request(API % (tok, method), data=body,
                                headers={"Content-Type":
                                         "multipart/form-data; boundary=%s" % boundary})
    with urllib.request.urlopen(req, timeout=180) as r:
        return json.load(r)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--text")
    ap.add_argument("--photo", action="append", default=[])
    ap.add_argument("--caption-first")
    a = ap.parse_args()
    tok, chat = creds()

    if a.text:
        res = call(tok, "sendMessage", {"chat_id": chat, "text": a.text,
                                        "disable_web_page_preview": "true"})
        print("message ok=%s" % res.get("ok"))

    for i, p in enumerate(a.photo):
        if not os.path.exists(p):
            print("MISSING %s" % p)
            continue
        cap = a.caption_first if (i == 0 and a.caption_first) else ""
        fields = {"chat_id": chat}
        if cap:
            fields["caption"] = cap
        res = call(tok, "sendPhoto", fields,
                   {"photo": (os.path.basename(p), open(p, "rb").read())})
        print("photo %s ok=%s" % (os.path.basename(p), res.get("ok")))


if __name__ == "__main__":
    main()
