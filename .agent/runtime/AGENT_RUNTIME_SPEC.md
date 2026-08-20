# Agent Runtime Spec

## Purpose

This repository packages `agent-voice-notifier`, a cross-agent event notification skill.

## Canonical Paths

- Skill source: `skills/agent-voice-notifier/SKILL.md`
- Windows CLI: `skills/agent-voice-notifier/scripts/speak.ps1`
- Shell CLI: `skills/agent-voice-notifier/scripts/speak.sh`
- Acceptance test: `skills/agent-voice-notifier/tests/acceptance.ps1`
- Agent guide: `AGENTS.md`
- Original spec: `docs/cross-agent-system-voice-notification-spec.md`
- Version: `VERSION`
- Changelog: `CHANGELOG.md`
- Traditional Chinese changelog: `CHANGELOG.zh-TW.md`

## Operating Rules

1. Keep `skills/agent-voice-notifier/SKILL.md` as the behavior source of truth.
2. Keep runtime integration files synchronized with the canonical skill.
3. Keep local output in `workspace/`.
4. Treat voice notifications as non-critical side effects.
5. Verify with the smallest command that covers the change.
6. Keep `VERSION`, `.codex-plugin/plugin.json`, and `skills/agent-voice-notifier/SKILL.md` version metadata aligned.
