# Gemini Agent Voice Notifier

Use the canonical skill rules in `skills/agent-voice-notifier/SKILL.md`.

Gemini CLI must stay silent during normal progress, reasoning, command execution, builds, tests, retries, and tool waits.

Trigger voice only for:

1. `attention`: user input, confirmation, credentials, approval, or manual action is required.
2. `complete`: the user's requested task has reached terminal success.
3. `failed`: the task has reached terminal failure and cannot reasonably recover.

Use the shared CLI:

```bash
./skills/agent-voice-notifier/scripts/speak.sh complete "Build and tests passed."
```

On Windows:

```powershell
.\skills\agent-voice-notifier\scripts\speak.ps1 -Type complete -Message "建置與測試均成功。" -Agent gemini
```


