# Agent Voice Notifier

語言：[English](README.md) | 正體中文

跨 Agent 的事件式本機語音通知技能，適用於 AI coding agent。

目前版本：`0.1.0`

核心行為：

```text
工作期間保持靜默。只有需要使用者或任務結束時才播放語音。
```

## 安裝

從這個本機 checkout 安裝到 Codex：

```powershell
Copy-Item -LiteralPath ".\skills\agent-voice-notifier" -Destination "$env:USERPROFILE\.codex\skills\agent-voice-notifier" -Recurse -Force
```

驗證安裝：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "$env:USERPROFILE\.codex\skills\agent-voice-notifier\scripts\speak.ps1" -Command doctor
```

互動式選擇 Windows 語音：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "$env:USERPROFILE\.codex\skills\agent-voice-notifier\scripts\speak.ps1" -Command choose-voice
```

各 runtime 的安裝細節請看 [INSTALL.md](INSTALL.md)。

## 專案目錄

| 區域 | 位置 | 用途 |
| --- | --- | --- |
| 正式技能 | `skills/agent-voice-notifier/SKILL.md` | 語音通知行為的 source of truth。 |
| 通知 CLI | `skills/agent-voice-notifier/scripts/` | 共用的 OS TTS 與設定層。 |
| Agent 整合 | `skills/agent-voice-notifier/integrations/` | Codex、Claude Code、Gemini 的行為規則。 |
| 原始規格 | `docs/cross-agent-system-voice-notification-spec.md` | 第一版實作依據。 |
| Plugin metadata | `.codex-plugin/`、`.agents/plugins/` | Codex plugin manifest 與 marketplace metadata。 |
| Agent guide | `AGENTS.md` | Agent 接手此 repo 時的地圖。 |
| 安裝文件 | `INSTALL.md` | 安裝、驗證、更新、移除說明。 |
| 版本 | `VERSION`、`CHANGELOG.md`、`CHANGELOG.zh-TW.md` | 目前版本與版本紀錄。 |
| 驗證 | `skills/agent-voice-notifier/tests/` | CLI 行為驗收測試。 |
| 本地工作區 | `workspace/` | scratch、preview、export；不納入版本控制。 |

## 快速測試

不播放語音的 dry-run：

```powershell
$env:AGENT_VOICE_NOTIFIER_DRY_RUN = "1"
powershell -NoProfile -ExecutionPolicy Bypass -File ".\skills\agent-voice-notifier\scripts\speak.ps1" -Command test -TestType complete
Remove-Item Env:\AGENT_VOICE_NOTIFIER_DRY_RUN
```

實際語音測試：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File ".\skills\agent-voice-notifier\scripts\speak.ps1" -Command test -TestType complete
```

macOS/Linux 對應用法：

```bash
./skills/agent-voice-notifier/scripts/speak.sh --agent codex --event-id readme-test complete "Build and tests passed."
```

## 目前狀態

已完成：

1. Windows 原生 TTS。
2. 持久化 enable/default 設定。
3. `attention`、`complete`、`failed` 事件通知。
4. anti-spam 重複通知抑制。
5. 支援語速控制的本機 TTS backend 預設使用 110% 語速。
6. Codex、Claude Code、Gemini 整合規則。


