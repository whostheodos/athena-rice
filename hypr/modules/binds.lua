-- Keybinds. Caps Lock is Escape, see input.lua.
local repo = require("athena-theme").repo
local mod = "SUPER"
local term = "kitty"
local files = "dolphin"
local menu = repo .. "/scripts/menu.sh"

local function sh(cmd) return hl.dsp.exec_cmd(cmd) end

-- apps
hl.bind(mod .. " + Return", sh(term), { description = "terminal" })
hl.bind(mod .. " + R", sh(menu), { description = "launcher" })
hl.bind(mod .. " + D", sh(menu), { description = "launcher" })
hl.bind(mod .. " + E", sh(files), { description = "files" })
hl.bind(mod .. " + B", sh("firefox"), { description = "browser" })

-- window management
-- Firefox hides its tabs when it knows it is fullscreen, so don't tell it
-- (client = 0).
local function toggle_fullscreen()
    local win = hl.get_active_window()
    if not win then return end

    local cls = (win.class or ""):lower()
    if cls:find("firefox", 1, true) then
        if win.fullscreen and win.fullscreen ~= 0 then
            hl.dispatch(hl.dsp.window.fullscreen({ action = "unset" }))
        else
            hl.dispatch(hl.dsp.window.fullscreen_state({ internal = 2, client = 0, action = "set" }))
        end
        return
    end

    hl.dispatch(hl.dsp.window.fullscreen({ action = "toggle" }))
end

hl.bind(mod .. " + Q", hl.dsp.window.close(), { description = "close window" })
hl.bind(mod .. " + F", toggle_fullscreen, { description = "fullscreen" })
hl.bind(mod .. " + V", hl.dsp.window.float({ action = "toggle" }), { description = "float" })
hl.bind(mod .. " + P", hl.dsp.window.pseudo(), { description = "pseudo-tile" })
hl.bind(mod .. " + T", hl.dsp.layout("togglesplit"), { description = "toggle split" })
hl.bind(mod .. " + SHIFT + P", hl.dsp.window.pin(), { description = "pin" })

-- scratchpad
hl.bind(mod .. " + S", hl.dsp.workspace.toggle_special("scratch"), { description = "scratchpad" })
hl.bind(mod .. " + CTRL + S", hl.dsp.window.move({ workspace = "special:scratch" }),
    { description = "send to scratchpad" })

-- focus (vim keys) / move
hl.bind(mod .. " + H", hl.dsp.focus({ direction = "left" }), { description = "focus left" })
hl.bind(mod .. " + J", hl.dsp.focus({ direction = "down" }), { description = "focus down" })
hl.bind(mod .. " + K", hl.dsp.focus({ direction = "up" }), { description = "focus up" })
hl.bind(mod .. " + L", hl.dsp.focus({ direction = "right" }), { description = "focus right" })
hl.bind(mod .. " + left", hl.dsp.focus({ direction = "left" }))
hl.bind(mod .. " + right", hl.dsp.focus({ direction = "right" }))
hl.bind(mod .. " + up", hl.dsp.focus({ direction = "up" }))
hl.bind(mod .. " + down", hl.dsp.focus({ direction = "down" }))

hl.bind(mod .. " + CTRL + H", hl.dsp.window.move({ direction = "left" }), { description = "move window left" })
hl.bind(mod .. " + CTRL + J", hl.dsp.window.move({ direction = "down" }), { description = "move window down" })
hl.bind(mod .. " + CTRL + K", hl.dsp.window.move({ direction = "up" }), { description = "move window up" })
hl.bind(mod .. " + CTRL + L", hl.dsp.window.move({ direction = "right" }), { description = "move window right" })

-- workspaces (1..0)
local function focus_workspace(ws)
    return function()
        local mon = hl.get_active_monitor()
        local special = mon and hl.get_active_special_workspace(mon)
        if special then
            local name = (special.name or special.addressable_name or "scratch"):gsub("^special:", "")
            hl.dispatch(hl.dsp.workspace.toggle_special(name))
        end
        hl.dispatch(hl.dsp.focus({ workspace = ws }))
    end
end

for i = 1, 10 do
    local key = i % 10
    hl.bind(mod .. " + " .. key, focus_workspace(i), { description = "workspace " .. i })
    hl.bind(mod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }),
        { description = "move to workspace " .. i })
end

hl.bind(mod .. " + mouse_down", focus_workspace("e+1"), { description = "next workspace" })
hl.bind(mod .. " + mouse_up", focus_workspace("e-1"), { description = "prev workspace" })

-- mouse
hl.bind(mod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind(mod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- session, theme, tools
hl.bind(mod .. " + Escape", sh("hyprlock"), { description = "lock" })
hl.bind(mod .. " + SHIFT + L", sh("hyprlock"), { description = "lock" })
hl.bind(mod .. " + SHIFT + E", sh("wlogout -b 6 -L 60 -R 60 -T 320 -B 320"), { description = "power menu" })
hl.bind(mod .. " + SHIFT + Q", hl.dsp.exit(), { description = "exit hyprland" })

hl.bind(mod .. " + SHIFT + T", sh(repo .. "/scripts/theme.sh cycle"), { description = "cycle theme" })
hl.bind(mod .. " + SHIFT + W", sh(repo .. "/scripts/wallpaper.sh pick"), { description = "wallpaper" })
hl.bind(mod .. " + SHIFT + V", sh(repo .. "/scripts/clipboard.sh"), { description = "clipboard" })
hl.bind(mod .. " + slash", sh(repo .. "/scripts/cheatsheet.sh"), { description = "keybinds" })
hl.bind(mod .. " + Space", sh(repo .. "/scripts/control.sh"), { description = "control centre" })

-- screenshots / recording
hl.bind("PRINT", sh(repo .. "/scripts/screenshot.sh full"), { description = "screenshot" })
hl.bind(mod .. " + SHIFT + S", sh(repo .. "/scripts/screenshot.sh region"), { description = "screenshot region" })
hl.bind(mod .. " + SHIFT + R", sh(repo .. "/scripts/record.sh toggle"), { description = "record screen" })

-- media & hardware keys
hl.bind("XF86AudioRaiseVolume", sh("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", sh("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"), { locked = true, repeating = true })
hl.bind("XF86AudioMute", sh("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), { locked = true })
hl.bind("XF86AudioMicMute", sh("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), { locked = true })
hl.bind("XF86MonBrightnessUp", sh("brightnessctl -e4 -n2 set 5%+"), { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", sh("brightnessctl -e4 -n2 set 5%-"), { locked = true, repeating = true })
hl.bind("XF86AudioNext", sh("playerctl next"), { locked = true })
hl.bind("XF86AudioPrev", sh("playerctl previous"), { locked = true })
hl.bind("XF86AudioPlay", sh("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPause", sh("playerctl play-pause"), { locked = true })
hl.bind("XF86Sleep", sh("systemctl suspend"), { locked = true })
hl.bind("XF86Calculator", sh("kcalc || gnome-calculator"), { locked = true })
