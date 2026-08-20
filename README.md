# Agent Voice Notifier

Language: English | [正體中文](README.zh-TW.md)

Cross-agent, event-driven voice notifications for AI coding agents.

Current version: `0.1.0`

Core behavior:

```text
Silent while working. Speak only when the user is needed or the task has ended.
```

## Install

Install the skill into Codex from this local checkout:

```powershell
Copy-Item -LiteralPath ".\skills\agent-voice-notifier" -Destination "$env:USERPROFILE\.codex\skills\agent-voice-notifier" -Recurse -Force
```

Verify the install:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "$env:USERPROFILE\.codex\skills\agent-voice-notifier\scripts\speak.ps1" -Command doctor
```

Choose a Windows voice interactively:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "$env:USERPROFILE\.codex\skills\agent-voice-notifier\scripts\speak.ps1" -Command choose-voice
```

See [INSTALL.md](INSTALL.md) for runtime-specific install notes.

## Repository Map

| Area | Location | Purpose |
| --- | --- | --- |
| Canonical skill | `skills/agent-voice-notifier/SKILL.md` | Source of truth for notification behavior. |
| Notification CLI | `skills/agent-voice-notifier/scripts/` | Shared OS TTS and config layer. |
| Agent integrations | `skills/agent-voice-notifier/integrations/` | Codex, Claude Code, and Gemini behavior rules. |
| Original spec | `docs/cross-agent-system-voice-notification-spec.md` | Source request used for the first implementation. |
| Plugin metadata | `.codex-plugin/`, `.agents/plugins/` | Codex plugin manifest and marketplace metadata. |
| Agent guide | `AGENTS.md` | Map for agents working in this repository. |
| Install docs | `INSTALL.md` | Install, verify, update, and uninstall notes. |
| Version | `VERSION`, `CHANGELOG.md`, `CHANGELOG.zh-TW.md` | Current version and release notes. |
| Verification | `skills/agent-voice-notifier/tests/` | Acceptance checks for CLI behavior. |
| Local workspace | `workspace/` | Scratch, previews, exports; not committed. |

## Quick Test

Dry-run without speaking:

```powershell
$env:AGENT_VOICE_NOTIFIER_DRY_RUN = "1"
powershell -NoProfile -ExecutionPolicy Bypass -File ".\skills\agent-voice-notifier\scripts\speak.ps1" -Command test -TestType complete
Remove-Item Env:\AGENT_VOICE_NOTIFIER_DRY_RUN
```

Actual voice test:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File ".\skills\agent-voice-notifier\scripts\speak.ps1" -Command test -TestType complete
```

macOS/Linux equivalent:

```bash
./skills/agent-voice-notifier/scripts/speak.sh --agent codex --event-id readme-test complete "Build and tests passed."
```

## Current Status

Implemented:

1. Windows native TTS.
2. Persistent enable/default configuration.
3. `attention`, `complete`, and `failed` event notifications.
4. Anti-spam duplicate suppression.
5. 110% speech rate where the local TTS backend supports rate control.
6. Codex, Claude Code, and Gemini integration instructions.


