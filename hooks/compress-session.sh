#!/bin/bash
# compress-session.sh — Save current session state for later resumption
# Creates a session anchor with task summary, modified files, decisions, and next steps.
#
# Usage: bash compress-session.sh [output_file]
#   Default output: $HOME/.claude/session-anchors/YYYY-MM-DD-HHMM.md

set -euo pipefail

OUTPUT_DIR="${CLAUDE_SESSION_ANCHORS:-$HOME/.claude/session-anchors}"
mkdir -p "$OUTPUT_DIR"

TIMESTAMP=$(date '+%Y-%m-%d %H:%M')
DATE_FILE=$(date '+%Y-%m-%d-%H%M')
OUTPUT_FILE="${1:-$OUTPUT_DIR/$DATE_FILE.md}"

# Colors
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}==========================================${NC}"
echo -e "${YELLOW}Session Compression${NC}"
echo -e "${BLUE}==========================================${NC}"

echo -e "${GREEN}Current task:${NC}"
read -r CURRENT_TASK

echo -e "${GREEN}Files modified (comma-separated):${NC}"
read -r FILES_MODIFIED

echo -e "${GREEN}Key decisions made:${NC}"
read -r DECISIONS

echo -e "${GREEN}Next steps:${NC}"
read -r NEXT_STEPS

# Create anchor block
ANCHOR_BLOCK="---
## Session Anchor [$TIMESTAMP]

### Intention
$CURRENT_TASK

### Files Modified
$FILES_MODIFIED

### Decisions
$DECISIONS

### Next Steps
$NEXT_STEPS
"

echo "$ANCHOR_BLOCK" > "$OUTPUT_FILE"

echo -e "${GREEN}Session anchor saved to $OUTPUT_FILE${NC}"
echo -e "${BLUE}==========================================${NC}"
echo -e "${YELLOW}Saved:${NC}"
echo "$ANCHOR_BLOCK"
