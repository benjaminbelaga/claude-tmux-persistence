#!/usr/bin/env bash
set -euo pipefail

# pane-notify.sh v6.1.0 — Portable
# "Claude is truly done" detection for tmux musical notifications.
#
# Features:
# - Scans backwards for last `type:assistant` in transcript
# - De-duplicates via assistant UUID
# - Works around stale transcript_path (macOS bug #8564)
# - Throttle: max 1 notification per 2 seconds
# - stop_hook_active=true -> skip (avoid continuation loops)
#
# Hook config (settings.json):
#   "Stop": [{ "hooks": [{ "type": "command", "command": "/path/to/pane-notify.sh" }] }],
#   "Notification": [{ "hooks": [{ "type": "command", "command": "/path/to/pane-notify.sh" }] }]

INPUT="$(cat)"

# ---- Parse hook JSON ----
HOOK_EVENT="$(jq -r '.hook_event_name // empty' <<<"$INPUT" 2>/dev/null || true)"
SESSION_ID="$(jq -r '.session_id // empty' <<<"$INPUT" 2>/dev/null || true)"
TRANSCRIPT_PATH_RAW="$(jq -r '.transcript_path // empty' <<<"$INPUT" 2>/dev/null || true)"
STOP_HOOK_ACTIVE="$(jq -r '.stop_hook_active // false' <<<"$INPUT" 2>/dev/null || echo false)"

if [[ "$HOOK_EVENT" != "Stop" && "$HOOK_EVENT" != "Notification" ]]; then
  exit 0
fi

# Skip Stop continuation loops
if [[ "$HOOK_EVENT" == "Stop" && "$STOP_HOOK_ACTIVE" == "true" ]]; then
  exit 0
fi

# ---- Config ----
SOUNDS_DIR="${CLAUDE_SOUNDS_DIR:-$HOME/.claude/sounds}"
VOICE_ENABLED="${CLAUDE_NOTIFY_VOICE:-0}"
THROTTLE_SECONDS="${CLAUDE_NOTIFY_THROTTLE:-2}"
STATE_DIR="${TMPDIR:-/tmp}/claude-pane-notify"
mkdir -p "$STATE_DIR"

# ---- Sound playback (portable) ----
play_sound() {
  local file="$1"
  if [[ ! -f "$file" ]]; then return; fi

  if command -v afplay &>/dev/null; then
    # macOS
    afplay "$file" &
  elif command -v paplay &>/dev/null; then
    # PulseAudio (Linux)
    paplay "$file" &
  elif command -v aplay &>/dev/null; then
    # ALSA (Linux)
    aplay -q "$file" &
  elif command -v pw-play &>/dev/null; then
    # PipeWire (Linux)
    pw-play "$file" &
  fi
}

# ---- tmux context ----
if [ -n "${TMUX:-}" ]; then
  WINDOW_INDEX=$(tmux display-message -p '#{window_index}' 2>/dev/null || echo "1")
  PANE_INDEX=$(tmux display-message -p '#{pane_index}' 2>/dev/null || echo "0")
  SESSION_NAME=$(tmux display-message -p '#{session_name}' 2>/dev/null || echo "?")
  WINDOW_ACTIVE=$(tmux display-message -p '#{window_active}' 2>/dev/null || echo "0")
  PANE_ACTIVE=$(tmux display-message -p '#{pane_active}' 2>/dev/null || echo "0")
  SESSION_ATTACHED=$(tmux display-message -p '#{session_attached}' 2>/dev/null || echo "0")
else
  WINDOW_INDEX="1"; PANE_INDEX="0"; SESSION_NAME="standalone"
  WINDOW_ACTIVE="1"; PANE_ACTIVE="1"; SESSION_ATTACHED="1"
fi

PROJECT=$(basename "$(pwd)")
IS_FOCUSED=false
if [[ "$PANE_ACTIVE" == "1" && "$WINDOW_ACTIVE" == "1" && "$SESSION_ATTACHED" == "1" ]]; then
  IS_FOCUSED=true
fi

# ---- Note mapping (window 1->Do, 2->Re, ..., 8->Do2) ----
NOTE_NUM=$(( ((WINDOW_INDEX - 1) % 8) + 1 ))

# ---- Throttle ----
should_throttle() {
  local now last ts_file
  ts_file="$STATE_DIR/${SESSION_ID}.last_ts"
  now=$(date +%s)
  last=$(cat "$ts_file" 2>/dev/null || echo "0")
  if (( now - last < THROTTLE_SECONDS )); then
    return 0  # yes, throttle
  fi
  echo "$now" > "$ts_file"
  return 1  # no, proceed
}

