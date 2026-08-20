# Handover

## Current State

The workspace has been reorganized into a plugin-style skill repository modeled after `ayghri/i-have-adhd`.

## Canonical Skill

`skills/agent-voice-notifier/SKILL.md`

## Reference Spec

`docs/cross-agent-system-voice-notification-spec.md`

## Implemented

1. Windows native TTS CLI.
2. Shell fallback wrapper for macOS/Linux.
3. Persistent config and default behavior.
4. Anti-spam suppression.
5. Codex, Claude Code, and Gemini integration instructions.
6. Root plugin metadata and agent guide.

## Next Check

Run:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\skills\agent-voice-notifier\tests\acceptance.ps1
```
