---
name: agent-voice-notifier
description: Trigger short local OS voice notifications only when an agent needs user attention, completes a task, or reaches unrecoverable failure.
metadata:
  short-description: Event-driven voice notifications for coding agents
  version: 0.1.0
---

# Agent Voice Notifier

Use this skill when event-driven voice notifications are enabled for Codex, Claude Code, Gemini CLI, or another coding agent.

Core rule:

> Silent while working. Speak only when the user is needed or the task has ended.

When `enabled=true` and the effective `default_behavior=true` for the current agent, automatically call the shared CLI for the three allowed event types below. This is an automatic short spoken result, not a full written report and not narration of normal progress.

When `default_behavior=false`, do not call voice notifications unless the user explicitly asks for a voice notification for the current task.

## When To Speak

Only trigger one of these terminal or blocking events:

- `attention`: work cannot continue without new user input, approval, confirmation, credentials, or manual action.
- `complete`: the user's requested task has reached terminal success; speak only the meaningful result.
- `failed`: the task has reached terminal failure and cannot reasonably be recovered automatically; speak only the blocking cause and needed next action.

Do not speak during reasoning, code search, file edits, command execution, build, test, deployment, retries, tool calls, progress updates, or while waiting for commands, tools, network, tests, or builds.

This silence rule covers diagnostic, check, or test commands run as intermediate steps toward a larger request. It does not apply when the user's entire request is itself a diagnostic, verification, or status check (for example "check whether X is installed" or "verify Y still works" or "run the doctor command and tell me the result") — completing that check is the task's terminal state, so it still gets a `complete` (or `failed`) event summarizing the result.

## CLI

Use the shared notification layer. Do not call OS TTS APIs directly from agent integration files.

Windows:

```powershell
.\scripts\speak.ps1 -Type attention -Message "需要你的操作。請選擇部署環境。"
.\scripts\speak.ps1 -Type complete -Message "建置與測試均成功。"
.\scripts\speak.ps1 -Type failed -Message "任務未完成。遠端主機拒絕存取。"
```

Cross-platform shell:

```bash
./scripts/speak.sh --agent codex --event-id task-123 complete "Build and tests passed."
```

Management commands:

```powershell
.\scripts\speak.ps1 -Command enable
.\scripts\speak.ps1 -Command disable
.\scripts\speak.ps1 -Command status
.\scripts\speak.ps1 -Command doctor
.\scripts\speak.ps1 -Command choose-voice
.\scripts\speak.ps1 -Command test -Type complete
```

`choose-voice` is interactive on Windows: it lists installed voices, previews the selected voice first, then saves only after confirmation. For scripts, use `-Value auto`, `-Value 1`, or `-Value "Microsoft Hanhan Desktop"`.

When the local TTS backend supports speech rate, use `speech.rate_percent` from config. The default is 110%. On Windows this maps to `System.Speech.Synthesis.SpeechSynthesizer.Rate = 1`.

## Cross-OS Contract

Windows `speak.ps1` and macOS/Linux `speak.sh` must keep the same behavior for core notifications:

- Honor `enabled`, `default_behavior`, per-agent default overrides, and event toggles.
- Support `attention`, `complete`, `failed`, `enable`, `disable`, `status`, `doctor`, `test`, and `set-default`.
- Apply duplicate suppression with `EventId`/`--event-id` where state persistence is available.
- Serialize speech through the configured concurrency lock.
- Apply `speech.rate_percent` when the OS backend supports rate control.
- Return success even when notification setup, TTS, config writes, locks, or optional helpers fail.

Platform-specific commands are allowed only where the capability is platform-specific. `choose-voice` is Windows-focused because it depends on installed Windows System.Speech voices; shell backends report that OS defaults are used.

## Notification Content

Keep spoken text to 1-2 short sentences.

- Say the result itself. Omit generic wrappers such as "任務已完成", "驗證已通過", "Task complete", or "Validation passed" unless those words are the only useful information.
- For `attention`, say exactly what the user needs to do next.
- For `failed`, say the main blocking cause.
- Avoid long paths, stack traces, URLs, hashes, full commands, complete reports, and redundant status labels.

## Failure Isolation

Voice notifications are non-critical side effects. If config loading, anti-spam state, or TTS fails, the notification layer must fail quietly, write diagnostics when possible, and return success so the user's primary task is not marked failed.

## Concurrency

Use the shared notification CLI for all agents so the global mutex can serialize speech. Do not bypass the CLI with direct OS TTS calls.

Default behavior is sequential playback:

```json
"concurrency": {
  "mode": "sequential",
  "mutex_name": "Global\\AgentVoiceNotifier",
  "lock_timeout_seconds": 30
}
```

If another agent is already speaking, the next notification waits up to `lock_timeout_seconds`. On timeout, skip the voice side effect, write a diagnostic when possible, and return success.

## Agent Integrations

Read only the relevant integration file when installing or adapting instructions:

- Codex: [integrations/codex/AGENTS.md](integrations/codex/AGENTS.md)
- Claude Code: [integrations/claude-code/CLAUDE.md](integrations/claude-code/CLAUDE.md)
- Gemini CLI: [integrations/gemini/GEMINI.md](integrations/gemini/GEMINI.md)
- Hook adapter design: [integrations/hook-adapters.md](integrations/hook-adapters.md)

