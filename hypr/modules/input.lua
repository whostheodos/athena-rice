-- Input: keyboard, touchpad, gestures.
hl.config({
    input = {
        kb_layout    = "us",
        kb_options   = "caps:escape",
        follow_mouse = 1,
        sensitivity  = 0,

        touchpad = {
            natural_scroll      = true,
            tap_to_click        = true,
            disable_while_typing = true,
            scroll_factor       = 0.55,
            clickfinger_behavior = true,
        },
    },
})

hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })
hl.gesture({ fingers = 3, direction = "up", action = "workspace" })
hl.gesture({ fingers = 4, direction = "up", action = "workspace" })
