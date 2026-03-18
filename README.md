# claude-tmux-persistence

Manage multiple Claude Code CLI sessions in tmux with persistent session tracking, musical notifications, and context-aware status bars.

## The Problem

When running 6-10 Claude Code sessions in parallel tmux windows, you need to know:
- **Which window finished** its task (without checking each one)
- **Session history** across reboots and reconnects
- **Context health** at a glance (how much context window remains)

## Features

### Musical Notifications (`pane-notify.sh`)
Each tmux window plays a unique musical note (C major scale: Do-Re-Mi-Fa-Sol-La-Si-Do) when Claude finishes a task. Background windows also get a cyan tab highlight and a desktop notification.

**Smart detection:** Only notifies when Claude is *truly done* (no pending tool calls), not on intermediate responses. Uses transcript parsing + de-duplication + throttling.

### Session Registry (`register-tmux-session.sh`)
Maps Claude Code session IDs to tmux panes in a persistent JSON registry. Survives reboots. Extracts the first user message as a summary for easy identification.

Two-layer storage:
- `/tmp/claude-tmux-sessions/` — volatile, fast lookup
- `~/.claude/tmux-session-registry.json` — persistent

### Context Display (`context-to-tmux.sh` + `tmux-context-display.sh`)
Shows remaining context window percentage in the tmux status bar with color coding:
- Green (70%+) -> Yellow (50%) -> Orange (30%) -> Red (<15%)

### Session Launcher (`tmux-claude-sessions.sh`)
Creates a tmux session with N windows, each split into Claude Code (left) and free shell (right). Customizable window names via environment variable.

### Session Compression (`compress-session.sh`)
Interactive tool to save session state (task, files modified, decisions, next steps) for later resumption.

## Installation

```bash
git clone https://github.com/benjaminbelaga/claude-tmux-persistence.git
cd claude-tmux-persistence
bash install.sh
```

### Requirements
- tmux 3.2+
- jq
- python3 (for sound generation)
- Claude Code CLI

### Optional
- `terminal-notifier` (macOS desktop notifications): `brew install terminal-notifier`
- `notify-send` (Linux desktop notifications): `sudo apt install libnotify-bin`

## Quick Start

```bash
# 1. Generate notification sounds
python3 sounds/generate-sounds.py ~/.claude/sounds

# 2. Create a tmux session with 5 Claude Code windows
bash scripts/tmux-claude-sessions.sh

# 3. Attach to the session
tmux attach -t claude
```

## Configuration

### Claude Code Hooks (settings.json)

Add to your `~/.claude/settings.json`:

```json
{
  "hooks": {
    "SessionStart": [
      {
        "hooks": [{ "type": "command", "command": "/path/to/hooks/register-tmux-session.sh" }]
      }
    ],
    "Stop": [
      {
        "hooks": [{ "type": "command", "command": "/bin/bash /path/to/hooks/pane-notify.sh" }]
      }
    ],
    "Notification": [
      {
        "hooks": [{ "type": "command", "command": "/bin/bash /path/to/hooks/pane-notify.sh" }]
      }
    ]
  }
}
```

See `examples/settings.json` for a complete example.

### tmux Configuration

Copy relevant sections from `examples/tmux.conf` to your `~/.tmux.conf`. Key sections:
- Cyan tab highlight + auto-reset on window switch
- Context percentage in status bar
- Alt+number window switching
- Vi-mode copy with system clipboard

### Environment Variables

| Variable | Default | Description |
|----------|---------|-------------|
| `CLAUDE_SOUNDS_DIR` | `~/.claude/sounds` | Sound files location |
| `CLAUDE_NOTIFY_VOICE` | `0` | Enable spoken window numbers (macOS only) |
| `CLAUDE_NOTIFY_THROTTLE` | `2` | Minimum seconds between notifications |
| `CLAUDE_TMUX_WINDOWS` | `URGENT,PROJECT-1,...` | Comma-separated window names |
| `CLAUDE_DIR` | `~/.claude` | Claude Code config directory |

### Note Mapping

| Window | Note | Frequency |
|--------|------|-----------|
| 1 | Do (C4) | 261 Hz |
| 2 | Re (D4) | 293 Hz |
| 3 | Mi (E4) | 329 Hz |
| 4 | Fa (F4) | 349 Hz |
| 5 | Sol (G4) | 392 Hz |
| 6 | La (A4) | 440 Hz |
| 7 | Si (B4) | 493 Hz |
| 8 | Do (C5) | 523 Hz |

Windows 9+ wrap around the scale.

## File Structure

```
claude-tmux-persistence/
├── README.md
├── LICENSE                          # MIT
├── install.sh                       # Installer
├── scripts/
│   ├── tmux-claude-sessions.sh      # Create multi-window tmux session
│   └── iterm-tmux-start.sh          # Smart auto-attach for terminal profiles
├── hooks/
│   ├── pane-notify.sh               # Musical notification on task completion
│   ├── register-tmux-session.sh     # Session ID <-> tmux pane mapping
│   ├── context-to-tmux.sh           # Write context % for tmux status bar
│   ├── tmux-context-display.sh      # Read context % with color coding
│   ├── session-start.sh             # Project/git info on session start
│   └── compress-session.sh          # Save session state for resumption
├── sounds/
│   └── generate-sounds.py           # Generate notification WAV files
└── examples/
    ├── tmux.conf                    # Example tmux configuration
    └── settings.json                # Example Claude Code hooks config
```

## How Notification Detection Works

The `pane-notify.sh` script solves a hard problem: detecting when Claude Code is *truly done* vs. pausing between tool calls. The approach:

1. **Hook source:** Registered on both `Stop` and `Notification` Claude Code hooks
2. **Continuation filter:** Skips when `stop_hook_active=true` (mid-continuation)
3. **Transcript parsing:** Reads the last 250KB of the JSONL transcript, finds the last `type:assistant` entry
4. **Tool-use check:** If the last assistant message contains `tool_use` blocks, Claude is mid-task -- skip
5. **Text check:** Only notify if the response has actual text content
6. **De-duplication:** Tracks the last notified assistant message UUID to prevent double-fires
7. **Throttle:** Maximum 1 notification per N seconds (configurable)
8. **Stale path workaround:** Auto-detects the newest `.jsonl` file if the provided path is stale

## Platform Support

| Feature | macOS | Linux |
|---------|-------|-------|
| Sound playback | afplay | paplay / aplay / pw-play |
| Desktop notifications | terminal-notifier | notify-send |
| Speech (voice) | say (built-in) | Not available |
| Clipboard | pbcopy | xclip / xsel |
| All other features | Full | Full |

## License

MIT
