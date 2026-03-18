#!/bin/bash
# register-tmux-session.sh — Map Claude Code session IDs to tmux panes
# Called by Claude Code SessionStart hook.
#
# Writes to BOTH:
#   1. /tmp/claude-tmux-sessions/ (volatile, fast lookup)
#   2. $CLAUDE_DIR/tmux-session-registry.json (persistent, survives reboot)
#
# Hook config (settings.json):
#   "SessionStart": [{ "hooks": [{ "type": "command", "command": "/path/to/register-tmux-session.sh" }] }]

set -euo pipefail

CLAUDE_DIR="${CLAUDE_DIR:-$HOME/.claude}"

INPUT=$(cat)

SESSION_ID=$(echo "$INPUT" | jq -r '.session_id // empty' 2>/dev/null)
if [ -z "$SESSION_ID" ]; then
    exit 0
fi

if [ -z "${TMUX_PANE:-}" ] || [ -z "${TMUX:-}" ]; then
    exit 0
fi

TMUX_TARGET=$(tmux display-message -t "$TMUX_PANE" -p '#{session_name}:#{window_index}' 2>/dev/null)
if [ -z "$TMUX_TARGET" ]; then
    exit 0
fi

TMUX_SESSION=$(echo "$TMUX_TARGET" | cut -d: -f1)
TMUX_WINDOW=$(echo "$TMUX_TARGET" | cut -d: -f2)

# --- Layer 1: Volatile mapping ---
MAPPING_DIR="/tmp/claude-tmux-sessions"
mkdir -p "$MAPPING_DIR"
KEY=$(echo "$TMUX_TARGET" | tr ':' '_')
echo "$SESSION_ID" > "${MAPPING_DIR}/${KEY}"

# --- Layer 2: Persistent registry ---
REGISTRY="$CLAUDE_DIR/tmux-session-registry.json"
TIMESTAMP=$(date -u +"%Y-%m-%dT%H:%M:%SZ")

export SESSION_ID TMUX_SESSION TMUX_WINDOW TIMESTAMP CLAUDE_DIR

python3 << 'PYEOF'
import json, os, sys

claude_dir = os.environ.get("CLAUDE_DIR", os.path.expanduser("~/.claude"))
registry_path = os.path.join(claude_dir, "tmux-session-registry.json")
session_id = os.environ.get("SESSION_ID", "")
tmux_session = os.environ.get("TMUX_SESSION", "")
tmux_window = os.environ.get("TMUX_WINDOW", "")
timestamp = os.environ.get("TIMESTAMP", "")

if not session_id:
    sys.exit(0)

try:
    with open(registry_path) as f:
        reg = json.load(f)
except Exception:
    reg = {}

# Auto-detect JSONL session file location
jsonl_path = ""
search_dirs = [
    os.path.join(claude_dir, "projects"),
    os.path.join(claude_dir, "sessions"),
    claude_dir,
]
for d in search_dirs:
    if not os.path.isdir(d):
        continue
    for root, dirs, files in os.walk(d):
        candidate = os.path.join(root, f"{session_id}.jsonl")
        if os.path.isfile(candidate):
            jsonl_path = candidate
            break
    if jsonl_path:
        break

# Extract first user message as summary
summary = reg.get(session_id, {}).get("summary", "")
if not summary and jsonl_path and os.path.isfile(jsonl_path):
    try:
        with open(jsonl_path) as f:
            for line in f:
                d = json.loads(line)
                if d.get("type") == "user":
                    msg = d.get("message", {}).get("content", "")
                    if isinstance(msg, str) and len(msg) > 5:
                        summary = msg[:120].replace("\n", " ")
                        break
                    elif isinstance(msg, list):
                        for c in msg:
                            if isinstance(c, dict) and c.get("type") == "text" and len(c.get("text", "")) > 5:
                                summary = c["text"][:120].replace("\n", " ")
                                break
                        if summary:
                            break
    except Exception:
        pass

existing = reg.get(session_id, {})
reg[session_id] = {
    "tmux_session": tmux_session,
    "tmux_window": tmux_window,
    "registered_at": existing.get("registered_at", timestamp),
    "last_seen": timestamp,
    "summary": summary or existing.get("summary", ""),
    "active": True
}

tmp = registry_path + ".tmp"
with open(tmp, "w") as f:
    json.dump(reg, f, indent=2)
os.rename(tmp, registry_path)
PYEOF

exit 0
