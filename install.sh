#!/bin/bash
# install.sh — Install claude-tmux-persistence
# Sets up hooks, generates sounds, and configures symlinks.
#
# Usage:
#   bash install.sh              # Install to ~/.claude-tmux-persistence
#   bash install.sh /custom/path # Install to custom location
#   CLAUDE_DIR=~/.config/claude bash install.sh  # Custom Claude Code config dir

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
INSTALL_DIR="${1:-$HOME/claude-tmux-persistence}"
CLAUDE_DIR="${CLAUDE_DIR:-$HOME/.claude}"
SOUNDS_DIR="${CLAUDE_SOUNDS_DIR:-$CLAUDE_DIR/sounds}"

G='\033[0;32m' Y='\033[1;33m' B='\033[0;34m' R='\033[0;31m' NC='\033[0m'

echo -e "${B}========================================${NC}"
echo -e "${B}  claude-tmux-persistence installer${NC}"
echo -e "${B}========================================${NC}"
echo ""

# ---- Check dependencies ----
echo -e "${B}Checking dependencies...${NC}"

MISSING=()
for cmd in tmux jq python3; do
    if ! command -v "$cmd" &>/dev/null; then
        MISSING+=("$cmd")
    fi
done

if [ ${#MISSING[@]} -gt 0 ]; then
    echo -e "${R}Missing required dependencies: ${MISSING[*]}${NC}"
    echo ""
    if [[ "$(uname)" == "Darwin" ]]; then
        echo "  Install with: brew install ${MISSING[*]}"
    else
        echo "  Install with your package manager (apt, dnf, pacman, etc.)"
    fi
    exit 1
fi

echo -e "  ${G}All dependencies found${NC}"

# ---- Check optional dependencies ----
if [[ "$(uname)" == "Darwin" ]]; then
    if ! command -v terminal-notifier &>/dev/null; then
        echo -e "  ${Y}Optional: terminal-notifier not found (macOS desktop notifications)${NC}"
        echo -e "  ${Y}  Install with: brew install terminal-notifier${NC}"
    fi
else
    if ! command -v notify-send &>/dev/null; then
        echo -e "  ${Y}Optional: notify-send not found (Linux desktop notifications)${NC}"
        echo -e "  ${Y}  Install with: sudo apt install libnotify-bin${NC}"
    fi
fi

# ---- Install files ----
echo ""
echo -e "${B}Installing to $INSTALL_DIR...${NC}"

if [[ "$SCRIPT_DIR" != "$INSTALL_DIR" ]]; then
    mkdir -p "$INSTALL_DIR"
    cp -r "$SCRIPT_DIR/scripts" "$INSTALL_DIR/"
    cp -r "$SCRIPT_DIR/hooks" "$INSTALL_DIR/"
    cp -r "$SCRIPT_DIR/sounds" "$INSTALL_DIR/"
    cp -r "$SCRIPT_DIR/examples" "$INSTALL_DIR/"
    echo -e "  ${G}Files copied${NC}"
else
    echo -e "  ${G}Running from install directory${NC}"
fi

# Make scripts executable
chmod +x "$INSTALL_DIR"/scripts/*.sh
chmod +x "$INSTALL_DIR"/hooks/*.sh
chmod +x "$INSTALL_DIR"/sounds/generate-sounds.py
echo -e "  ${G}Scripts made executable${NC}"

# ---- Generate sounds ----
echo ""
echo -e "${B}Generating notification sounds...${NC}"
mkdir -p "$SOUNDS_DIR"
python3 "$INSTALL_DIR/sounds/generate-sounds.py" "$SOUNDS_DIR"
echo -e "  ${G}Sounds generated in $SOUNDS_DIR${NC}"

# ---- Create state directories ----
mkdir -p /tmp/claude-tmux-sessions
mkdir -p "${TMPDIR:-/tmp}/claude-pane-notify"
echo -e "  ${G}State directories created${NC}"

# ---- Print configuration instructions ----
echo ""
echo -e "${B}========================================${NC}"
echo -e "${G}Installation complete!${NC}"
echo -e "${B}========================================${NC}"
echo ""
echo -e "${Y}Next steps:${NC}"
echo ""
echo "1. Add hooks to your Claude Code settings.json:"
echo "   (Usually at ~/.claude/settings.json)"
echo ""
echo "   See examples/settings.json for the full configuration."
echo "   Key paths to update:"
echo "     $INSTALL_DIR/hooks/session-start.sh"
echo "     $INSTALL_DIR/hooks/register-tmux-session.sh"
echo "     $INSTALL_DIR/hooks/pane-notify.sh"
echo ""
echo "2. Add tmux config (optional):"
echo "   Copy relevant sections from examples/tmux.conf to ~/.tmux.conf"
echo ""
echo "3. Start a tmux session with Claude Code windows:"
echo "   bash $INSTALL_DIR/scripts/tmux-claude-sessions.sh"
echo ""
echo "4. Environment variables (optional):"
echo "   CLAUDE_SOUNDS_DIR    - Sound files location (default: ~/.claude/sounds)"
echo "   CLAUDE_NOTIFY_VOICE  - Enable voice (0/1, default: 0)"
echo "   CLAUDE_NOTIFY_THROTTLE - Seconds between notifications (default: 2)"
echo "   CLAUDE_TMUX_WINDOWS  - Comma-separated window names"
echo "   CLAUDE_DIR           - Claude Code config directory (default: ~/.claude)"
echo ""
