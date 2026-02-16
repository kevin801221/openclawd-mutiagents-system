#!/usr/bin/env bash
set -euo pipefail

# verify-window.sh — manage the 15-minute verification window used for sensitive actions.
#
# This is an OPERATIONAL guardrail (not a cryptographic control).
# The agent will:
# - ask you to type the shared password to verify identity
# - then treat sensitive actions as allowed for a limited time window (default 15m)
#
# This script lets you inspect/reset/arm that window on the machine.

STATE_FILE="${STATE_FILE:-$HOME/.openclaw/workspace/security/verified.json}"

cmd_status() {
  STATE_FILE="$STATE_FILE" python3 - <<'PY'
import os, json, time, pathlib
p = pathlib.Path(os.environ['STATE_FILE'])
obj = json.loads(p.read_text(encoding='utf-8'))
now = int(time.time()*1000)
vu = obj.get('verifiedUntil')
la = obj.get('lastVerifiedAt')
wm = obj.get('windowMinutes', 15)

def fmt(ms):
  if not ms: return None
  return time.strftime('%Y-%m-%d %H:%M:%S', time.localtime(ms/1000))

print('state_file:', str(p))
print('window_minutes:', wm)
print('last_verified_at:', fmt(la))
print('verified_until:', fmt(vu))
if vu and vu > now:
  print('status: VERIFIED (%ds remaining)' % int((vu-now)/1000))
else:
  print('status: NOT VERIFIED')
PY
}

cmd_reset() {
  STATE_FILE="$STATE_FILE" python3 - <<'PY'
import os, json, pathlib
p = pathlib.Path(os.environ['STATE_FILE'])
obj = json.loads(p.read_text(encoding='utf-8'))
obj['lastVerifiedAt'] = None
obj['verifiedUntil'] = None
p.write_text(json.dumps(obj, ensure_ascii=False, indent=2)+"\n", encoding='utf-8')
print('reset ok')
PY
}

cmd_arm() {
  STATE_FILE="$STATE_FILE" python3 - <<'PY'
import os, json, time, pathlib
p = pathlib.Path(os.environ['STATE_FILE'])
obj = json.loads(p.read_text(encoding='utf-8'))
now = int(time.time()*1000)
wm = int(obj.get('windowMinutes', 15))
obj['lastVerifiedAt']= now
obj['verifiedUntil']= now + wm*60*1000
p.write_text(json.dumps(obj, ensure_ascii=False, indent=2)+"\n", encoding='utf-8')
print('armed ok; windowMinutes=', wm)
PY
}

case "${1:-}" in
  status) cmd_status ;;
  arm) cmd_arm ;;
  reset) cmd_reset ;;
  *)
    echo "Usage: $0 status | arm | reset" >&2
    exit 2
    ;;
esac
