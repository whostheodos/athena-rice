-- Monitors. This matches every screen at its preferred mode.
-- I run a 14" 1080p laptop at 1.25. Change `scale` if everything looks tiny.
--
-- For one specific screen, get its name from `hyprctl monitors` and add:
--   hl.monitor({ output = "eDP-1", mode = "1920x1080@60", position = "0x0", scale = 1.25 })

local scale = 1

hl.monitor({
    output   = "",
    mode     = "preferred",
    position = "auto",
    scale    = scale,
})

-- X11 apps get the real pixels instead of a stretched, blurry window.
-- They have to scale themselves then, and autostart.lua tells them by how much.
hl.config({ xwayland = { force_zero_scaling = true } })

return { scale = scale }
