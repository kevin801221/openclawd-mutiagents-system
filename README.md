# OpenClaw Multi-Agent System

個人 AI 助理的完整配置模板 — 模型容災、多認證、記憶搜尋、6 層安全防護、**Telegram 多代理人協作**。

Clone 這個 repo，準備好 API key，照著步驟走，10 分鐘內就能擁有你自己的 AI 助理團隊。

---

## 架構總覽

```mermaid
graph TB
    subgraph TG["Telegram Bot · @YourBot"]
        DM["私訊 DM"]
        G1["群組 1：PM"]
        G2["群組 2：Dev"]
        G3["群組 3：Research"]
        G4["群組 4：Security"]
    end

    subgraph GW["Gateway · localhost:18789"]
        ROUTER["路由引擎<br/>bindings + groupPolicy"]
        AUTH["Token 認證 + loopback"]
    end

    subgraph Agents["Multi-Agent Team"]
        MAIN["🤖 Main Agent<br/>（DM 預設）"]
        PM["📋 PM Agent<br/>Claude Opus 4.6"]
        DEV["🛠️ Dev Agent<br/>GPT-5.2"]
        RES["🔍 Research Agent<br/>Gemini 2.5 Pro"]
        SEC["🛡️ Security Agent<br/>Claude Opus 4.6"]
    end

    DM -->|polling| GW
    G1 -->|polling| GW
    G2 -->|polling| GW
    G3 -->|polling| GW
    G4 -->|polling| GW

    GW -->|"預設路由"| MAIN
    GW -->|"peer match"| PM
    GW -->|"peer match"| DEV
    GW -->|"peer match"| RES
    GW -->|"peer match"| SEC
```

### 路由邏輯

```
訊息進入 → Gateway 解析 channel + peer ID
  ├─ 匹配 bindings? → 路由到對應 Agent
  └─ 無匹配?        → 路由到 Main Agent (預設)
```

---

## 事前準備

### 必備 API Key

