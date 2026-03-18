#!/bin/bash
# tmux-context-display.sh — Show Claude context % in tmux status bar with color coding
# Usage in tmux.conf:
#   set -g status-right "#(bash /path/to/tmux-context-display.sh) | %H:%M"

pct=$(cat /tmp/claude-context-pct 2>/dev/null)
if [[ -z "$pct" ]] || [[ "$pct" == "0" ]]; then
    echo "-"
    exit 0
fi

# Color thresholds (red -> orange -> yellow -> green)
if (( pct < 15 )); then
    echo "#[fg=colour196,bold]${pct}%%#[default]"
elif (( pct < 30 )); then
    echo "#[fg=colour208,bold]${pct}%%#[default]"
elif (( pct < 50 )); then
    echo "#[fg=colour226]${pct}%%#[default]"
elif (( pct < 70 )); then
    echo "#[fg=colour76]${pct}%%#[default]"
else
    echo "#[fg=colour46]${pct}%%#[default]"
fi
