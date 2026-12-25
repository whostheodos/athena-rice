#!/usr/bin/env bash
# Screen recording with wf-recorder.
# usage: record.sh [toggle|stop|start|region]
set -euo pipefail

DIR="${XDG_VIDEOS_DIR:-$HOME/Videos}/Recordings"
mkdir -p "$DIR"
PIDFILE="${XDG_RUNTIME_DIR:-/tmp}/athena-record.pid"

notify() {
    command -v notify-send >/dev/null 2>&1 && \
        notify-send -a athena -i media-record -t 3500 "$@" >/dev/null 2>&1 || true
}

running() { [ -f "$PIDFILE" ] && kill -0 "$(cat "$PIDFILE")" 2>/dev/null; }

stop() {
    if running; then
        local pid
        pid="$(cat "$PIDFILE")"
        kill -INT "$pid" 2>/dev/null || true
        # give it time to finish writing the mp4
        for _ in $(seq 1 30); do
            kill -0 "$pid" 2>/dev/null || break
            sleep 0.1
        done
        rm -f "$PIDFILE"
        notify "Recording stopped" "$DIR"
    else
        notify "Not recording" "nothing to stop"
    fi
}

start() {
    if running; then
        notify "Already recording" "press SUPER+SHIFT+R to stop"
        return 0
    fi
    command -v wf-recorder >/dev/null 2>&1 || { notify "wf-recorder missing" "run bootstrap.sh"; exit 1; }
    out="$DIR/athena-$(date +%Y-%m-%d_%H-%M-%S).mp4"
    if [ "${1:-}" = "region" ]; then
        geom="$(slurp)" || exit 0
        [ -n "$geom" ] || exit 0
        setsid wf-recorder -g "$geom" -f "$out" >/dev/null 2>&1 &
    else
        setsid wf-recorder -f "$out" >/dev/null 2>&1 &
    fi
    echo $! > "$PIDFILE"
    notify "Recording started" "$(basename "$out")"
}

case "${1:-toggle}" in
    toggle) running && stop || start ;;
    stop) stop ;;
    start) start ;;
    region) start region ;;
    *) echo "usage: record.sh [toggle|stop|start|region]" >&2; exit 1 ;;
esac
