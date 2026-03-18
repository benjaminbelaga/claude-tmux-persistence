#!/bin/bash
# tmux-claude-sessions.sh — Create a tmux session with Claude Code windows
# Each window is split: left = Claude Code, right = free shell
#
# Usage: bash tmux-claude-sessions.sh [session_name] [window_count]
#   session_name: tmux session name (default: "claude")
#   window_count: number of windows to create (default: 5)

set -euo pipefail

SESSION="${1:-claude}"
WINDOW_COUNT="${2:-5}"

# Default window names (override via CLAUDE_TMUX_WINDOWS env var, comma-separated)
DEFAULT_NAMES="URGENT,PROJECT-1,PROJECT-2,PROJECT-3,MISC"
IFS=',' read -ra WINDOW_NAMES <<< "${CLAUDE_TMUX_WINDOWS:-$DEFAULT_NAMES}"

# Kill existing session if any
tmux kill-session -t "$SESSION" 2>/dev/null || true

for i in $(seq 1 "$WINDOW_COUNT"); do
    NAME="${WINDOW_NAMES[$((i-1))]:-Window-$i}"

    if [ "$i" -eq 1 ]; then
        tmux new-session -d -s "$SESSION" -n "$NAME" -c "$HOME"
    else
        tmux new-window -t "$SESSION" -n "$NAME" -c "$HOME"
    fi

    tmux split-window -h -t "$SESSION:$i" -c "$HOME"
    tmux send-keys -t "$SESSION:$i.1" "echo '--- $NAME ---'; echo 'claude'" Enter
    tmux send-keys -t "$SESSION:$i.2" "echo '--- SHELL ---'" Enter
    tmux select-pane -t "$SESSION:$i.1"
done

# Go back to window 1
tmux select-window -t "$SESSION:1"

echo ""
echo "--- SESSION '$SESSION' READY ---"
echo ""
echo "  tmux attach -t $SESSION"
echo ""
echo "  Each window:"
echo "  +----------------+----------------+"
echo "  | CLAUDE CODE    | FREE SHELL     |"
echo "  | (left pane)    | (right pane)   |"
echo "  +----------------+----------------+"
echo ""
echo "  Alt+1-$WINDOW_COUNT     -> switch window"
echo "  Alt+Left/Right  -> switch pane"
echo "  Ctrl+A, z       -> zoom pane (fullscreen toggle)"
echo ""
