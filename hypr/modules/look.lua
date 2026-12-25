-- Gaps, borders, blur. Colours come from the active palette.
local c = require("colors")

hl.config({
    general = {
        gaps_in     = 4,
        gaps_out    = 9,
        border_size = 2,

        col = {
            active_border   = { colors = { c.gold, c.olive }, angle = 45 },
            inactive_border = c.border_inactive,
        },

        resize_on_border = true,
        allow_tearing    = false,
        layout           = "dwindle",
    },

    decoration = {
        rounding       = 12,
        rounding_power = 2.2,

        active_opacity   = 1.0,
        inactive_opacity = 1.0,
        dim_inactive     = false,

        shadow = {
            enabled      = true,
            range        = 12,
            render_power = 2,
            color        = c.shadow,
        },

        -- one pass is enough and an integrated GPU can take it
        blur = {
            enabled           = true,
            size              = 5,
            passes            = 1,
            vibrancy          = 0.16,
            new_optimizations = true,
            xray              = false,
            popups            = false,
        },
    },

    dwindle = {
        preserve_split = true,
        smart_split    = true,
    },

    master = {
        new_status = "master",
        mfact      = 0.55,
    },

    misc = {
        disable_hyprland_logo   = true,
        force_default_wallpaper = 0,
        focus_on_activate       = true,
        animate_manual_resizes  = false,
        mouse_move_enables_dpms = true,
        key_press_enables_dpms  = true,
    },

    binds = {
        workspace_back_and_forth = true,
        allow_workspace_cycles   = true,
        pass_mouse_when_bound    = false,
    },

    cursor = {
        sync_gsettings_theme = true,
        no_hardware_cursors  = false,
    },

    ecosystem = {
        no_update_news = true,
    },

    debug = {
        vfr = true,
    },
})
