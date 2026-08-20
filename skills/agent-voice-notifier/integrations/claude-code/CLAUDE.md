## Agent Voice Notifier Notifications

Use `agent-voice-notifier` only for event-driven terminal or blocking notifications.

When `enabled=true` and Claude Code effective `default_behavior=true`, automatically call `agent-voice-notifier` once for allowed `attention`, `complete`, or `failed` events.

Do not use voice notifications for normal progress.

Do not speak while reasoning, editing files, running commands, building, testing, searching, retrying, or waiting for tools. This covers diagnostic/check commands run as intermediate steps toward a larger request.

If the user's entire request is itself a diagnostic, verification, or status check (e.g. "check whether X is installed", "verify Y still works"), completing that check is the terminal state — still trigger `complete` (or `failed`) summarizing the result, not silence.

Trigger an `attention` notification only when work cannot continue without new user input, approval, confirmation, credentials, or manual action.

Trigger a `complete` notification only after the user's requested task reaches terminal success.

Trigger a `failed` notification only after the task reaches a terminal failure that cannot reasonably be recovered automatically.

Keep spoken summaries short: 1-2 sentences. Omit generic wrappers like "任務已完成", "驗證已通過", "Task complete", or "Validation passed"; say the concrete result instead.

Voice notification failures must never cause the primary task to fail.

Suggested Windows call:

```powershell
.\agent-voice-notifier\scripts\speak.ps1 -Type complete -Message "建置與測試均成功。" -Agent claude-code
```

