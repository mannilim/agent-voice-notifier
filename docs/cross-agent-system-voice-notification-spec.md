# Cross-Agent Agent Voice Notifier Notification Skill

## 1. 目標

建立一套可同時供以下 AI Coding Agent 使用的語音通知 Skill：

- OpenAI Codex
- Claude Code
- Gemini CLI

主要用途不是朗讀 Agent 回應，而是作為 **事件式語音通知（event-driven voice notification）**。

正常工作期間必須保持靜默，只有 Agent：

1. **需要使用者介入才能繼續**
2. **任務完成**
3. **任務因無法自行排除的錯誤而終止**

時，才透過作業系統原生 TTS 播放簡短摘要。

---

## 2. 核心原則

### 2.1 Silent by default during execution

以下狀況禁止播放語音：

- 分析問題
- Reasoning
- 搜尋程式碼
- 修改檔案
- 執行 command
- Tool call
- Build
- Test
- Deployment 過程
- 等待 command 完成
- 等待 network response
- 等待 build
- 一般 progress update
- Intermediate result
- Retry
- Agent 可以自行處理的錯誤

不得將「正在等待外部 command/tool 完成」誤判成「等待使用者」。

---

## 3. 允許語音通知的事件

只定義三種 terminal / blocking event。

### `attention`

Agent 無法繼續，必須取得使用者輸入、確認或人工操作。

例如：

- 要求使用者選擇方案
- 需要 approval
- 缺少必要參數
- 需要 credentials，但 Agent 無法自行取得
- 需要使用者執行實體操作
- destructive action 前必須取得確認
- 存在無法合理自行決定的重大歧義

範例語音：

> 需要你的操作。請選擇要部署到測試環境或正式環境。

---

### `complete`

使用者要求的工作已完成。

例如：

- 程式修改完成
- Build 成功
- Tests 通過
- Deployment 完成
- 文件生成完成
- 使用者要求的分析已完成

範例：

> 任務已完成。程式已修改，建置成功，所有測試均已通過。

---

### `failed`

任務已進入 terminal failure，而且 Agent 無法合理自行恢復。

例如：

- 多次合理 retry 後仍失敗
- 必要 dependency 無法取得
- 環境本身存在阻斷問題
- 權限不足且無法自行取得
- 任務在目前條件下無法完成

範例：

> 任務未能完成。部署環境拒絕存取，目前需要人工檢查權限設定。

可以自行 retry、fallback 或修正的錯誤不得立即觸發 `failed`。

---

# 4. 語音內容規則

語音不是完整工作報告。

每次通知應：

- 優先控制在 **1～3 句**
- 說明目前狀態
- 說明最重要的結果
- `attention` 必須說明使用者需要做什麼
- `failed` 必須說明主要阻斷原因
- 避免朗讀 path、stack trace、URL、hash、完整 command 等不適合語音呈現的內容

例如文字結果可能是：

```text
Modified:
src/server.ts
src/config.ts

Tests:
42 passed
0 failed
```

語音只需要：

> 任務已完成。伺服器設定已更新，四十二項測試全部通過。

---

# 5. 跨 Agent 相容性

不得將核心功能綁死在任何單一 Agent。

應提供：

```text
agent-voice-notifier/
├── SKILL.md
├── README.md
├── scripts/
│   ├── speak.ps1
│   ├── speak.sh
│   └── ...
├── config/
│   └── config.*
└── integrations/
    ├── codex/
    ├── claude-code/
    └── gemini/
```

核心 TTS 與通知邏輯應獨立於：

- Codex
- Claude Code
- Gemini CLI

各 Agent integration 只負責：

1. 定義何時應觸發通知
2. 將 event type 與 summary 傳入共同 notification layer

不要為三套 Agent 複製三份完整實作。

---

# 6. 呼叫介面

提供簡單、穩定的 CLI。

概念：

```text
agent-voice-notifier attention "需要你的操作。請選擇部署環境。"

agent-voice-notifier complete "任務已完成。建置與測試均成功。"

agent-voice-notifier failed "任務未完成。遠端主機拒絕存取。"
```

或 Windows：

```powershell
.\scripts\speak.ps1 `
    -Type complete `
    -Message "任務已完成。建置與測試均成功。"
```

Agent 不應直接操作底層 TTS API。

---

# 7. Enable / Disable

必須能隨時開啟或關閉語音通知。

至少提供：

```text
agent-voice-notifier enable
agent-voice-notifier disable
agent-voice-notifier status
```

狀態必須持久化，而非只存在於目前 shell session。

例如：

```text
enabled = true
```

當：

```text
enabled = false
```

時，任何：

```text
attention
complete
failed
```

呼叫都應：

- 正常返回
- 不播放聲音
- 不造成 Agent error
- 不影響原任務

---

# 8. Default Behavior

必須支援設定：

