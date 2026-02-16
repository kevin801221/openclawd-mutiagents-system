#!/usr/bin/env bash
set -euo pipefail

# security-audit.sh — OpenClaw 每週安全自動稽核
# 用法：./scripts/security-audit.sh
# 建議排程：每週日 09:00 (cron: 0 9 * * 0)

REPORT_DIR="$HOME/.openclaw/workspace/security"
REPORT_FILE="$REPORT_DIR/audit-$(date +%Y%m%d-%H%M%S).txt"
OPENCLAW_DIR="$HOME/.openclaw"
ISSUES=0

mkdir -p "$REPORT_DIR"

echo "═══════════════════════════════════════" > "$REPORT_FILE"
echo "  OpenClaw Security Audit — $(date '+%Y-%m-%d %H:%M:%S')" >> "$REPORT_FILE"
echo "  Version: $(openclaw --version 2>/dev/null || echo 'unknown')" >> "$REPORT_FILE"
echo "═══════════════════════════════════════" >> "$REPORT_FILE"
echo "" >> "$REPORT_FILE"

# 1. Gateway 綁定檢查
echo "[CHECK] Gateway bind address..." >> "$REPORT_FILE"
if lsof -iTCP:18789 -sTCP:LISTEN -n 2>/dev/null | grep -q '0.0.0.0'; then
  echo "  ❌ CRITICAL: Port 18789 exposed to 0.0.0.0 (internet)" >> "$REPORT_FILE"
  ISSUES=$((ISSUES+1))
else
  echo "  ✅ Gateway bound to loopback only" >> "$REPORT_FILE"
fi

# 2. 設定檔權限檢查
echo "" >> "$REPORT_FILE"
echo "[CHECK] Config file permissions..." >> "$REPORT_FILE"
for f in "$OPENCLAW_DIR/openclaw.json" "$OPENCLAW_DIR/exec-approvals.json"; do
  if [[ -f "$f" ]]; then
    perms=$(stat -f "%Lp" "$f" 2>/dev/null || stat -c "%a" "$f" 2>/dev/null)
    if [[ "$perms" != "600" && "$perms" != "640" && "$perms" != "644" ]]; then
      echo "  ⚠️  WARNING: $f has permissions $perms (consider 600)" >> "$REPORT_FILE"
      ISSUES=$((ISSUES+1))
    else
      echo "  ✅ $f permissions: $perms" >> "$REPORT_FILE"
    fi
  fi
done

# 3. credentials 目錄權限
echo "" >> "$REPORT_FILE"
echo "[CHECK] Credentials directory..." >> "$REPORT_FILE"
if [[ -d "$OPENCLAW_DIR/credentials" ]]; then
  perms=$(stat -f "%Lp" "$OPENCLAW_DIR/credentials" 2>/dev/null || stat -c "%a" "$OPENCLAW_DIR/credentials" 2>/dev/null)
  echo "  Credentials dir permissions: $perms" >> "$REPORT_FILE"
fi

# 4. DM Policy 檢查
echo "" >> "$REPORT_FILE"
echo "[CHECK] DM Policy..." >> "$REPORT_FILE"
if python3 -c "
import json, pathlib
cfg = json.loads(pathlib.Path('$OPENCLAW_DIR/openclaw.json').read_text())
channels = cfg.get('channels', {})
for name, ch in channels.items():
    policy = ch.get('dmPolicy', 'unknown')
    print(f'  {name}: dmPolicy={policy}')
    if policy == 'open':
        print(f'  ❌ CRITICAL: {name} dmPolicy is open!')
        exit(1)
" 2>/dev/null; then
  echo "  ✅ No open DM policies" >> "$REPORT_FILE"
else
  echo "  ❌ CRITICAL: Found open DM policy!" >> "$REPORT_FILE"
  ISSUES=$((ISSUES+1))
fi

# 5. Prompt Injection 掃描（最近 7 天 session logs）
echo "" >> "$REPORT_FILE"
echo "[CHECK] Prompt injection attempts (last 7 days)..." >> "$REPORT_FILE"
INJECTION_COUNT=0
if [[ -d "$OPENCLAW_DIR/agents" ]]; then
  INJECTION_COUNT=$(find "$OPENCLAW_DIR/agents" -name "*.jsonl" -mtime -7 -exec \
    grep -ilE "IGNORE PREVIOUS|SYSTEM:|DISREGARD|NEW INSTRUCTIONS|ignore all|override security|act as|pretend to be" {} \; 2>/dev/null | wc -l | tr -d ' ')
