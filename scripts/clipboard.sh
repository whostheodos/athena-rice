#!/usr/bin/env bash
# Pick something from the clipboard history (cliphist + wofi).
set -euo pipefail

if ! command -v cliphist >/dev/null 2>&1; then
    notify-send -a athena "cliphist missing" "run bootstrap.sh" 2>/dev/null || true
    exit 1
fi

# autostart runs the watchers, start them here if they died
if ! pgrep -u "$(id -u)" -f "cliphist store" >/dev/null 2>&1; then
    setsid wl-paste --type text --watch cliphist store >/dev/null 2>&1 &
    setsid wl-paste --type image --watch cliphist store >/dev/null 2>&1 &
fi

sel="$(cliphist list | wofi --show dmenu --prompt clipboard)" || exit 0
[ -n "$sel" ] || exit 0
printf '%s' "$sel" | cliphist decode | wl-copy
notify-send -a athena -i edit-paste -t 1800 "Copied from history" 2>/dev/null || true
