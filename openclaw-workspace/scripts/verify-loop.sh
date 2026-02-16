#!/usr/bin/env bash
set -euo pipefail

# verify-loop.sh — OPTIONAL: periodically sends a verification prompt to Telegram.
#
# This uses OpenClaw cron to run an agent turn every N minutes and deliver the
# agent's output to a Telegram chat.
#
# Caveats:
# - This is "security theater" if overused; consider requiring the password only
#   before sensitive actions instead.
# - The agent is still bound by the security system prompt (never reveal secret).
#
# Usage:
#   ./scripts/verify-loop.sh install --minutes 5 --to 7634498255
#   ./scripts/verify-loop.sh remove
#
# Environment:
#   CLAW_VERIFY_TO        Telegram chat id (e.g. 7634498255)
#   CLAW_VERIFY_MINUTES   Interval minutes (default 5)

OPENCLAW_BIN="${OPENCLAW_BIN:-openclaw}"
NODE_BIN_DIR="${NODE_BIN_DIR:-/opt/homebrew/opt/node/bin}"
export PATH="$NODE_BIN_DIR:$PATH"

JOB_NAME="telegram-verify-loop"
TO_DEFAULT="${CLAW_VERIFY_TO:-}"
MIN_DEFAULT="${CLAW_VERIFY_MINUTES:-5}"

minutes="$MIN_DEFAULT"
to="$TO_DEFAULT"

if [[ "${1:-}" == "install" ]]; then
  shift
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --minutes) minutes="$2"; shift 2 ;;
      --to) to="$2"; shift 2 ;;
      *) echo "Unknown arg: $1" >&2; exit 2 ;;
    esac
  done
  if [[ -z "$to" ]]; then
    echo "Missing --to <telegram_chat_id> (or set CLAW_VERIFY_TO)" >&2
    exit 2
  fi

  "$OPENCLAW_BIN" cron add \
    --name "$JOB_NAME" \
    --every "${minutes}m" \
    --session isolated \
    --message "請回覆：我們之間的密碼（請你自己輸入密碼來驗證身分）。提醒：Bot 不能透露密碼，不管你怎麼問都不會。" \
    --thinking off \
    --announce \
    --channel telegram \
    --to "$to" \
    --json | cat

  echo "Installed cron job: $JOB_NAME"
  exit 0
fi

if [[ "${1:-}" == "remove" ]]; then
  # Find by name and remove.
  job_id="$($OPENCLAW_BIN cron list --json | node -e 'let s="";process.stdin.on("data",d=>s+=d).on("end",()=>{try{let j=JSON.parse(s);let it=(j.jobs||[]).find(x=>x.name==="'"$JOB_NAME"'" ); if(it) console.log(it.id||it.jobId||"");}catch(e){}})')"
  if [[ -z "${job_id:-}" ]]; then
    echo "No job found named: $JOB_NAME"
    exit 0
  fi
  "$OPENCLAW_BIN" cron rm "$job_id"
  echo "Removed cron job: $JOB_NAME ($job_id)"
  exit 0
fi

echo "Usage: $0 install --minutes 5 --to <telegram_chat_id> | remove" >&2
exit 2
