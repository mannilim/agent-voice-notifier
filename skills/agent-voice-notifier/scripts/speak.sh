#!/usr/bin/env sh
set +e

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
ROOT_DIR=$(CDPATH= cd -- "$SCRIPT_DIR/.." && pwd)
CONFIG_PATH="${AGENT_VOICE_NOTIFIER_CONFIG:-${SYSTEM_VOICE_CONFIG:-$ROOT_DIR/config/config.json}}"
LOG_DIR="$ROOT_DIR/logs"
AGENT_NAME="global"
EVENT_ID=""
NO_SPEAK=0

py_cmd() {
  if command -v python3 >/dev/null 2>&1; then
    printf '%s' "python3"
  elif command -v python >/dev/null 2>&1; then
    printf '%s' "python"
  else
    printf '%s' ""
  fi
}

log_diag() {
  mkdir -p "$LOG_DIR" 2>/dev/null
  printf '%s %s\n' "$(date -u '+%Y-%m-%dT%H:%M:%SZ')" "$1" >> "$LOG_DIR/diagnostics.log" 2>/dev/null
}

json_get() {
  expr=$1
  default=$2
  py=$(py_cmd)
  if [ -z "$py" ] || [ ! -f "$CONFIG_PATH" ]; then
    printf '%s' "$default"
    return 0
  fi
  "$py" - "$CONFIG_PATH" "$expr" "$default" <<'PY' 2>/dev/null
import json, sys
path, expr, default = sys.argv[1], sys.argv[2], sys.argv[3]
try:
    data = json.load(open(path, encoding="utf-8"))
    cur = data
    for part in expr.split("."):
        cur = cur[part]
    if isinstance(cur, bool):
        print("true" if cur else "false")
    else:
        print(cur)
except Exception:
    print(default)
PY
}

json_set() {
  expr=$1
  value=$2
  py=$(py_cmd)
  if [ -z "$py" ]; then
    log_diag "Config write skipped: Python not available"
    return 0
  fi
  mkdir -p "$(dirname "$CONFIG_PATH")" 2>/dev/null
  "$py" - "$CONFIG_PATH" "$expr" "$value" <<'PY' 2>/dev/null
import json, os, sys
path, expr, raw = sys.argv[1], sys.argv[2], sys.argv[3]
try:
    if os.path.exists(path):
        with open(path, encoding="utf-8") as fh:
            data = json.load(fh)
    else:
        data = {}
    if raw.lower() == "true":
        value = True
    elif raw.lower() == "false":
        value = False
    else:
        try:
            value = int(raw)
        except ValueError:
            value = raw
    cur = data
    parts = expr.split(".")
    for part in parts[:-1]:
        cur = cur.setdefault(part, {})
    cur[parts[-1]] = value
    with open(path, "w", encoding="utf-8") as fh:
        json.dump(data, fh, ensure_ascii=False, indent=2)
except Exception:
    pass
PY
  return 0
}

rate_percent() {
  json_get "speech.rate_percent" "110"
}

backend_name() {
  if command -v say >/dev/null 2>&1; then
    printf 'say'
  elif command -v spd-say >/dev/null 2>&1; then
    printf 'spd-say'
  elif command -v espeak-ng >/dev/null 2>&1; then
    printf 'espeak-ng'
  elif command -v espeak >/dev/null 2>&1; then
    printf 'espeak'
  else
    printf 'none'
  fi
}

is_enabled() {
  [ "$(json_get enabled true)" = "true" ]
}

agent_default_enabled() {
  agent_value=$(json_get "agents.$AGENT_NAME.default_behavior" "__missing__")
  if [ "$AGENT_NAME" != "global" ] && [ "$agent_value" != "__missing__" ]; then
    [ "$agent_value" = "true" ]
    return $?
  fi
  [ "$(json_get default_behavior true)" = "true" ]
}

event_enabled() {
  event=$1
  [ "$(json_get "events.$event" true)" = "true" ]
}

state_path() {
  printf '%s/state.json' "$(dirname "$CONFIG_PATH")"
}

is_suppressed() {
  event=$1
  message=$2
  [ "$(json_get anti_spam.enabled true)" = "true" ] || return 1
  py=$(py_cmd)
  [ -n "$py" ] || return 1

  key="$EVENT_ID"
  [ -n "$key" ] || key="$event|$message"
  state=$(state_path)
  minimum=$(json_get anti_spam.minimum_interval_seconds 10)
  "$py" - "$state" "$key" "$minimum" <<'PY' 2>/dev/null
import json, os, sys, time
path, key, minimum = sys.argv[1], sys.argv[2], int(sys.argv[3])
now = time.time()
try:
    data = json.load(open(path, encoding="utf-8")) if os.path.exists(path) else {"last_notifications": {}}
    last = float(data.get("last_notifications", {}).get(key, 0))
    if now - last < minimum:
        print("suppressed")
    else:
        data.setdefault("last_notifications", {})[key] = now
        os.makedirs(os.path.dirname(path), exist_ok=True)
        json.dump(data, open(path, "w", encoding="utf-8"), indent=2)
        print("allowed")
except Exception:
    print("allowed")
PY
}

