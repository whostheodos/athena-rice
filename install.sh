#!/usr/bin/env bash
# Link the configs into ~/.config and apply a palette.
# Files that are already there get moved to a backup first.
#
#     ./install.sh            # keeps your palette, athena-night the first time
#     ./install.sh marble-dawn
set -euo pipefail

REPO="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}"
STATE="${XDG_STATE_HOME:-$HOME/.local/state}/athena"
BIN="${XDG_BIN_HOME:-$HOME/.local/bin}"
THEME="${1:-$("$REPO/scripts/theme.sh" current)}"
STAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP="$STATE/backup/$STAMP"

say() { printf '\033[1;33m> %s\033[0m\n' "$*"; }
warn() { printf '\033[1;31m! %s\033[0m\n' "$*" >&2; }

# move an existing path out of the way (unless it already points into the repo)
stash() {
    local path="$1" expected="${2:-}"
    [ -e "$path" ] || [ -L "$path" ] || return 0
    if [ -n "$expected" ] && [ -L "$path" ] && [ "$(readlink -f "$path")" = "$(readlink -f "$expected")" ]; then
        return 0
    fi
    mkdir -p "$BACKUP"
    local flat
    flat="$(printf '%s' "$path" | sed "s|^$HOME/||; s|^\.||; s|/|_|g")"
    mv "$path" "$BACKUP/$flat"
    echo "  backed up $path -> $BACKUP/$flat"
}

link() {
    local target="$1" source="$2"
    mkdir -p "$(dirname "$target")"
    stash "$target" "$source"
    ln -sfn "$source" "$target"
    echo "  linked $target -> $source"
}

FIRST_RUN=0
[ -f "$STATE/theme.json" ] || FIRST_RUN=1

say "backing up and linking configs"
# an old hyprland.conf would be used instead of hyprland.lua
stash "$CONFIG/hypr/hyprland.conf"

link "$CONFIG/hypr/hyprland.lua"   "$REPO/hypr/hyprland.lua"
link "$CONFIG/hypr/modules"        "$REPO/hypr/modules"
link "$CONFIG/hypr/hypridle.conf"  "$REPO/hypr/hypridle.conf"
link "$CONFIG/kitty/kitty.conf"    "$REPO/kitty/kitty.conf"
link "$CONFIG/wofi/config"         "$REPO/wofi/config"
link "$CONFIG/quickshell/athena"   "$REPO/quickshell"
link "$BIN/theme"                  "$REPO/scripts/theme.sh"
link "$BIN/wallpaper"              "$REPO/scripts/wallpaper.sh"

# these get written by `theme`, so back up the originals once
if [ "$FIRST_RUN" = 1 ]; then
    for f in gtk-3.0/settings.ini gtk-3.0/gtk.css gtk-4.0/settings.ini gtk-4.0/gtk.css \
             qt6ct/qt6ct.conf mako/config wofi/style.css wlogout/style.css \
             hypr/hyprlock.conf hypr/colors.lua btop/btop.conf \
             fastfetch/config.jsonc cava/config; do
        ([ -f "$CONFIG/$f" ] || [ -L "$CONFIG/$f" ]) && stash "$CONFIG/$f" ""
    done
fi

say "applying $THEME"
"$REPO/scripts/theme.sh" "$THEME"

say "checking packages"
missing=()
for bin in hyprland hyprctl hyprlock hypridle qs kitty wofi mako swaybg grim slurp \
           wl-copy cliphist brightnessctl playerctl jq \
           wlogout wf-recorder swappy notify-send; do
    command -v "$bin" >/dev/null 2>&1 || missing+=("$bin")
done
if [ ${#missing[@]} -gt 0 ]; then
    warn "missing: ${missing[*]}"
    warn "run ./bootstrap.sh (needs sudo) to install them"
fi

say "done"
cat <<EOF

  Log out and pick Hyprland at the login screen.
  Your other desktop is still there if you want to go back.

    SUPER + Return       terminal
    SUPER + D            launcher
    SUPER + Space        control centre
    SUPER + SHIFT + T    next palette
    SUPER + /            all keybinds
EOF
if [ -d "$BACKUP" ]; then
    printf '\n  Your old files are in %s\n' "$BACKUP"
fi
