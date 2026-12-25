#!/usr/bin/env bash
# Switch the palette everywhere.
# usage: theme <athena-night|bronze-aegis|marble-dawn|cycle|current>
set -euo pipefail

REPO="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"
STATE="${XDG_STATE_HOME:-$HOME/.local/state}/athena"
DATA="${XDG_DATA_HOME:-$HOME/.local/share}/athena"
THEMES=(athena-night bronze-aegis marble-dawn)

current() {
    [ -f "$STATE/theme.json" ] && python3 -c 'import json,sys;print(json.load(open(sys.argv[1]))["id"])' "$STATE/theme.json" || echo athena-night
}

case "${1:-current}" in
    current) current; exit 0 ;;
    cycle)
        cur="$(current)"
        next="${THEMES[0]}"
        for i in "${!THEMES[@]}"; do
            if [ "${THEMES[$i]}" = "$cur" ]; then next="${THEMES[$(((i + 1) % ${#THEMES[@]}))]}"; fi
        done
        TARGET="$next"
        ;;
    ""|-h|--help)
        echo "usage: theme <${THEMES[*]}|cycle|current>"; exit 0 ;;
    *) TARGET="$1" ;;
esac

if [ ! -f "$REPO/palette/$TARGET.json" ]; then
    echo "theme: no such theme '$TARGET' (have: ${THEMES[*]})" >&2
    exit 1
fi

python3 "$REPO/palette/gen.py" "$TARGET"
"$REPO/scripts/wallpaper.sh" restore

MODE=$(python3 -c 'import json,sys;print(json.load(open(sys.argv[1]))["mode"])' "$STATE/theme.json")
GTK=$(python3 -c 'import json,sys;print(json.load(open(sys.argv[1]))["gtk_theme"])' "$STATE/theme.json")
ICONS=$(python3 -c 'import json,sys;print(json.load(open(sys.argv[1]))["icons"])' "$STATE/theme.json")
SCHEME="prefer-dark"; [ "$MODE" = light ] && SCHEME="prefer-light"
WALL="$DATA/wallpapers/$TARGET.png"

# GTK / icons / cursor (affects newly started apps)
if command -v gsettings >/dev/null 2>&1; then
    gsettings set org.gnome.desktop.interface gtk-theme "$GTK" 2>/dev/null || true
    gsettings set org.gnome.desktop.interface icon-theme "$ICONS" 2>/dev/null || true
    gsettings set org.gnome.desktop.interface color-scheme "$SCHEME" 2>/dev/null || true
    gsettings set org.gnome.desktop.interface font-name "Inter 10.5" 2>/dev/null || true
fi

# Hyprland: reload config + wallpaper
if command -v hyprctl >/dev/null 2>&1 && hyprctl version >/dev/null 2>&1; then
    hyprctl reload >/dev/null
    # the quickshell bar paints the wallpaper; swaybg is a fallback if it is absent
    if ! pgrep -u "$(id -u)" -x qs >/dev/null 2>&1 && command -v swaybg >/dev/null 2>&1 && [ -f "$WALL" ]; then
        pkill -u "$(id -u)" -x swaybg 2>/dev/null || true
        setsid swaybg -i "$WALL" -m fill >/dev/null 2>&1 &
    fi
    GOLD=$(python3 -c 'import json,sys;print(json.load(open(sys.argv[1]))["colors"]["gold"])' "$STATE/theme.json")
    NAME=$(python3 -c 'import json,sys;print(json.load(open(sys.argv[1]))["name"])' "$STATE/theme.json")
    hyprctl notify -1 2500 "rgb(${GOLD#\#})" "Theme → $NAME" >/dev/null 2>&1 || true
fi

# open terminals and btop reload their colours
pkill -USR1 -x kitty 2>/dev/null || true
pkill -USR2 -x btop 2>/dev/null || true

# notifications daemon
if command -v makoctl >/dev/null 2>&1; then
    makoctl reload 2>/dev/null || { pkill -x mako 2>/dev/null || true; setsid mako >/dev/null 2>&1 & }
fi

echo "theme: $(python3 -c 'import json,sys;print(json.load(open(sys.argv[1]))["name"])' "$STATE/theme.json")"
