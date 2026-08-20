# Cross-Agent Agent Voice Notifier Notification Skill

Event-driven local voice notifications for AI coding agents.

Core behavior:

```text
Silent while working. Speak only when the user is needed or the task has ended.
```

## Quick Start

Windows:

```powershell
.\scripts\speak.ps1 -Command doctor
.\scripts\speak.ps1 -Command choose-voice
.\scripts\speak.ps1 -Command enable
.\scripts\speak.ps1 -Command set-default -Value true
.\scripts\speak.ps1 -Command test -Type complete
```

Send notifications:

```powershell
.\scripts\speak.ps1 -Type attention -Message "需要你的操作。請選擇部署環境。"
.\scripts\speak.ps1 -Type complete -Message "建置與測試均成功。"
.\scripts\speak.ps1 -Type failed -Message "任務未完成。部署環境拒絕存取。"
```

macOS/Linux:

```bash
./scripts/speak.sh --agent codex --event-id task-123 complete "Build and tests passed."
./scripts/speak.sh status
```

## Commands

- `enable`: persistently allow notifications.
- `disable`: persistently silence notifications.
- `status`: print config and backend status.
- `doctor`: inspect OS, backend, voices, config, and integration files.
- `voices`: list installed Windows voices.
- `choose-voice`: preview Windows voices interactively, then save the selected voice.
- `test [attention|complete|failed]`: manually test one event without changing config.
- `set-default true|false`: control whether agents should auto-notify when event conditions are met.

The shell CLI accepts the same event contract with portable flags:

```bash
./scripts/speak.sh --config ./config/config.json --agent gemini --event-id task-123 complete "Build and tests passed."
./scripts/speak.sh enable
./scripts/speak.sh disable
./scripts/speak.sh set-default true
```

`choose-voice` is Windows-specific. On macOS/Linux the shell backend uses the OS/default TTS voice.

## Config

Default config: `config/config.json`

Override path:

```powershell
$env:AGENT_VOICE_NOTIFIER_CONFIG = "C:\path\to\config.json"
```

Important fields:

```json
{
  "enabled": true,
  "default_behavior": true,
  "language": "zh-TW",
  "voice": "auto",
  "speech": {
    "rate_percent": 110
  },
  "events": {
    "attention": true,
    "complete": true,
    "failed": true
  },
  "anti_spam": {
    "enabled": true,
    "minimum_interval_seconds": 10
  },
  "concurrency": {
    "mode": "sequential",
    "mutex_name": "Global\\SystemVoiceNotification",
    "lock_timeout_seconds": 30
  },
  "agents": {
    "codex": { "default_behavior": true },
    "claude-code": { "default_behavior": true },
    "gemini": { "default_behavior": true }
  }
}
```

Interactive voice selection:

```powershell
.\scripts\speak.ps1 -Command choose-voice
```

Scripted voice selection:

```powershell
.\scripts\speak.ps1 -Command choose-voice -Value auto
.\scripts\speak.ps1 -Command choose-voice -Value 1
.\scripts\speak.ps1 -Command choose-voice -Value "Microsoft Hanhan Desktop"
```

## Integration Rule

Agent integrations must not notify during normal work. They only call the CLI for:

1. `attention`: user input or action is required.
2. `complete`: the original request is fully done.
3. `failed`: the task cannot reasonably recover.

Notification failures must never fail the primary task.


