#!/usr/bin/env bash
# Wallpapers.
# usage: wallpaper [picture|pick|next|reset|<mood>]
#   picture  use your own, e.g. wallpaper ~/Pictures/cat.jpg
#   pick     choose from a menu: the moods, and what is in ~/Pictures/Wallpapers
#   next     draw a new one
#   reset    back to the palette's own wallpaper
#   restore  set the last one again (runs at login)
set -euo pipefail

REPO="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"
STATE="${XDG_STATE_HOME:-$HOME/.local/state}/athena"
DATA="${XDG_DATA_HOME:-$HOME/.local/share}/athena"
THEME_JSON="$STATE/theme.json"
OUT="$STATE/wallpaper.png"
PATHFILE="$STATE/wallpaper.path"
CUSTOM="$STATE/wallpaper.custom"
LOCK="${XDG_CONFIG_HOME:-$HOME/.config}/hypr/hyprlock.conf"
PICTURES="${XDG_PICTURES_DIR:-$HOME/Pictures}/Wallpapers"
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
    # same picture on the lock screen (hyprlock wants # written as ##)
    if [ -f "$LOCK" ]; then
        local esc
        esc="$(printf '%s' "${img//\#/\#\#}" | sed 's/[&|\\]/\\&/g')"
        sed -i "s|^    path = .*|    path = $esc|" "$LOCK"
    fi
    # quickshell paints the background from wallpaper.path; swaybg is only a fallback
    if ! pgrep -u "$(id -u)" -x qs >/dev/null 2>&1 && command -v swaybg >/dev/null 2>&1; then
        pkill -u "$(id -u)" -x swaybg 2>/dev/null || true
        setsid swaybg -i "$img" -m fill >/dev/null 2>&1 &
    fi
}

own() {
    local img
    img="$(realpath -- "$1")"
    case "$(file -b --mime-type -- "$img")" in
        image/png|image/jpeg|image/webp) ;;
        *) echo "wallpaper: $1 is not a png, jpg or webp" >&2; exit 1 ;;
    esac
    mkdir -p "$STATE"
    printf '%s\n' "$img" > "$CUSTOM"
    apply "$img"
}

render() {
    local mood="$1" seed="$2"
    rm -f "$CUSTOM"
    python3 "$REPO/scripts/wallpaper.py" "$REPO/palette/$(theme_id).json" "$OUT" \
        --width "$W" --height "$H" --mood "$mood" --seed "$seed" >/dev/null
    printf '%s\n' "$mood" > "$STATE/wallpaper.mood"
}

case "${1:-restore}" in
    restore)
        if [ -f "$CUSTOM" ] && [ -f "$(cat "$CUSTOM")" ]; then apply "$(cat "$CUSTOM")"
        elif [ -s "$OUT" ]; then apply "$OUT"
        else apply "$DATA/wallpapers/$(theme_id).png"
        fi
        ;;
    reset)
        rm -f "$CUSTOM" "$OUT"
        apply "$DATA/wallpapers/$(theme_id).png"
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
        choice="$({
            printf '%s\n' "${MOODS[@]}"
            find -L "$PICTURES" -maxdepth 1 -type f -regextype egrep \
                -iregex '.*\.(png|jpe?g|webp)' -printf '%f\n' 2>/dev/null | sort
        } | wofi --show dmenu --prompt 'wallpaper')" || exit 0
        [ -n "$choice" ] || exit 0
        if [ -f "$PICTURES/$choice" ]; then
            own "$PICTURES/$choice"
        else
            render "$choice" "$RANDOM"
            apply "$OUT"
        fi
        ;;
    *)
        if printf '%s\n' "${MOODS[@]}" | grep -qx -- "$1"; then
            render "$1" "${2:-$RANDOM}"
            apply "$OUT"
        elif [ -f "$1" ]; then
            own "$1"
        else
            echo "wallpaper: no picture called $1" >&2
            echo "usage: wallpaper [picture|pick|next|reset|${MOODS[*]}]" >&2; exit 1
        fi
        ;;
esac
