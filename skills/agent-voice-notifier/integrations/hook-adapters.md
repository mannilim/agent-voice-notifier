# Hook Adapter Design

Hook adapters are thin runtime-specific wrappers between an agent hook system and the shared `agent-voice-notifier` CLI.

They do not implement TTS. They only translate runtime events into the shared event contract:

```text
attention | complete | failed
```

## Why Add This Layer

Different agents expose different lifecycle events:

| Runtime | Native concept | Adapter responsibility |
| --- | --- | --- |
| Claude Code | `Notification`, `Stop`, failure hooks | Map hook JSON to `attention`, `complete`, or `failed`. |
| Codex | hooks/plugin/session events when available | Map terminal task states to the same event contract. |
| Gemini CLI | extension or command entry points | Call the same CLI only at terminal/blocking states. |

Without adapters, each integration tends to grow its own rules and TTS calls. That creates drift. The adapter layer keeps all speech behavior centralized in `scripts/speak.ps1` and `scripts/speak.sh`.

## Contract

Every adapter should call one shared command shape:

```powershell
.\scripts\speak.ps1 -Type complete -Message "建置與測試均成功。" -Agent codex -EventId "stable-event-id"
```

macOS/Linux adapters use the equivalent shell shape:

```bash
./scripts/speak.sh --agent codex --event-id stable-event-id complete "Build and tests passed."
```

Required fields:

| Field | Meaning |
| --- | --- |
| `Type` | One of `attention`, `complete`, `failed`. |
| `Message` | 1-2 short sentences with no generic wrapper text. |
| `Agent` | Runtime id such as `codex`, `claude-code`, or `gemini`. |
| `EventId` | Stable id for duplicate suppression. |

## Event Mapping

Use a positive allowlist. Do not infer speech from every hook event.

| Shared type | Allowed trigger |
| --- | --- |
| `attention` | Agent cannot continue without user input, approval, credentials, confirmation, or manual action. |
| `complete` | Original user request reached terminal success. |
| `failed` | Terminal failure with no reasonable automatic recovery path. |

Explicitly not allowed:

| Runtime event | Reason |
| --- | --- |
| Tool started/finished | Normal progress. |
| Build/test running | Agent is still working. |
| Recoverable build failure | Agent may fix and retry. |
| Context compaction | Not a user-facing terminal state. |
| Message display | Would become response narration. |

## Adapter Shape

Recommended layout:

```text
integrations/
├── codex/
│   ├── AGENTS.md
│   └── hooks/
│       └── agent-voice-notifier-adapter.ps1
├── claude-code/
│   ├── CLAUDE.md
│   └── hooks/
│       └── agent-voice-notifier-adapter.ps1
└── gemini/
    ├── GEMINI.md
    └── hooks/
        └── agent-voice-notifier-adapter.sh
```

Each adapter should:

1. Read runtime hook input.
2. Decide whether the event is allowed.
3. Produce a concise message.
4. Call the shared CLI.
5. Exit success even if notification fails.

## Non-Goals

Do not add these to adapters:

1. TTS backend selection.
2. Voice selection.
3. Config persistence.
4. Anti-spam logic.
5. Mutex logic.

Those belong in the shared notification layer.