# ---- Play sound + highlight ----
do_notify() {
  # Sound
  local note_file="$SOUNDS_DIR/note-${NOTE_NUM}.wav"
  if [[ -f "$note_file" ]]; then
    play_sound "$note_file"
    if [[ "$VOICE_ENABLED" == "1" ]]; then
      local speech="$SOUNDS_DIR/speech/fr-${NOTE_NUM}.aiff"
      [[ -f "$speech" ]] && (sleep 0.4; play_sound "$speech") &
    fi
  else
    # Fallback: system bell
    if command -v afplay &>/dev/null; then
      afplay /System/Library/Sounds/Glass.aiff &
    else
      printf '\a'
    fi
  fi

  # Cyan tab highlight (only if not focused)
  if [[ "$IS_FOCUSED" == "false" && -n "${TMUX:-}" ]]; then
    tmux set-window-option -t "${SESSION_NAME}:${WINDOW_INDEX}" \
      window-status-format \
      "#[fg=colour234,bg=colour51]#[fg=colour232,bg=colour51,bold] #I #W #[fg=colour51,bg=colour234]" \
      2>/dev/null || true
  fi

  # Desktop notification (only if not focused)
  if [[ "$IS_FOCUSED" == "false" ]]; then
    if command -v terminal-notifier &>/dev/null; then
      # macOS (terminal-notifier)
      terminal-notifier \
        -title "Claude -- Window $WINDOW_INDEX" \
        -subtitle "$PROJECT" \
        -message "Task finished" \
        -group "claude-$SESSION_NAME-$WINDOW_INDEX" \
        -execute "tmux select-window -t '$SESSION_NAME:$WINDOW_INDEX' 2>/dev/null; tmux select-pane -t '$SESSION_NAME:$WINDOW_INDEX.$PANE_INDEX' 2>/dev/null" \
        &>/dev/null &
    elif command -v notify-send &>/dev/null; then
      # Linux (libnotify)
      notify-send "Claude -- Window $WINDOW_INDEX" "Task finished in $PROJECT" &
    fi
  fi
}

# ---- Transcript: pick best file (workaround stale path bug) ----
pick_transcript() {
  local p="$TRANSCRIPT_PATH_RAW"
  [[ -n "$p" ]] || { echo ""; return; }
  local dir
  dir=$(dirname "$p")

  if [[ ! -f "$p" ]]; then
    ls -t "$dir"/*.jsonl 2>/dev/null | head -1 || true
    return
  fi

  local newest
  newest=$(ls -t "$dir"/*.jsonl 2>/dev/null | head -1 || true)
  if [[ -n "$newest" && "$newest" != "$p" ]]; then
    local m_new m_old
    # Portable stat: try GNU stat first, then macOS stat
    if stat --version &>/dev/null 2>&1; then
      m_new=$(stat -c %Y "$newest" 2>/dev/null || echo 0)
      m_old=$(stat -c %Y "$p" 2>/dev/null || echo 0)
    else
      m_new=$(stat -f %m "$newest" 2>/dev/null || echo 0)
      m_old=$(stat -f %m "$p" 2>/dev/null || echo 0)
    fi
    if (( m_new > m_old )); then
      echo "$newest"
      return
    fi
  fi
  echo "$p"
}

# ---- Extract last assistant message metadata ----
check_last_assistant() {
  python3 - "$1" <<'PYEOF'
import json, os, sys

path = sys.argv[1] if len(sys.argv) > 1 else ""
if not path or not os.path.isfile(path):
    sys.exit(0)

# Read last 250KB (enough to find last assistant message)
max_bytes = 250_000
with open(path, 'rb') as f:
    f.seek(0, os.SEEK_END)
    size = f.tell()
    start = max(0, size - max_bytes)
    f.seek(start)
    data = f.read().decode('utf-8', 'replace')

last = None
for line in reversed(data.splitlines()):
    line = line.strip()
    if not line:
        continue
    try:
        obj = json.loads(line)
    except Exception:
        continue
    if obj.get('type') == 'assistant':
        last = obj
        break

if not last:
    sys.exit(0)

msg = last.get('message') or {}
content = msg.get('content') or []

has_tool_use = 0
has_text = 0
for block in content:
    if isinstance(block, dict):
        t = block.get('type')
        if t == 'tool_use':
            has_tool_use = 1
        elif t == 'text' and (block.get('text') or '').strip():
            has_text = 1

uuid = last.get('uuid') or ''
print(f"{uuid}\t{has_tool_use}\t{has_text}")
PYEOF
}

# ---- Main routing ----

# Notification hook: fire on permission_prompt (user attention needed)
if [[ "$HOOK_EVENT" == "Notification" ]]; then
  if should_throttle; then exit 0; fi
  do_notify
  exit 0
fi

# Stop hook: check transcript to see if Claude is truly done
TRANSCRIPT=$(pick_transcript)
[[ -n "$TRANSCRIPT" ]] || exit 0

META=$(check_last_assistant "$TRANSCRIPT" || true)
[[ -n "$META" ]] || exit 0

IFS=$'\t' read -r UUID HAS_TOOL HAS_TEXT <<<"$META"

# If last assistant message has tool_use -> Claude is mid-task
[[ "$HAS_TOOL" == "1" ]] && exit 0

# If no text blocks -> not a real response, skip
[[ "$HAS_TEXT" == "1" ]] || exit 0

# De-duplicate: don't notify twice for same assistant message
SEEN_FILE="$STATE_DIR/${SESSION_ID}.seen"
LAST_SEEN=$(cat "$SEEN_FILE" 2>/dev/null || true)
if [[ -n "$UUID" && "$UUID" == "$LAST_SEEN" ]]; then
  exit 0
fi
[[ -n "$UUID" ]] && echo "$UUID" > "$SEEN_FILE"

# Throttle
if should_throttle; then exit 0; fi

# All checks passed -> Claude is truly done
do_notify
exit 0
