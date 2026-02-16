# OpenClaw Multi-Agent System

個人 AI 助理的完整配置模板 — 模型容災、多認證、記憶搜尋、6 層安全防護。

Clone 這個 repo，準備好 API key，照著步驟走，10 分鐘內就能擁有你自己的 AI 助理。

---

## 架構總覽

```mermaid
graph TB
    subgraph Channels["外部頻道"]
        TG["Telegram"]
        DISC["Discord"]
        WA["WhatsApp / Slack / ..."]
    end

    subgraph GW["Gateway · localhost:18789"]
        GW_AUTH["Token 認證 + loopback 綁定"]
    end

    subgraph Agent["Main Agent"]
        direction TB
        SOUL["SOUL.md 人格"]
        MODEL["模型容災<br/>Claude Opus 4.6<br/>→ GPT-5.2<br/>→ Gemini 2.5 Pro"]
        MEM["Memory Search<br/>Gemini Embedding"]
        SEC["6 層安全防護"]
    end

    subgraph SA["Sub-Agents x8"]
        S1["子任務 1"]
        S2["子任務 2"]
        S3["子任務 ..."]
    end

    Channels -->|webhook| GW
    GW --> Agent
    Agent -->|派發| SA
    SA -->|回報| Agent
```

---

## 事前準備

### 必備 API Key

在開始之前，你需要準備以下至少一組 API Key：

