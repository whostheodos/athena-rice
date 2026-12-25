-- Environment and everything that starts with the session.
local theme = require("athena-theme")
local c = require("colors")
local repo = theme.repo
local scale = require("modules.monitors").scale

hl.env("ATHENA_REPO", repo)
hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")
hl.env("QT_QPA_PLATFORM", "wayland;xcb")
hl.env("QT_QPA_PLATFORMTHEME", "qt6ct")
hl.env("QT_WAYLAND_DISABLE_WINDOWDECORATION", "1")
hl.env("GDK_BACKEND", "wayland,x11")
hl.env("MOZ_ENABLE_WAYLAND", "1")
hl.env("ELECTRON_OZONE_PLATFORM_HINT", "auto")
hl.env("STEAM_FORCE_DESKTOPUI_SCALING", tostring(scale))
hl.env("XDG_CURRENT_DESKTOP", "Hyprland")
hl.env("XDG_SESSION_TYPE", "wayland")
hl.env("XDG_SESSION_DESKTOP", "Hyprland")

hl.on("hyprland.start", function()
    -- portals + dbus activation, so file pickers / screencopy work
    hl.exec_cmd("dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP XDG_SESSION_TYPE XDG_SESSION_DESKTOP")
    hl.exec_cmd("systemctl --user import-environment WAYLAND_DISPLAY XDG_CURRENT_DESKTOP XDG_SESSION_TYPE")

    -- X11 apps are not scaled by the compositor (see monitors.lua)
    hl.exec_cmd("echo 'Xft.dpi: " .. math.floor(96 * scale + 0.5) .. "' | xrdb -merge")

    -- wallpaper
    hl.exec_cmd(repo .. "/scripts/wallpaper.sh restore")

    -- notifications
    hl.exec_cmd("mako")

    -- idle / lock
    hl.exec_cmd("hypridle")

    -- clipboard history (stores on change, picked with SUPER+SHIFT+V)
    hl.exec_cmd("wl-paste --type text --watch cliphist store")
    hl.exec_cmd("wl-paste --type image --watch cliphist store")

    -- polkit agent
    hl.exec_cmd("/usr/libexec/kf6/polkit-kde-authentication-agent-1")

    -- without a pairing agent bluetooth forgets new devices
    hl.exec_cmd("blueman-applet")

    -- bar
    hl.exec_cmd(repo .. "/scripts/bar.sh")

    -- cursor + gtk settings
    hl.exec_cmd("gsettings set org.gnome.desktop.interface cursor-theme Adwaita")

    -- startup banner (only on launch, not on `hyprctl reload`)
    hl.notification.create({
        text = "ΑΘΗΝΑ · " .. theme.name,
        timeout = 2200,
        color = c.gold,
    })
end)
