# Install

Current version: `0.1.0`

See [CHANGELOG.md](CHANGELOG.md) or [CHANGELOG.zh-TW.md](CHANGELOG.zh-TW.md) for release notes.

## Codex

Install from this local checkout:

```powershell
Copy-Item -LiteralPath ".\skills\agent-voice-notifier" -Destination "$env:USERPROFILE\.codex\skills\agent-voice-notifier" -Recurse -Force
```

Verify:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "$env:USERPROFILE\.codex\skills\agent-voice-notifier\scripts\speak.ps1" -Command doctor
```

Choose a voice:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "$env:USERPROFILE\.codex\skills\agent-voice-notifier\scripts\speak.ps1" -Command choose-voice
```

Invoke explicitly:

```text
$agent-voice-notifier
```

When `enabled=true` and Codex effective `default_behavior=true`, terminal events should call the CLI automatically.

## Claude Code

Copy the integration guidance into the project or user-level Claude instructions:

```text
skills/agent-voice-notifier/integrations/claude-code/CLAUDE.md
```

Use the shared CLI for notifications. Do not call OS TTS directly from Claude-specific instructions.

## Gemini CLI

Copy or import:

```text
GEMINI.md
```

Gemini should use the same event rules and shared CLI.

## Windows Voice Test

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File ".\skills\agent-voice-notifier\scripts\speak.ps1" -Command voices
powershell -NoProfile -ExecutionPolicy Bypass -File ".\skills\agent-voice-notifier\scripts\speak.ps1" -Command choose-voice
powershell -NoProfile -ExecutionPolicy Bypass -File ".\skills\agent-voice-notifier\scripts\speak.ps1" -Command test -TestType complete
```

## macOS/Linux Test

```bash
AGENT_VOICE_NOTIFIER_DRY_RUN=1 ./skills/agent-voice-notifier/scripts/speak.sh --agent codex --event-id install-test complete "Build and tests passed."
./skills/agent-voice-notifier/scripts/speak.sh status
```

The shell backend keeps the same notification contract as Windows for `attention`, `complete`, `failed`, `enable`, `disable`, `status`, `doctor`, `test`, and `set-default`. Persistent JSON writes and anti-spam state use Python when available; missing optional helpers must not fail the primary agent task.

## Update

After editing this repository, reinstall the skill copy:

```powershell
Copy-Item -LiteralPath ".\skills\agent-voice-notifier" -Destination "$env:USERPROFILE\.codex\skills\agent-voice-notifier" -Recurse -Force
```

## Uninstall

```powershell
Remove-Item -LiteralPath "$env:USERPROFILE\.codex\skills\agent-voice-notifier" -Recurse -Force
```