> **是否將語音通知作為 Agent 的預設行為。**

這與單純 enable/disable 應概念分離。

建議：

```text
enabled = true
default_behavior = true
```

語意：

### `enabled`

整個語音功能是否允許運作。

### `default_behavior`

Agent 是否應在符合事件條件時**自動呼叫**語音通知。

因此：

```text
enabled=true
default_behavior=true
```

代表自動通知。

```text
enabled=true
default_behavior=false
```

代表功能存在，但除非明確要求，Agent 不主動通知。

```text
enabled=false
```

代表無論其他設定如何都禁止播放。

---

# 9. Agent-level override

最好允許不同 Agent 分別設定：

```text
global:
  enabled: true
  default_behavior: true

agents:
  codex:
    default_behavior: true

  claude-code:
    default_behavior: true

  gemini:
    default_behavior: false
```

Global 為 fallback。

Agent-specific setting 可以 override global default。

---

# 10. 作業系統 TTS

優先使用**本機作業系統既有 TTS**。

不得將雲端 TTS API 作為基本需求。

基本功能應：

- 不需要 OpenAI API Key
- 不需要 ElevenLabs API Key
- 不需要外部 TTS server
- 不需要 Internet
- 不產生永久 audio file

---

## Windows

優先研究：

- Windows SpeechSynthesizer
- PowerShell / .NET System.Speech
- Windows 已安裝 voice

概念：

```powershell
Add-Type -AssemblyName System.Speech

$synth = New-Object System.Speech.Synthesis.SpeechSynthesizer
$synth.Speak($Message)
```

必須能列出 installed voices。

例如：

```powershell
$synth.GetInstalledVoices()
```

並允許設定 preferred voice。

---

## macOS

使用系統：

```bash
say
```

---

## Linux

自動偵測可用的本機 TTS backend。

例如研究：

- speech-dispatcher
- espeak-ng
- 其他普遍可取得的 native backend

不要因為某一 backend 不存在而讓 Agent 原任務失敗。

---

# 11. 語言與 Voice

設定應允許：

```text
language = zh-TW
voice = auto
```

`auto` 時：

1. 優先尋找符合指定 locale 的系統 voice
2. 找不到時使用 OS default voice
3. 找不到任何 TTS backend 時安靜失敗並寫入 diagnostic

不得因為找不到指定 voice 而中止 Agent 任務。

---

# 12. Failure Isolation

語音通知是 **non-critical side effect**。

因此：

> Voice notification failure MUST NEVER cause the user's primary task to fail.

例如：

```text
Agent task succeeded
        ↓
agent-voice-notifier complete
        ↓
TTS backend crashed
```

最終狀態仍然必須是：

```text
Agent task succeeded
```

而不是：

```text
Agent task failed because notification failed
```

通知錯誤只能：

- 記錄 diagnostic
- silent fallback
- 返回 non-blocking result

---

# 13. Anti-spam

需要防止 Agent 重複觸發。

例如同一次 blocking state：

```text
attention
attention
attention
attention
```

不得一直播。

建議加入：

- event debounce
- duplicate-message suppression
- minimum notification interval
- state/event ID

概念：

```text
event_id = task-123-waiting-for-user
```

相同 event ID 原則上只播一次。

使用者提供輸入、Agent 恢復工作後，才解除該 blocking state。

---

# 14. Attention State 定義

這是最重要的判斷規則之一。

以下：

```text
Waiting for command...
Waiting for test...
Waiting for network...
Waiting for subprocess...
Retrying...
Analyzing...
```

**全部不屬於 attention。**

只有：

```text
Agent cannot continue without new information,
approval, confirmation, credentials,
or physical/manual action from the user.
```

才屬於 `attention`。

---

# 15. Complete State 定義

不得將 intermediate milestone 當成 complete。

例如：

```text
Code modification finished
Tests not yet executed
```

如果原任務包含測試：

**不得播報 complete。**

只有使用者原始 request 已經達到 terminal success 才通知。

---

# 16. Session / Task awareness

若 Agent 一次執行包含多個內部步驟：

```text
分析
↓
修改
↓
Build
↓
Test
↓
修正
↓
重新 Test
↓
完成
```

只能在最後：

```text
完成
→ complete notification
```

而不是每個步驟各通知一次。

---

# 17. Configuration

建議提供簡單的人類可讀設定，例如：

```yaml
enabled: true
default_behavior: true

language: zh-TW
voice: auto

events:
  attention: true
  complete: true
  failed: true

anti_spam:
  enabled: true
  minimum_interval_seconds: 10

agents:
  codex:
    default_behavior: true

  claude-code:
    default_behavior: true

  gemini:
    default_behavior: true
```

實際格式可由實作者評估 JSON / YAML / TOML。

避免為此引入大型 dependency。

---

# 18. 安裝

目標是做到一次安裝即可支援多 Agent。

