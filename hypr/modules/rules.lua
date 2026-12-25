-- Window / workspace / layer rules.

hl.window_rule({
    name  = "suppress-maximize",
    match = { class = ".*" },
    suppress_event = "maximize",
})

hl.window_rule({
    name = "xwayland-drag-fix",
    match = { class = "^$", title = "^$", xwayland = true, float = true, fullscreen = false, pin = false },
    no_focus = true,
})

-- games on a controller and videos count as activity while fullscreen
hl.window_rule({ name = "fullscreen-no-idle", match = { class = ".*" }, idle_inhibit = "fullscreen" })

-- Wine/Proton games: tiling overrides the resolution they ask for, so float them.
local game_class = "^(steam_app_.*|gamescope|.*\\.exe)$"
hl.window_rule({ name = "float-games", match = { class = game_class }, float = true })

-- "Borderless" games open a window as big as the monitor and end up under the
-- bar, so make those really fullscreen. client = 0 means the game isn't told.
local function promote_game(win)
    if not win or not win.mapped or not win.floating then return end
    if win.fullscreen and win.fullscreen ~= 0 then return end
    local cls = win.class or ""
    if not (cls:find("^steam_app_") or cls == "gamescope" or cls:find("%.exe$")) then return end

    local mon = win.monitor
    if not mon then return end
    local mw, mh = mon.width / mon.scale, mon.height / mon.scale
    if mon.transform % 2 == 1 then mw, mh = mh, mw end
    if win.size.x < mw - 2 or win.size.y < mh - 2 then return end

    hl.dispatch(hl.dsp.window.fullscreen_state({
        internal = 2, client = 0, action = "set", window = "address:" .. win.address,
    }))
end

hl.on("window.open", function(win)
    promote_game(win)
    -- many games open small and grow once their settings have loaded
    for _, delay in ipairs({ 1500, 5000 }) do
        hl.timer(function() promote_game(win) end, { timeout = delay, type = "oneshot" })
    end
end)

-- slightly transparent terminals
hl.window_rule({
    name  = "kitty-opacity",
    match = { class = "^(kitty|Alacritty|org.wezfurlong.wezterm)$" },
    opacity = "0.97 0.95",
})

-- small windows that should float
hl.window_rule({ name = "float-pavucontrol", match = { class = "^(pavucontrol|org.pulseaudio.pavucontrol)$" }, float = true, size = "760 560", center = true })
hl.window_rule({ name = "float-nm", match = { class = "^nm-connection-editor$" }, float = true, size = "900 640", center = true })
hl.window_rule({ name = "float-blueman", match = { class = "^blueman-manager$" }, float = true, size = "720 520", center = true })
hl.window_rule({ name = "float-pip", match = { title = "^(Picture-in-Picture)$" }, float = true, pin = true })
hl.window_rule({ name = "float-qt6ct", match = { class = "^qt6ct$" }, float = true, center = true })
hl.window_rule({ name = "float-cheatsheet", match = { class = "^athena-cheatsheet$" },
    float = true, size = "860 660", center = true })
hl.window_rule({ name = "float-scratch", match = { workspace = "special:scratch" },
    float = true, size = "1000 640", center = true })

-- file pickers & dialogs
hl.window_rule({ name = "float-filepicker", match = { class = "^(xdg-desktop-portal-gtk|xdg-desktop-portal-kde)$" }, float = true, center = true })

-- scratchpad
hl.workspace_rule({ workspace = "special:scratch", gaps_in = 6, gaps_out = 14, border_size = 2 })

-- quickshell layers: blur the bar and panels
for _, ns in ipairs({ "athena-bar", "athena-panel", "athena-launcher", "athena-notif", "athena-osd" }) do
    hl.layer_rule({ name = "blur-" .. ns, match = { namespace = "^" .. ns .. "$" }, blur = true, ignore_alpha = 0.2 })
end

-- the control centre does its own fade
hl.layer_rule({ name = "noanim-athena-panel", match = { namespace = "^athena-panel$" }, no_anim = true })

-- the launcher should be there right away, no fade
hl.layer_rule({ name = "noanim-athena-launcher", match = { namespace = "^athena-launcher$" }, no_anim = true })

-- wofi / wlogout
hl.layer_rule({ name = "blur-wofi", match = { namespace = "^wofi$" }, blur = true, ignore_alpha = 0.25 })
hl.layer_rule({ name = "noanim-wofi", match = { namespace = "^wofi$" }, no_anim = true })
hl.layer_rule({ name = "blur-wlogout", match = { namespace = "^wlogout$" }, blur = true, ignore_alpha = 0.1 })
