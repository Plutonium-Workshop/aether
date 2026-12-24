-- Aether keybinds for Hyprland 0.57 (Lua). Installed to ~/.config/hypr/aether/binds.lua.
-- Only dispatchers verified against the Hyprland 0.57 Lua example are used.

local mainMod = "SUPER"

-- Aether shell actions (GlobalShortcut objects registered by shell.qml)
hl.bind(mainMod .. " + Space", hl.dsp.global("aether:launcher"))
hl.bind(mainMod .. " + Tab", hl.dsp.global("aether:overview"))
hl.bind(mainMod .. " + V", hl.dsp.global("aether:clipboard"))
hl.bind(mainMod .. " + SHIFT + V", hl.dsp.global("aether:clipboard"))
hl.bind(mainMod .. " + N", hl.dsp.global("aether:notifications"))
hl.bind(mainMod .. " + M", hl.dsp.global("aether:media"))
hl.bind(mainMod .. " + C", hl.dsp.global("aether:calendar"))
hl.bind(mainMod .. " + SHIFT + C", hl.dsp.global("aether:controlCenter"))
hl.bind(mainMod .. " + SHIFT + P", hl.dsp.global("aether:power"))
hl.bind(mainMod .. " + comma", hl.dsp.global("aether:settings"))

-- Lock screen: same helper as hypridle and UI actions
hl.bind(mainMod .. " + L", hl.dsp.exec_cmd("$HOME/.local/bin/aether-lock-request"))

-- Basic window and workspace control (Hyprland conventions, not a taskbar/Start menu)
hl.bind(mainMod .. " + Q", hl.dsp.window.close())
hl.bind(mainMod .. " + F", hl.dsp.window.float({ action = "toggle" }))
hl.bind(mainMod .. " + P", hl.dsp.window.pseudo())
hl.bind(mainMod .. " + left", hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. " + right", hl.dsp.focus({ direction = "right" }))
hl.bind(mainMod .. " + up", hl.dsp.focus({ direction = "up" }))
hl.bind(mainMod .. " + down", hl.dsp.focus({ direction = "down" }))
hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mainMod .. " + mouse_up", hl.dsp.focus({ workspace = "e-1" }))
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

for i = 1, 10 do
    local key = i % 10
    hl.bind(mainMod .. " + " .. key, hl.dsp.focus({ workspace = i }))
    hl.bind(mainMod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }))
end

-- Brightness keys call Aether's global shortcuts so the brightness change uses
-- the real backlight service and shows the Aether OSD.
hl.bind("XF86MonBrightnessUp", hl.dsp.global("aether:brightnessRaise"), { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.global("aether:brightnessLower"), { locked = true, repeating = true })

-- Audio keys use WirePlumber's wpctl. Aether's PipeWire service mirrors the
-- sink state and shows the volume OSD when the value changes.
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"), { locked = true, repeating = true })
hl.bind("XF86AudioMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), { locked = true, repeating = true })
hl.bind("XF86AudioMicMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), { locked = true, repeating = true })
