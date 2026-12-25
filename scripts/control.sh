#!/usr/bin/env bash
# Open or close the control centre in the running shell.
# usage: control.sh [toggle|open|close|theme]
set -euo pipefail

CMD="${1:-toggle}"
REPO="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"
case "$CMD" in
    toggle) TARGET="toggleControl" ;;
    open)   TARGET="openControl" ;;
    close)  TARGET="closeControl" ;;
    theme)  TARGET="nextTheme" ;;
    *)      TARGET="$CMD" ;;
esac

if qs -c athena ipc call athena "$TARGET" >/dev/null 2>&1; then
    exit 0
fi

# lock, so pressing the key twice doesn't start two bars
LOCKFILE="${XDG_RUNTIME_DIR:-/tmp}/athena-control.lock"
exec 9>"$LOCKFILE"
flock 9

if qs -c athena ipc call athena "$TARGET" >/dev/null 2>&1; then
    exit 0
fi

if qs list -c athena 2>/dev/null | grep -q '^Instance '; then
    qs -c athena ipc call athena "$TARGET"
    exit $?
fi

if [ "$CMD" = "close" ]; then
    exit 0
fi

# not running: start it, then ask again
setsid "$REPO/scripts/bar.sh" >/dev/null 2>&1 &
for _ in $(seq 1 20); do
    sleep 0.15
    if qs -c athena ipc call athena "$TARGET" >/dev/null 2>&1; then
        exit 0
    fi
done
