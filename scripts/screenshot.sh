#!/usr/bin/env bash
# Screenshots, saved to Pictures/Screenshots and copied.
# usage: screenshot.sh [full|region|window]
set -euo pipefail

REPO="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"
DIR="${XDG_PICTURES_DIR:-$HOME/Pictures}/Screenshots"
mkdir -p "$DIR"
STAMP="$(date +%Y-%m-%d_%H-%M-%S)"
OUT="$DIR/athena-$STAMP.png"

notify() {
    command -v notify-send >/dev/null 2>&1 && \
        notify-send -a athena -i camera-photo -t 3500 "$@" >/dev/null 2>&1 || true
}

finish() {
    local file="$1"
    wl-copy --type image/png < "$file" 2>/dev/null || true
    notify "Screenshot saved" "$(basename "$file") · copied to clipboard"
}

case "${1:-full}" in
    full)
        grim "$OUT"
        finish "$OUT"
        ;;
    region)
        geom="$(slurp)" || exit 0
        [ -n "$geom" ] || exit 0
        python3 "$REPO/scripts/crop.py" "$geom" "$OUT"
        finish "$OUT"
        if command -v swappy >/dev/null 2>&1; then
            swappy -f "$OUT" >/dev/null 2>&1 || true
        fi
        ;;
    window)
        # focused window geometry via hyprctl
        geom="$(hyprctl activewindow -j | python3 -c '
import json,sys
w=json.load(sys.stdin)
if not w: sys.exit(1)
x,y=w["at"][0],w["at"][1]
w_,h_=w["size"][0],w["size"][1]
print(f"{x},{y} {w_}x{h_}")
')"
        [ -n "$geom" ] || exit 0
        python3 "$REPO/scripts/crop.py" "$geom" "$OUT"
        finish "$OUT"
        ;;
    *)
        echo "usage: screenshot.sh [full|region|window]" >&2
        exit 1
        ;;
esac