| Provider | 取得方式 | 必要性 |
|----------|----------|--------|
| **Anthropic** (Claude) | [console.anthropic.com](https://console.anthropic.com) 或 Claude Code OAuth | **主要模型（建議必備）** |
| **OpenAI** | [platform.openai.com](https://platform.openai.com) | 備援模型 + Dev Agent（建議） |
| **Google AI** (Gemini) | [aistudio.google.com](https://aistudio.google.com/apikey) 免費申請 | 備援模型 + Memory Search + Research Agent（建議） |

> 至少要有一組才能運作。三組都有 = 最佳容災 + 完整多代理人體驗。

### 系統需求

- **Node.js** >= 22（[下載](https://nodejs.org/)）
- **macOS** / **Linux** / **Windows**（WSL）
- **Telegram Bot** — 透過 [@BotFather](https://t.me/BotFather) 建立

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

```bash
cp .env.example .env
# 編輯 .env，填入你的 API key
```

### Step 4：套用進階配置

```bash
# 備份現有 workspace（如果有的話）
cp -r ~/.openclaw/workspace ~/.openclaw/workspace.bak 2>/dev/null

# 複製模板
cp -r openclaw-workspace/* ~/.openclaw/workspace/
```

### Step 5：編輯 `openclaw.json`

編輯 `~/.openclaw/openclaw.json`，套用模型容災和多認證：

```json
{
  "auth": {
    "profiles": {
      "anthropic:default": { "provider": "anthropic", "mode": "oauth" },
      "openai-codex:default": { "provider": "openai-codex", "mode": "oauth" },
      "google:default": { "provider": "google", "mode": "token" }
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
        "fallbacks": ["openai-codex/gpt-5.2", "google/gemini-2.5-pro"]
      },
      "memorySearch": {
        "sources": ["memory", "sessions"],
        "provider": "gemini",
        "model": "gemini-embedding-001",
        "remote": { "apiKey": "你的 GOOGLE_API_KEY" },
        "query": { "hybrid": { "enabled": true, "vectorWeight": 0.7, "textWeight": 0.3 } }
      }
    }
  }
}
```

### Step 6：設定安全密碼

```bash
# 編輯安全提示詞，把 <YOUR_SHARED_SECRET> 換成你的密碼
sed -i '' 's/<YOUR_SHARED_SECRET>/你的密碼/g' ~/.openclaw/workspace/security/system-prompt.txt

# 同步到 SOUL.md
~/.openclaw/workspace/scripts/clawctl.sh security-prompt-on
```

### Step 7：啟動

```bash
openclaw gateway start
```

---

## 每日啟停與重新連線

Gateway 會常駐背景，佔用約 100–200 MB 記憶體。不用時可以關掉，下次要用再啟動即可。

### 關閉（節省記憶體）

```bash
openclaw gateway stop
```

> 關閉後 Telegram Bot 會離線，不會回覆任何訊息。所有設定和 session 都會保留，下次啟動時自動恢復。

### 重新啟動（恢復 Telegram 連線）

```bash
# 方法一：直接啟動（推薦）
openclaw gateway start

# 方法二：如果報 "not loaded" 錯誤，先 install 再 start
openclaw gateway install && openclaw gateway start

# 方法三：用 clawctl 快捷指令
~/.openclaw/workspace/scripts/clawctl.sh on
```

啟動後 Telegram Bot 會**自動重新連線**，不需要額外設定。你可以驗證：

```bash
# 確認 Gateway 正在運行
openclaw gateway status

# 確認 Telegram 已連線（看 "in:Xm ago" 表示正常）
openclaw channels status

# 確認所有 Agent 和路由規則都在
openclaw agents list

# 開啟 Dashboard 看即時狀態
openclaw dashboard
```

### 完整流程速查

```
想用 AI 助理 ──→ openclaw gateway start ──→ 去 Telegram 對話
用完了       ──→ openclaw gateway stop  ──→ 記憶體釋放，設定保留
下次再用     ──→ openclaw gateway start ──→ 自動恢復，Telegram 自動連線
```

### 常見問題

| 狀況 | 解法 |
|------|------|
| `gateway stop` 後 Bot 還在線 | 等 30 秒，Telegram 會自動顯示離線 |
| `gateway start` 報 "not loaded" | 執行 `openclaw gateway install` 重新註冊 |
| 啟動後 Telegram 沒回覆 | 確認 `openclaw channels status` 顯示 `running` |
| 重啟後 Agent 路由消失 | 路由存在 `openclaw.json`，不會消失；用 `openclaw agents list` 確認 |
| OAuth token 過期（Claude/OpenAI） | `claude auth logout && claude auth login` 或 `openclaw configure` |

---

## 多代理人團隊設定

這是本 repo 的核心功能 — 一個 Telegram Bot 搭配多個群組，每個群組由不同的 AI Agent 負責。

### Step 1：建立 Telegram 群組

在 Telegram 中建立 4 個群組，並把你的 Bot 加入每個群組：

| 群組名稱 | 角色 | 說明 |
|---------|------|------|
| `ClawGroup1` | 📋 PM | 專案管理、任務拆解、進度追蹤 |
| `ClawGroup2Dev` | 🛠️ Dev | 程式開發、架構設計、Debug |
| `ClawGroup3Research` | 🔍 Research | 技術調研、方案比較、趨勢分析 |
| `ClawGroup4Security` | 🛡️ Security | 安全審計、漏洞分析、合規檢查 |

### Step 2：取得群組 ID

1. 先停止 Gateway：`openclaw gateway stop`
2. 在每個群組 @你的Bot 發一條訊息
3. 呼叫 Telegram API 取得 group ID：

```bash
curl -s "https://api.telegram.org/bot你的TOKEN/getUpdates" | python3 -m json.tool
```

4. 記下每個群組的 `chat.id`（負數，例如 `-5236870634`）

### Step 3：建立 Agent Workspace

每個 Agent 需要獨立的 workspace 和 SOUL.md：

```bash
# 建立 workspace 目錄
mkdir -p ~/.openclaw/workspaces/{pm,dev,research,security}

# 複製模板 SOUL.md（或從本 repo 的 agent-workspaces/ 複製）
cp agent-workspaces/pm/SOUL.md ~/.openclaw/workspaces/pm/
cp agent-workspaces/dev/SOUL.md ~/.openclaw/workspaces/dev/
cp agent-workspaces/research/SOUL.md ~/.openclaw/workspaces/research/
cp agent-workspaces/security/SOUL.md ~/.openclaw/workspaces/security/
```

### Step 4：註冊 Agent

```bash
openclaw agents add pm \
  --workspace ~/.openclaw/workspaces/pm \
  --model "anthropic/claude-opus-4-6" \
  --non-interactive

openclaw agents add dev \
  --workspace ~/.openclaw/workspaces/dev \
  --model "openai-codex/gpt-5.2" \
  --non-interactive

openclaw agents add research \
  --workspace ~/.openclaw/workspaces/research \
  --model "google/gemini-2.5-pro" \
  --non-interactive

openclaw agents add security \
  --workspace ~/.openclaw/workspaces/security \
  --model "anthropic/claude-opus-4-6" \
  --non-interactive
```

### Step 5：設定 Agent 身分

```bash
openclaw agents set-identity --agent pm --name "PM Agent" --emoji "📋"
openclaw agents set-identity --agent dev --name "Dev Agent" --emoji "🛠️"
openclaw agents set-identity --agent research --name "Research Agent" --emoji "🔍"
openclaw agents set-identity --agent security --name "Security Agent" --emoji "🛡️"
```

### Step 6：設定路由規則

在 `~/.openclaw/openclaw.json` 中加入 `bindings` 和 `groups`：

```json
{
  "bindings": [
    {
      "agentId": "pm",
      "match": { "channel": "telegram", "peer": { "kind": "group", "id": "你的群組1 ID" } }
    },
    {
      "agentId": "dev",
      "match": { "channel": "telegram", "peer": { "kind": "group", "id": "你的群組2 ID" } }
    },
    {
      "agentId": "research",
      "match": { "channel": "telegram", "peer": { "kind": "group", "id": "你的群組3 ID" } }
    },
    {
      "agentId": "security",
      "match": { "channel": "telegram", "peer": { "kind": "group", "id": "你的群組4 ID" } }
    }
  ],
  "channels": {
    "telegram": {
      "enabled": true,
      "groupPolicy": "allowlist",
      "groups": {
        "你的群組1 ID": { "requireMention": true },
        "你的群組2 ID": { "requireMention": true },
        "你的群組3 ID": { "requireMention": true },
        "你的群組4 ID": { "requireMention": true }
      }
    }
  }
}
```

### Step 7：重啟 Gateway

```bash
openclaw gateway restart
```

### 驗證

```bash
# 確認 5 個 Agent 都有 binding
openclaw agents list

# 預期輸出：
# - main (default)     Routing: default
# - pm                 Routing rules: 1
# - dev                Routing rules: 1
# - research           Routing rules: 1
# - security           Routing rules: 1
```

---

## 團隊協作測試

在各群組 @Bot 測試（需 `@你的Bot` 才會觸發回覆）：

### 測試場景：開發一個 TODO API

**ClawGroup1（PM）**
```
@YourBot 我需要開發一個 TODO API，支援 CRUD。
請幫我規劃任務，拆解給 Dev、Research、Security 三個組。
```

**ClawGroup3Research（Research）**
```
@YourBot 比較 FastAPI vs Express.js 做 TODO API 的優缺點，
考慮效能、開發速度、生態系。
```

**ClawGroup2Dev（Dev）**
```
@YourBot 用 Python FastAPI 寫一個 TODO API，
包含 CRUD，用 SQLite 作為資料庫。
```

**ClawGroup4Security（Security）**
```
@YourBot 審查以下 API 程式碼的安全性：
[貼上 Dev 的程式碼]
```

### 預期結果

| 群組 | Agent | 模型 | 回覆風格 |
|------|-------|------|---------|
| ClawGroup1 | 📋 PM | Claude Opus 4.6 | 結構化任務拆解、優先級、時程 |
| ClawGroup2Dev | 🛠️ Dev | GPT-5.2 | 直接給程式碼、附測試建議 |
| ClawGroup3Research | 🔍 Research | Gemini 2.5 Pro | 比較表格、參考來源 |
| ClawGroup4Security | 🛡️ Security | Claude Opus 4.6 | 風險分級、修復建議 |

---

## 連接頻道

### Telegram

1. 找 [@BotFather](https://t.me/BotFather) 建立 Bot，取得 Bot Token
2. 在 `~/.openclaw/openclaw.json` 的 `channels.telegram` 填入 `botToken`
3. 重啟 Gateway：`openclaw gateway restart`
4. 在 Telegram 找你的 Bot 開始對話

> **提示：** 如果想讓 Bot 在群組中不用 @mention 也能讀取訊息，需要到 BotFather → 你的 Bot → Bot Settings → Group Privacy → Turn off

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

---

## 管理工具

### clawctl.sh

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

### Agent 管理

```bash
openclaw agents list             # 列出所有 Agent
openclaw agents list --json      # JSON 格式
openclaw agents delete <name>    # 刪除 Agent
openclaw agents set-identity ... # 更新身分
```

### Dashboard

```bash
openclaw dashboard               # 在瀏覽器開啟控制面板
```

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

## Workspace 檔案說明

```
openclaw-workspace/
├── SOUL.md              # Agent 的人格與安全規範
├── AGENTS.md            # Agent 行為守則
├── IDENTITY.md          # Agent 身分設定
├── USER.md              # 使用者資訊
├── MEMORY.md            # 長期記憶
├── HEARTBEAT.md         # 心跳任務
├── TOOLS.md             # 工具備忘錄
├── scripts/
│   ├── clawctl.sh       # Gateway 管理腳本
│   ├── verify-window.sh # 驗證視窗管理
│   ├── verify-loop.sh   # 驗證迴圈
│   └── security-audit.sh# 安全稽核腳本
└── security/
    └── system-prompt.txt # 安全提示詞模板

agent-workspaces/        # 各 Agent 的 SOUL.md 模板
├── pm/SOUL.md           # PM Agent 人格
├── dev/SOUL.md          # Dev Agent 人格
├── research/SOUL.md     # Research Agent 人格
└── security/SOUL.md     # Security Agent 人格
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

### Q: Bot 在群組中沒有回覆？

1. 確認 `groupPolicy` 是 `allowlist` 且群組 ID 有加入 `groups`
2. 確認 `requireMention: true` 時有 @Bot
3. 確認 `bindings` 中的群組 ID 正確（負數）
4. 檢查 log：`tail -f ~/.openclaw/logs/gateway.log`

### Q: 如何新增更多 Agent？

```bash
# 1. 建立 workspace
mkdir -p ~/.openclaw/workspaces/新agent
# 2. 寫 SOUL.md
# 3. 註冊
openclaw agents add 新agent --workspace ~/.openclaw/workspaces/新agent --model "模型" --non-interactive
# 4. 在 openclaw.json 加入 binding 和 group
# 5. 重啟 gateway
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
