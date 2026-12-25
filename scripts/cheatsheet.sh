#!/usr/bin/env bash
# Show the current keybinds in a floating terminal.
set -euo pipefail

TMP="${XDG_RUNTIME_DIR:-/tmp}/athena-keybinds.txt"

if command -v hyprctl >/dev/null 2>&1 && hyprctl version >/dev/null 2>&1; then
    hyprctl binds -j | python3 -c '
import json, sys
binds = json.load(sys.stdin)
rows = []
for b in binds:
    if not b.get("description"):
        continue
    mods = (b.get("modmask") or 0)
    keys = []
    if mods & 64: keys.append("SUPER")
    if mods & 4:  keys.append("CTRL")
    if mods & 1:  keys.append("SHIFT")
    if mods & 8:  keys.append("ALT")
    key = b.get("key", "")
    combo = " + ".join(keys + [key])
    combo = combo.replace("mouse_down", "scroll↓").replace("mouse_up", "scroll↑")
    combo = combo.replace("slash", "/")
    rows.append((combo, b["description"]))
rows.sort(key=lambda r: (len(r[0].split(" + ")), r[0]))
width = max((len(c) for c, _ in rows), default=10)
lines = ["  ΑΘΗΝΑ · keybinds", "  " + "─" * (width + 26), ""]
for combo, desc in rows:
    lines.append(f"  {combo:<{width}}   {desc}")
lines += ["", "  SUPER + SHIFT + T cycles the palette.", ""]
open(sys.argv[1], "w").write("\n".join(lines))
' "$TMP"
else
    cat > "$TMP" <<'EOF'
  ΑΘΗΝΑ · keybinds
  ──────────────────────────────

  SUPER + Return        terminal
  SUPER + R / D         launcher
  SUPER + Q             close window
  SUPER + H/J/K/L       focus left/down/up/right
  SUPER + CTRL + HJKL   move window
  SUPER + 1..0          switch workspace
  SUPER + SHIFT + 1..0  move window to workspace
  SUPER + F             fullscreen
  SUPER + V             float
  SUPER + S             scratchpad
  SUPER + Space         control centre
  SUPER + /             this cheatsheet
  SUPER + Escape        lock
  SUPER + SHIFT + T     cycle theme
  SUPER + SHIFT + E     power menu
  PRINT                 screenshot
  SUPER + SHIFT + S     region screenshot
  SUPER + SHIFT + R     record screen
  SUPER + SHIFT + V     clipboard history
EOF
fi

if command -v kitty >/dev/null 2>&1; then
    setsid kitty --class athena-cheatsheet --title "Athena · keybinds" \
        -o font_size=12 -o background_opacity=0.92 \
        -e less -R "$TMP" >/dev/null 2>&1 &
else
    cat "$TMP"
fi
