# Agent Guide

This file is the map for agents working with `agent-voice-notifier`. It follows the same repository role as the reference project's `AGENTS.md`: find the canonical skill, inspect only the relevant runtime entry point, and run the smallest useful verification.

## Start Here

1. Read `README.md` for purpose and user-facing behavior.
2. Read `INSTALL.md` for installation and verification paths.
3. Read `skills/agent-voice-notifier/SKILL.md` for canonical notification behavior.
4. Inspect the target runtime integration before changing runtime-specific behavior.
5. Run the smallest relevant check and report exact command plus result.

## Repository Map

| Area | Location | Purpose |
| --- | --- | --- |
| Canonical skill | `skills/agent-voice-notifier/SKILL.md` | Source of truth for event rules and content rules. |
| Windows CLI | `skills/agent-voice-notifier/scripts/speak.ps1` | Main implementation for Windows TTS, config, and anti-spam. |
| Shell CLI | `skills/agent-voice-notifier/scripts/speak.sh` | macOS/Linux local TTS fallback wrapper. |
| Codex integration | `skills/agent-voice-notifier/integrations/codex/AGENTS.md` | Codex event-trigger instructions. |
| Claude Code integration | `skills/agent-voice-notifier/integrations/claude-code/CLAUDE.md` | Claude Code event-trigger instructions. |
| Gemini integration | `skills/agent-voice-notifier/integrations/gemini/GEMINI.md` | Gemini CLI event-trigger instructions. |
| Original spec | `docs/cross-agent-system-voice-notification-spec.md` | Full source specification for the initial implementation. |
| Codex plugin metadata | `.codex-plugin/plugin.json`, `.agents/plugins/marketplace.json` | Plugin packaging metadata. |
| Version metadata | `VERSION`, `CHANGELOG.md`, `CHANGELOG.zh-TW.md` | Current version and release notes. |
| Verification | `skills/agent-voice-notifier/tests/acceptance.ps1` | CLI acceptance checks. |

## Source Of Truth

Change `skills/agent-voice-notifier/SKILL.md` first when changing behavior. Then synchronize affected integration files under `skills/agent-voice-notifier/integrations/`.

Keep manifest names, descriptions, versions, and skill paths aligned across:

- `VERSION`
- `CHANGELOG.md`
- `CHANGELOG.zh-TW.md`
- `.codex-plugin/plugin.json`
- `skills/agent-voice-notifier/SKILL.md`
- `.agents/plugins/marketplace.json`
- `plugin.json`
- `GEMINI.md`

## Verification

Use targeted checks:

```powershell
powershell -NoProfile -Command '$env:PYTHONUTF8="1"; python "$env:USERPROFILE\.codex\skills\.system\skill-creator\scripts\quick_validate.py" .\skills\agent-voice-notifier'
powershell -NoProfile -ExecutionPolicy Bypass -File .\skills\agent-voice-notifier\tests\acceptance.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\skills\agent-voice-notifier\scripts\speak.ps1 -Command doctor
```

## Rules

- Do not edit generated dependencies, local caches, or unrelated user files.
- Keep `workspace/` for local scratch output only.
- Do not make voice notification failure fail the primary task.
- Do not trigger voice for normal progress, tool waits, builds, tests, retries, or recoverable errors.

