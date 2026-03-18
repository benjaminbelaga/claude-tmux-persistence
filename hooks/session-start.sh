#!/bin/bash
# session-start.sh — Claude Code SessionStart hook
# Displays project context and git info on session start.
#
# Hook config (settings.json):
#   "SessionStart": [{ "hooks": [{ "type": "command", "command": "/path/to/session-start.sh" }] }]

set -euo pipefail

G='\033[0;32m' Y='\033[1;33m' B='\033[0;34m' NC='\033[0m'

# Project context
PROJECT=$(basename "$(pwd)")
echo -e "  ${B}Project:${NC} $PROJECT"

if git rev-parse --git-dir >/dev/null 2>&1; then
    BRANCH=$(git branch --show-current 2>/dev/null || echo "detached")
    CHANGES=$(git status --porcelain 2>/dev/null | wc -l | tr -d ' ')
    echo -e "  ${B}Branch:${NC} ${G}$BRANCH${NC}"
    [[ "$CHANGES" != "0" ]] && echo -e "  ${Y}Uncommitted: $CHANGES files${NC}"
fi

# Clean stale session files
rm -f /tmp/claude-session-repos*.txt 2>/dev/null || true

exit 0
