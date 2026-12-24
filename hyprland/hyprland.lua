-- Aether Hyprland 0.57 Lua configuration template.
-- Hyprland 0.57+ no longer loads hyprland.conf; Aether uses Lua only.
-- If you already have ~/.config/hypr/hyprland.lua, the installer keeps your
-- file and appends the Aether require() lines after making a backup.

hl.monitor({
    output   = "",
    mode     = "preferred",
    position = "auto",
    scale    = "auto",
})

hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")

require("aether.appearance")
require("aether.binds")
require("aether.rules")
require("aether.startup")
