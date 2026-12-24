-- Aether appearance for Hyprland 0.57 (Lua). Installed to ~/.config/hypr/aether/appearance.lua.

hl.config({
    general = {
        gaps_in = 4,
        gaps_out = 12,
        border_size = 2,
        col = {
            active_border = "rgba(a8ceffee)",
            inactive_border = "rgba(262c35ee)",
        },
        resize_on_border = false,
        allow_tearing = false,
        layout = "dwindle",
    },
    decoration = {
        rounding = 12,
        rounding_power = 2,
        active_opacity = 1.0,
        inactive_opacity = 1.0,
        shadow = {
            enabled = true,
            range = 10,
            render_power = 3,
            color = 0xee08090b,
        },
        blur = {
            enabled = true,
            size = 4,
            passes = 2,
            vibrancy = 0.12,
        },
    },
    animations = {
        enabled = true,
    },
    dwindle = {
        preserve_split = true,
    },
    misc = {
        force_default_wallpaper = -1,
        disable_hyprland_logo = true,
        disable_splash_rendering = true,
    },
    layers = {
        allow_new_top_layers_over_existing_fullscreen = true,
    },
})
