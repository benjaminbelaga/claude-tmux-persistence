#!/bin/bash
# context-to-tmux.sh — Write Claude context percentage to a file for tmux status bar
# Called by Claude Code hooks (any hook that includes context_window data).
#
# Hook config (settings.json):
#   Can be added to any hook event. Reads context_window.remaining_percentage from stdin JSON.

input=$(cat)
remaining=$(echo "$input" | jq -r '.context_window.remaining_percentage // empty' 2>/dev/null)

if [[ -n "$remaining" ]]; then
    printf "%.0f" "$remaining" > /tmp/claude-context-pct
fi