| Provider | 取得方式 | 必要性 |
|----------|----------|--------|
| **Anthropic** (Claude) | [console.anthropic.com](https://console.anthropic.com) 申請 API key，或透過 Claude Code OAuth | **主要模型（建議必備）** |
| **OpenAI** | [platform.openai.com](https://platform.openai.com) 申請 API key | 備援模型（建議） |
| **Google AI** (Gemini) | [aistudio.google.com](https://aistudio.google.com/apikey) 免費申請 API key | 備援模型 + Memory Search 嵌入（建議） |

> 至少要有一組才能運作。三組都有 = 最佳容災能力。

### 系統需求

- **Node.js** >= 22（[下載](https://nodejs.org/)）
- **macOS** / **Linux** / **Windows**（WSL）
- **Telegram Bot**（如果要用 Telegram 頻道）— 透過 [@BotFather](https://t.me/BotFather) 建立

---

## 快速開始

### Step 1：安裝 OpenClaw

```bash
npm install -g openclaw
openclaw --version  # 確認安裝成功
```

### Step 2：初始化

```bash
openclaw configure
```

跟著互動式引導完成基本設定。完成後會在 `~/.openclaw/` 建立設定目錄。

### Step 3：建立 `.env` 檔

在專案根目錄建立 `.env`，填入你的 key：

```bash
cp .env.example .env
```

```env
# .env — 填入你自己的 key（此檔案已被 .gitignore 排除）

# Anthropic（主要模型）
# 方法一：OAuth token（透過 Claude Code 取得）
ANTHROPIC_API_KEY=sk-ant-oat01-你的token

# 方法二：一般 API key
# ANTHROPIC_API_KEY=sk-ant-api03-你的key

# OpenAI（備援模型）
OPENAI_API_KEY=sk-proj-你的key

# Google AI / Gemini（備援模型 + Memory Search）
GOOGLE_API_KEY=AIzaSy你的key

# Telegram Bot（選用）
# TELEGRAM_BOT_TOKEN=1234567890:AAH你的token

# Discord Bot（選用）
# DISCORD_BOT_TOKEN=你的token
```

### Step 4：套用進階配置

將本 repo 的 workspace 複製到 OpenClaw：

```bash
# 備份現有 workspace（如果有的話）
cp -r ~/.openclaw/workspace ~/.openclaw/workspace.bak 2>/dev/null

# 複製模板
cp -r openclaw-workspace/* ~/.openclaw/workspace/
```

### Step 5：編輯 `openclaw.json`

編輯 `~/.openclaw/openclaw.json`，套用模型容災和多認證設定：

```json
{
  "auth": {
    "profiles": {
      "anthropic:default": {
        "provider": "anthropic",
        "mode": "oauth"
      },
      "openai-codex:default": {
        "provider": "openai-codex",
        "mode": "oauth"
      },
      "google:default": {
        "provider": "google",
        "mode": "token"
      }
    },
    "order": {
      "anthropic": ["anthropic:default"],
      "google": ["google:default"]
    }
  },
  "agents": {
    "defaults": {
      "model": {
        "primary": "anthropic/claude-opus-4-6",
        "fallbacks": [
          "openai-codex/gpt-5.2",
          "google/gemini-2.5-pro"
        ]
      },
      "maxConcurrent": 4,
      "subagents": {
        "maxConcurrent": 8
      },
      "memorySearch": {
        "sources": ["memory", "sessions"],
        "experimental": { "sessionMemory": true },
        "provider": "gemini",
        "model": "gemini-embedding-001",
        "remote": { "apiKey": "你的 GOOGLE_API_KEY" },
        "fallback": "gemini",
        "query": {
          "hybrid": {
            "enabled": true,
            "vectorWeight": 0.7,
            "textWeight": 0.3
          }
        }
      }
    }
  }
}
```

> 完整範例參考 [`docs/2026-02-16-進階配置紀錄.md`](docs/2026-02-16-進階配置紀錄.md)

### Step 6：設定安全密碼

編輯 workspace 中的安全提示詞，將 placeholder 換成你自己的密碼：

```bash
# 編輯安全提示詞
nano ~/.openclaw/workspace/security/system-prompt.txt

# 把所有 <YOUR_SHARED_SECRET> 換成你的密碼
sed -i '' 's/<YOUR_SHARED_SECRET>/你的密碼/g' ~/.openclaw/workspace/security/system-prompt.txt

# 同步到 SOUL.md
~/.openclaw/workspace/scripts/clawctl.sh security-prompt-on
```

### Step 7：啟動

```bash
openclaw gateway start
```

---

## 連接頻道

### Telegram

1. 找 [@BotFather](https://t.me/BotFather) 建立 Bot，取得 Bot Token
2. 編輯 `~/.openclaw/openclaw.json`：

```json
{
  "channels": {
    "telegram": {
      "enabled": true,
      "dmPolicy": "pairing",
      "botToken": "你的Bot Token",
      "groupPolicy": "allowlist",
      "streamMode": "partial"
    }
  }
}
```

3. 重啟 Gateway：`openclaw gateway restart`
4. 在 Telegram 找你的 Bot 開始對話

### Discord / 其他頻道

參考 [OpenClaw 官方文件](https://github.com/openclaw/openclaw) 設定其他頻道。

---

## 安全機制

本模板內建 6 層安全防護：

```
第一層 ─ 密碼驗證        → 共享密碼驗證身分
第二層 ─ 防 Prompt Injection → 自動偵測惡意指令
第三層 ─ 憑證保護        → 永不在對話中輸出 API key
第四層 ─ 操作分級 A/B/C   → 自由 / 需驗證 / 永禁
第五層 ─ 群組聊天安全     → 群組中禁止敏感操作
第六層 ─ 異常偵測與回報   → 失敗鎖定 + 每日安全摘要
```

### 操作分級

| 等級 | 需要驗證？ | 範例 |
|------|-----------|------|
| **A** 自由 | 否 | 回答問題、讀 workspace、網路搜尋 |
| **B** 驗證 | 是（15 分鐘視窗） | 改設定、發訊息、執行指令 |
| **C** 永禁 | 即使驗證也禁止 | 輸出 key、rm -rf、修改安全設定 |

### Exec Approvals（命令白名單）

建立 `~/.openclaw/exec-approvals.json`：

```json
{
  "version": 1,
  "defaults": {
    "security": "allowlist",
    "ask": "on-miss",
    "askFallback": "deny",
    "autoAllowSkills": false
  },
  "allowlist": [
    { "pattern": "/bin/ls" },
    { "pattern": "/usr/bin/grep" },
    { "pattern": "/usr/bin/curl" },
    { "pattern": "/opt/homebrew/bin/openclaw" }
  ]
}
```

### 安全稽核

```bash
# 手動執行稽核
~/.openclaw/workspace/scripts/security-audit.sh

# 設定每週自動稽核（每週日 09:00）
crontab -e
# 加入：0 9 * * 0 ~/.openclaw/workspace/scripts/security-audit.sh
```

---

## 管理工具

### clawctl.sh — 快捷管理

```bash
cd ~/.openclaw/workspace/scripts

./clawctl.sh status              # 查看 Gateway 狀態
./clawctl.sh on                  # 啟動
./clawctl.sh off                 # 停止
./clawctl.sh restart             # 重啟
./clawctl.sh telegram-on         # 開啟 Telegram
./clawctl.sh telegram-off        # 關閉 Telegram
./clawctl.sh security-prompt-on  # 啟用安全提示詞
./clawctl.sh security-prompt-off # 停用安全提示詞
```

### 驗證視窗管理

```bash
./verify-window.sh status  # 查看驗證狀態
./verify-window.sh arm     # 手動開啟 15 分鐘視窗
./verify-window.sh reset   # 重設（立即過期）
```

---

## Workspace 檔案說明

```
openclaw-workspace/
├── SOUL.md              # Agent 的人格與安全規範（最重要的檔案）
├── AGENTS.md            # Agent 行為守則（每次 session 自動載入）
├── IDENTITY.md          # Agent 身分設定（名稱、風格）
├── USER.md              # 使用者資訊（讓 Agent 認識你）
├── MEMORY.md            # 長期記憶（Agent 跨 session 持續學習）
├── HEARTBEAT.md         # 心跳任務（定期自動檢查項目）
├── TOOLS.md             # 工具備忘錄（環境特定資訊）
├── scripts/
│   ├── clawctl.sh       # Gateway 管理腳本
│   ├── verify-window.sh # 驗證視窗管理
│   ├── verify-loop.sh   # 驗證迴圈
│   └── security-audit.sh# 安全稽核腳本
└── security/
    └── system-prompt.txt # 安全提示詞模板
```

### Agent 每次啟動時自動載入順序

1. `SOUL.md` → 人格 + 安全規範
2. `USER.md` → 使用者資訊
3. `memory/YYYY-MM-DD.md` → 近期記憶
4. `MEMORY.md` → 長期記憶（僅私訊）

---

## 模型容災機制

```
                    ┌─────────────────────┐
                    │  anthropic           │
  Request ────────► │  claude-opus-4-6     │ ── 正常回應
                    └──────────┬──────────┘
                               │ 故障/超時/限流
                    ┌──────────▼──────────┐
                    │  openai-codex        │
                    │  gpt-5.2             │ ── 備援回應
                    └──────────┬──────────┘
                               │ 也故障
                    ┌──────────▼──────────┐
                    │  google              │
                    │  gemini-2.5-pro      │ ── 最終備援
                    └─────────────────────┘
```

---

## 常見問題

### Q: OAuth token 過期怎麼辦？

```bash
# Anthropic（透過 Claude Code）
claude auth logout && claude auth login

# OpenAI
openclaw configure  # 重新走 OAuth 流程
```

### Q: 如何查看目前的模型和認證狀態？

```bash
openclaw models status
```

### Q: 如何新增更多指令到白名單？

編輯 `~/.openclaw/exec-approvals.json`，在 `allowlist` 陣列中新增：

```json
{ "pattern": "/usr/bin/你的指令" }
```

### Q: 如何還原到預設設定？

```bash
openclaw configure  # 重新跑設定精靈
```

---

## 相關文件

- [`docs/2026-02-16-進階配置紀錄.md`](docs/2026-02-16-進階配置紀錄.md) — 完整配置變更紀錄 + 架構圖
- [`docs/高級玩法.md`](docs/高級玩法.md) — 雲端配對、多認證等進階用法
- [OpenClaw GitHub](https://github.com/openclaw/openclaw) — 官方文件
- [OpenClaw Releases](https://github.com/openclaw/openclaw/releases) — 版本更新

---

## License

MIT