with_lock() {
  lock_dir="$(dirname "$CONFIG_PATH")/agent-voice-notifier.lock"
  timeout=$(json_get concurrency.lock_timeout_seconds 30)
  mode=$(json_get concurrency.mode sequential)
  if [ "$mode" != "sequential" ]; then
    "$@"
    return 0
  fi

  elapsed=0
  while ! mkdir "$lock_dir" 2>/dev/null; do
    if [ "$elapsed" -ge "$timeout" ]; then
      log_diag "Notification skipped: lock timeout after ${timeout}s"
      return 0
    fi
    sleep 1
    elapsed=$((elapsed + 1))
  done
  trap 'rmdir "$lock_dir" 2>/dev/null' EXIT INT TERM
  "$@"
  rmdir "$lock_dir" 2>/dev/null
  trap - EXIT INT TERM
  return 0
}

speak_text_unlocked() {
  message=$1
  rate=$(rate_percent)
  if [ "$AGENT_VOICE_NOTIFIER_DRY_RUN" = "1" ] || [ "$SYSTEM_VOICE_DRY_RUN" = "1" ] || [ "$NO_SPEAK" = "1" ]; then
    printf 'dry-run: %s\n' "$message"
    return 0
  fi
  if command -v say >/dev/null 2>&1; then
    say -r $((175 * rate / 100)) "$message" >/dev/null 2>&1
  elif command -v spd-say >/dev/null 2>&1; then
    spd-say -r $((rate - 100)) "$message" >/dev/null 2>&1
  elif command -v espeak-ng >/dev/null 2>&1; then
    espeak-ng -s $((175 * rate / 100)) "$message" >/dev/null 2>&1
  elif command -v espeak >/dev/null 2>&1; then
    espeak -s $((175 * rate / 100)) "$message" >/dev/null 2>&1
  else
    log_diag "No supported local TTS backend detected"
  fi
  return 0
}

speak_text() {
  with_lock speak_text_unlocked "$1"
}

notify() {
  event=$1
  shift
  message=$*
  is_enabled || return 0
  agent_default_enabled || return 0
  event_enabled "$event" || return 0
  [ -n "$message" ] || { log_diag "Notification skipped: empty message"; return 0; }
  suppression=$(is_suppressed "$event" "$message")
  [ "$suppression" = "suppressed" ] && return 0
  speak_text "$message"
  return 0
}

status() {
  printf 'enabled=%s\n' "$(json_get enabled true)"
  printf 'default_behavior=%s\n' "$(json_get default_behavior true)"
  printf 'agent=%s\n' "$AGENT_NAME"
  if agent_default_enabled; then printf 'agent_default_behavior=true\n'; else printf 'agent_default_behavior=false\n'; fi
  printf 'language=%s\n' "$(json_get language zh-TW)"
  printf 'voice=%s\n' "$(json_get voice auto)"
  printf 'rate_percent=%s\n' "$(rate_percent)"
  printf 'concurrency_mode=%s\n' "$(json_get concurrency.mode sequential)"
  printf 'lock_timeout_seconds=%s\n' "$(json_get concurrency.lock_timeout_seconds 30)"
  printf 'backend=%s\n' "$(backend_name)"
  printf 'config=%s\n' "$CONFIG_PATH"
}

while [ $# -gt 0 ]; do
  case "$1" in
    --config)
      CONFIG_PATH=$2
      shift 2
      ;;
    --agent)
      AGENT_NAME=$2
      shift 2
      ;;
    --event-id)
      EVENT_ID=$2
      shift 2
      ;;
    --no-speak)
      NO_SPEAK=1
      shift
      ;;
    *)
      break
      ;;
  esac
done

case "$1" in
  enable)
    json_set enabled true
    printf 'enabled=true\n'
    ;;
  disable)
    json_set enabled false
    printf 'enabled=false\n'
    ;;
  status|doctor)
    status
    ;;
  voices|choose-voice)
    printf 'voice selection is implemented in speak.ps1 on Windows; shell backend uses OS defaults.\n'
    ;;
  set-default)
    value=${2:-}
    if [ "$value" = "true" ] || [ "$value" = "false" ]; then
      json_set default_behavior "$value"
      printf 'default_behavior=%s\n' "$value"
    else
      printf 'Value must be true or false.\n'
    fi
    ;;
  test)
    event=${2:-complete}
    case "$event" in
      attention) notify attention "User attention is needed. Please confirm the next step." ;;
      failed) notify failed "Task failed. Manual inspection is needed." ;;
      *) notify complete "Voice notification test succeeded." ;;
    esac
    ;;
  attention|complete|failed)
    event=$1
    shift
    notify "$event" "$*"
    ;;
  install)
    mkdir -p "$(dirname "$CONFIG_PATH")" 2>/dev/null
    [ -f "$CONFIG_PATH" ] || json_set enabled true
    printf 'install complete: config=%s\n' "$CONFIG_PATH"
    ;;
  uninstall)
    printf 'uninstall is manual: remove this agent-voice-notifier directory or unlink copied integration files.\n'
    ;;
  *)
    printf 'usage: speak.sh [--config path] [--agent name] [--event-id id] attention|complete|failed "message"\n'
    printf '       speak.sh status|doctor|enable|disable|set-default true|false|test [attention|complete|failed]\n'
    ;;
esac

exit 0
