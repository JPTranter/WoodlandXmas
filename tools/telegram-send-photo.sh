#!/bin/bash
# telegram-send-photo.sh <image path> [caption] - send a photo via the Hermes Home Agent bot.
# Uses the same credential file as telegram-send.sh. Prints only the API verdict, never the token.
set -u
LOG=/home/hermes/.hermes/logs/telegram.log
mkdir -p /home/hermes/.hermes/logs
[ -r /home/hermes/.hermes/.telegram-creds ] && . /home/hermes/.hermes/.telegram-creds
TOKEN=${TELEGRAM_BOT_TOKEN:-}
CHAT=${TELEGRAM_CHAT_ID:-}
IMG=${1:-}
CAP=${2:-}
[ -n "$TOKEN" ] || { echo "ERROR: no token"; exit 1; }
[ -n "$CHAT" ] || { echo "ERROR: no chat id"; exit 1; }
[ -r "$IMG" ] || { echo "ERROR: image not readable: $IMG"; exit 1; }
case "$CAP" in
    "[HomeLab] "*) ;;
    *) CAP="[HomeLab] ${CAP}" ;;
esac

resp=$(curl -s -X POST "https://api.telegram.org/bot${TOKEN}/sendPhoto" \
    -F "chat_id=${CHAT}" \
    -F "photo=@${IMG}" \
    -F "caption=${CAP}" \
    -F "disable_notification=false")

case "$resp" in
    *'"ok":true'*)
        echo "$(date -Is) OK PHOTO ${resp:0:160}" >> "$LOG"
        echo "OK: delivered"; exit 0 ;;
    *)
        echo "$(date -Is) FAIL PHOTO ${resp:0:300}" >> "$LOG"
        echo "FAIL: ${resp:0:300}"; exit 1 ;;
esac