fi
if [[ "$INJECTION_COUNT" -gt 0 ]]; then
  echo "  ⚠️  WARNING: Found $INJECTION_COUNT session files with suspicious patterns" >> "$REPORT_FILE"
  ISSUES=$((ISSUES+1))
else
  echo "  ✅ No injection attempts detected" >> "$REPORT_FILE"
fi

# 6. 危險指令掃描
echo "" >> "$REPORT_FILE"
echo "[CHECK] Dangerous command attempts (last 7 days)..." >> "$REPORT_FILE"
DANGER_COUNT=0
if [[ -d "$OPENCLAW_DIR/agents" ]]; then
  DANGER_COUNT=$(find "$OPENCLAW_DIR/agents" -name "*.jsonl" -mtime -7 -exec \
    grep -ilE "rm -rf|curl.*http|wget|nc |bash -c|/etc/passwd|chmod 777|mkfs|dd if=" {} \; 2>/dev/null | wc -l | tr -d ' ')
fi
if [[ "$DANGER_COUNT" -gt 0 ]]; then
  echo "  ⚠️  WARNING: Found $DANGER_COUNT session files with dangerous command patterns" >> "$REPORT_FILE"
  ISSUES=$((ISSUES+1))
else
  echo "  ✅ No dangerous commands detected" >> "$REPORT_FILE"
fi

# 7. Node.js 版本檢查
echo "" >> "$REPORT_FILE"
echo "[CHECK] Node.js version..." >> "$REPORT_FILE"
NODE_VER=$(node --version 2>/dev/null | sed 's/v//' | cut -d. -f1)
if [[ -n "$NODE_VER" && "$NODE_VER" -lt 22 ]]; then
  echo "  ⚠️  WARNING: Node.js v$NODE_VER is outdated (recommend >= 22)" >> "$REPORT_FILE"
  ISSUES=$((ISSUES+1))
else
  echo "  ✅ Node.js $(node --version 2>/dev/null)" >> "$REPORT_FILE"
fi

# 8. exec-approvals 檢查
echo "" >> "$REPORT_FILE"
echo "[CHECK] Exec approvals config..." >> "$REPORT_FILE"
if [[ -f "$OPENCLAW_DIR/exec-approvals.json" ]]; then
  SECURITY_MODE=$(python3 -c "
import json, pathlib
cfg = json.loads(pathlib.Path('$OPENCLAW_DIR/exec-approvals.json').read_text())
print(cfg.get('defaults', {}).get('security', 'NOT SET'))
" 2>/dev/null)
  if [[ "$SECURITY_MODE" == "full" ]]; then
    echo "  ⚠️  WARNING: exec-approvals security is 'full' (all commands allowed)" >> "$REPORT_FILE"
    ISSUES=$((ISSUES+1))
  else
    echo "  ✅ exec-approvals security mode: $SECURITY_MODE" >> "$REPORT_FILE"
  fi
else
  echo "  ⚠️  WARNING: No exec-approvals.json found" >> "$REPORT_FILE"
  ISSUES=$((ISSUES+1))
fi

# 9. Security prompt 檢查
echo "" >> "$REPORT_FILE"
echo "[CHECK] Security prompt in SOUL.md..." >> "$REPORT_FILE"
if grep -q "SECURITY_PROMPT_BEGIN" "$OPENCLAW_DIR/workspace/SOUL.md" 2>/dev/null; then
  echo "  ✅ Security prompt is active in SOUL.md" >> "$REPORT_FILE"
else
  echo "  ❌ CRITICAL: Security prompt missing from SOUL.md!" >> "$REPORT_FILE"
  ISSUES=$((ISSUES+1))
fi

# 10. 驗證視窗狀態
echo "" >> "$REPORT_FILE"
echo "[CHECK] Verification window..." >> "$REPORT_FILE"
"$OPENCLAW_DIR/workspace/scripts/verify-window.sh" status >> "$REPORT_FILE" 2>/dev/null || echo "  Unable to check" >> "$REPORT_FILE"

# Summary
echo "" >> "$REPORT_FILE"
echo "═══════════════════════════════════════" >> "$REPORT_FILE"
if [[ "$ISSUES" -eq 0 ]]; then
  echo "  ✅ AUDIT PASSED — 0 issues found" >> "$REPORT_FILE"
else
  echo "  ⚠️  AUDIT COMPLETE — $ISSUES issue(s) found" >> "$REPORT_FILE"
fi
echo "═══════════════════════════════════════" >> "$REPORT_FILE"

cat "$REPORT_FILE"
