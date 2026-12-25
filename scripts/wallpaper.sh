#!/usr/bin/env bash
# Wallpapers.
# usage: wallpaper.sh [restore|next|pick|<mood>]
#   restore  re-apply the current theme's wallpaper
#   next     draw a new one
#   pick     choose a mood from a wofi menu
set -euo pipefail

REPO="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"
STATE="${XDG_STATE_HOME:-$HOME/.local/state}/athena"
DATA="${XDG_DATA_HOME:-$HOME/.local/share}/athena"
THEME_JSON="$STATE/theme.json"
OUT="$STATE/wallpaper.png"
PATHFILE="$STATE/wallpaper.path"
# change these for a bigger screen
W=1920
H=1080
MOODS=(classic eclipse twilight horizon)

theme_id() {
    if [ -f "$THEME_JSON" ]; then
        python3 -c 'import json,sys;print(json.load(open(sys.argv[1]))["id"])' "$THEME_JSON"
    else
        echo "athena-night"
    fi
}

apply() {
    local img="$1"
    [ -f "$img" ] || { echo "wallpaper: missing $img" >&2; return 1; }
    mkdir -p "$STATE"
    printf '%s\n' "$img" > "$PATHFILE"
    # quickshell paints the background from wallpaper.path; swaybg is only a fallback
    if ! pgrep -u "$(id -u)" -x qs >/dev/null 2>&1 && command -v swaybg >/dev/null 2>&1; then
        pkill -u "$(id -u)" -x swaybg 2>/dev/null || true
        setsid swaybg -i "$img" -m fill >/dev/null 2>&1 &
    fi
}

render() {
    local mood="$1" seed="$2"
    python3 "$REPO/scripts/wallpaper.py" "$REPO/palette/$(theme_id).json" "$OUT" \
        --width "$W" --height "$H" --mood "$mood" --seed "$seed" >/dev/null
    printf '%s\n' "$mood" > "$STATE/wallpaper.mood"
}

case "${1:-restore}" in
    restore)
        if [ -f "$OUT" ] && [ -s "$OUT" ]; then apply "$OUT"
        else apply "$DATA/wallpapers/$(theme_id).png"
        fi
        ;;
    next)
        mood="${MOODS[$((RANDOM % ${#MOODS[@]}))]}"
        render "$mood" "$RANDOM"
        apply "$OUT"
        ;;
    pick)
        if ! command -v wofi >/dev/null 2>&1; then
            echo "wallpaper: wofi not installed" >&2; exit 1
        fi
        choice="$(printf '%s\n' "${MOODS[@]}" | wofi --show dmenu --prompt 'wallpaper')" || exit 0
        [ -n "$choice" ] || exit 0
        render "$choice" "$RANDOM"
        apply "$OUT"
        ;;
    *)
        if printf '%s\n' "${MOODS[@]}" | grep -qx -- "$1"; then
            render "$1" "${2:-$RANDOM}"
            apply "$OUT"
        else
            echo "usage: wallpaper.sh [restore|next|pick|${MOODS[*]}]" >&2; exit 1
        fi
        ;;
esac
