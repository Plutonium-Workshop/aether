-- Aether startup for Hyprland 0.57 (Lua). Installed to ~/.config/hypr/aether/startup.lua.
-- Starts the two Aether user units idempotently. Under UWSM the units have a
-- graphical session and WAYLAND_DISPLAY. Direct Hyprland starts import the
-- Wayland variables only when the user manager has no WAYLAND_DISPLAY, so a
-- nested test session does not overwrite the outer session's environment and
-- the units' ConditionEnvironment is still met. hypridle is a session process,
-- not a systemd unit. hyprpolkitagent is a systemd user unit started here when
-- the user manager is reachable.

hl.on("hyprland.start", function()
    hl.exec_cmd("sh -c 'if ! systemctl --user show-environment 2>/dev/null | grep -q \"^WAYLAND_DISPLAY=\"; then systemctl --user import-environment WAYLAND_DISPLAY HYPRLAND_INSTANCE_SIGNATURE XDG_CURRENT_DESKTOP >/dev/null 2>&1 || true; fi; systemctl --user start aether-lock.service aether-shell.service'")
    hl.exec_cmd("sh -c 'if systemctl --user show-environment >/dev/null 2>&1; then systemctl --user start hyprpolkitagent.service >/dev/null 2>&1 || true; fi'")
    hl.exec_cmd("sh -c 'if command -v hypridle >/dev/null 2>&1 && ! pgrep -x hypridle >/dev/null 2>&1; then nohup hypridle >/dev/null 2>&1 & fi'")
end)
