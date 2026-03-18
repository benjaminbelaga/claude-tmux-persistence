#!/bin/bash
# iterm-tmux-start.sh — Smart tmux auto-attach for terminal profiles
# Only attaches if NO other client is connected (prevents tab mirroring)
# Works with iTerm2, Alacritty, Kitty, or any terminal emulator.
#
# Usage: Set as your terminal profile's "Send text at start" or login command.
#   For iTerm2: Profile > General > Command > Login Shell > Send text at start: bash ~/path/to/iterm-tmux-start.sh

CLIENT_COUNT=$(tmux list-clients 2>/dev/null | wc -l | tr -d ' ')

if [ "$CLIENT_COUNT" = "0" ]; then
    # No client attached — safe to attach (first tab after boot)
    tmux attach 2>/dev/null || tmux
else
    # Already attached from another tab — just start a plain shell
    exec "${SHELL:-/bin/bash}" -l
fi
