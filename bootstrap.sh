#!/usr/bin/env bash
# Install the packages and fonts. For Fedora 44 and newer.
# Safe to run again.
set -euo pipefail

if [ "$(id -u)" -eq 0 ]; then
    echo "run this as your user, it calls sudo itself" >&2
    exit 1
fi

say() { printf '\n\033[1;33m> %s\033[0m\n' "$*"; }

say "copr repos"
# Fedora has no Hyprland, and its Quickshell is too old
sudo dnf install -y 'dnf-command(copr)'
sudo dnf copr enable -y sdegler/hyprland
sudo dnf copr enable -y errornointernet/quickshell

say "packages"
sudo dnf install -y \
    hyprland hyprlock hypridle hyprland-guiutils xdg-desktop-portal-hyprland \
    quickshell \
    kitty wofi mako swaybg wlogout \
    grim slurp swappy wf-recorder \
    wl-clipboard cliphist \
    brightnessctl playerctl wireplumber pavucontrol \
    NetworkManager bluez blueman \
    polkit-kde xrdb libnotify jq \
    python3 python3-pillow \
    btop fastfetch cava \
    dolphin firefox kcalc \
    papirus-icon-theme adw-gtk3-theme qt6ct \
    qt6-qtimageformats file curl unzip

say "fonts"
FONT_DIR="$HOME/.local/share/fonts"
mkdir -p "$FONT_DIR/Inter" "$FONT_DIR/JetBrainsMonoNF"

_tmp_dir=""
trap 'rm -rf "${_tmp_dir:-}"' EXIT

installed_families="$(fc-list : family)"

install_font_zip() {
    local family="$1" url="$2" dest="$3"
    if grep -qiE "(^|, *)${family}(,|$)" <<<"$installed_families"; then
        return 0
    fi
    _tmp_dir="$(mktemp -d)"
    curl -fsSL --retry 3 -o "$_tmp_dir/font.zip" "$url"
    unzip -oq "$_tmp_dir/font.zip" -d "$_tmp_dir/unpacked"
    find "$_tmp_dir/unpacked" -name '*.ttf' -exec cp -t "$dest" {} +
    rm -rf "$_tmp_dir"
    _tmp_dir=""
}

install_font_zip "Inter" \
    "https://github.com/rsms/inter/releases/download/v4.1/Inter-4.1.zip" \
    "$FONT_DIR/Inter"

install_font_zip "JetBrainsMono Nerd Font" \
    "https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.zip" \
    "$FONT_DIR/JetBrainsMonoNF"

fc-cache -f "$FONT_DIR" >/dev/null

say "done"
echo "now run ./install.sh"
