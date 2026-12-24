-- Aether window and layer rules for Hyprland 0.57 (Lua).
-- Installed to ~/.config/hypr/aether/rules.lua.

-- Blur the dimmed scrim behind Aether overlay panels (launcher, control center,
-- notifications, settings, etc.). Aether draws its own opaque-enough surfaces.
hl.layer_rule({
    name = "aether-overlay-blur",
    match = { namespace = "^aether-overlay$" },
    blur = true,
})

-- Ignore maximize requests from client windows so Aether's keyboard-driven
-- workspace layout stays predictable.
hl.window_rule({
    name = "aether-suppress-maximize",
    match = { class = ".*" },
    suppress_event = "maximize",
})