理想介面：

```text
agent-voice-notifier install
```

自動：

1. 安裝 scripts
2. 建立 config
3. 偵測 OS
4. 偵測 TTS backend
5. 偵測已安裝的 Agent
6. 安裝/連結 Codex integration
7. 安裝/連結 Claude Code integration
8. 安裝/連結 Gemini integration

也應提供：

```text
agent-voice-notifier uninstall
agent-voice-notifier doctor
```

其中 `doctor` 用於檢查：

- OS
- TTS backend
- installed voices
- config
- Agent integrations
- script execution
- notification test

---

# 19. Test command

應提供人工測試：

```text
agent-voice-notifier test
```

以及：

```text
agent-voice-notifier test attention
agent-voice-notifier test complete
agent-voice-notifier test failed
```

測試不能改變 enable/default configuration。

---

# 20. Agent Instructions

三個 Agent integration 都必須明確包含等價規則：

```text
Do not use voice notifications for normal progress.

Do not speak while reasoning, editing files, running commands,
building, testing, searching, retrying, or waiting for tools.

Trigger an attention notification only when work cannot continue
without new user input, approval, confirmation, credentials,
or manual action.

Trigger a completion notification only after the user's requested
task reaches terminal success.

Trigger a failure notification only after the task reaches a
terminal failure that cannot reasonably be recovered automatically.

Keep spoken summaries short.

Voice notification failures must never cause the primary task to fail.
```

三個 Agent 可以使用各自最適合的 integration 機制，但**行為語意必須一致**。

---

# 21. 不要做的事情

第一版不要：

- 建立 GUI
- 建立 Web server
- 使用雲端 TTS
- 朗讀完整 Agent response
- 朗讀 reasoning
- 朗讀每個 progress update
- 儲存大量 audio
- 引入資料庫
- 引入重量級 runtime
- 為每個 Agent 維護獨立 TTS implementation

保持工具極小。

---

# 22. 第一階段目標平台

優先：

1. **Windows**
2. macOS
3. Linux

但架構從第一版開始就不得將 Windows-specific code 與 Agent integration 耦合。

例如：

```text
Agent integration
       │
       ▼
Notification CLI
       │
       ▼
Backend abstraction
   ┌───┼────────┐
   ▼   ▼        ▼
Windows macOS   Linux
TTS     say     backend
```

---

# 23. 驗收條件

至少完成以下測試：

### Case 1 — 正常工作

Agent 執行：

```text
read → edit → build → test
```

結果：

**全程無語音。**

---

### Case 2 — 等待 command

Agent 等待長時間 build。

結果：

**無語音。**

---

### Case 3 — 可自行修復錯誤

Build failed，Agent 修改程式並 retry。

結果：

**第一次 failure 不播放語音。**

---

### Case 4 — 需要使用者

Agent 無法判斷 deployment target。

結果：

播放一次：

> 需要你的操作。請選擇部署環境。

---

### Case 5 — 任務完成

Build + tests 全部完成。

結果：

播放一次簡短完成摘要。

---

### Case 6 — Terminal failure

Agent 已無合理 recovery path。

結果：

播放一次簡短失敗摘要。

---

### Case 7 — Disabled

```text
enabled=false
```

即使 task complete：

**不得播放。**

---

### Case 8 — Notification subsystem failure

Agent task 成功，但 TTS backend 不存在。

結果：

**Agent task 仍判定成功。**

---

### Case 9 — Cross-agent

分別由：

- Codex
- Claude Code
- Gemini CLI

執行相同測試。

三者行為應一致。

---

# 24. 實作優先順序

依序完成：

1. 設計共同 CLI/interface
2. Windows native TTS backend
3. enable/disable/status
4. config persistence
5. `attention / complete / failed`
6. anti-spam
7. Codex integration
8. Claude Code integration
9. Gemini integration
10. macOS backend
11. Linux backend
12. install/uninstall/doctor
13. automated tests
14. README

不要先做複雜 abstraction；先確保 Windows + 三 Agent 的核心流程可實際使用。

---

# 25. 最終設計目標

使用者啟動 Agent 後，不需要持續盯著 terminal。

正常情況：

```text
User starts task
       ↓
Agent works silently
       ↓
Agent works silently
       ↓
Agent works silently
       ↓
Task complete
       ↓
🔊 Short agent voice notifier summary
```

需要人工介入：

```text
User starts task
       ↓
Agent works silently
       ↓
Blocking decision
       ↓
🔊 Attention summary
       ↓
User responds
       ↓
Agent resumes silently
       ↓
Task complete
       ↓
🔊 Completion summary
```

核心要求可以濃縮成：

> **Silent while working. Speak only when the user is needed or the task has ended.**

此行為應能作為 Codex、Claude Code、Gemini 的預設行為啟用，也能由使用者隨時全域或個別 Agent 關閉。
