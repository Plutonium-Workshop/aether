# Aether Troubleshooting

**Status:** Written from the implemented design and static checks; most runtime symptoms have not been reproduced on Arch Linux yet. Commands are for the Arch runtime unless labeled otherwise.  
**Rule:** Never bypass the lock screen or disable PAM to "get in". Use the recovery path for a disposable test machine or a TTY.

All commands in this document are **ARCH LINUX TERMINAL** commands unless a different label is shown.

## 1. Quick checks

**ARCH LINUX TERMINAL**

```bash
systemctl --user status aether-lock.service aether-shell.service --no-pager
journalctl --user -u aether-shell.service -b --no-pager -n 80
journalctl --user -u aether-lock.service -b --no-pager -n 80
```

**ARCH LINUX TERMINAL**

```bash
qs ipc --any-display -p "$HOME/.config/quickshell/aether/lock.qml" call lock request
```

Expected output: exactly `true`. Read the service logs for QML or compositor errors. Logs must never contain passwords; if you see credential material in a log, report it as a security bug.

### 1.1 Hyprland starts, but no Aether bar or background appears

Hyprland's quote at the bottom is its own splash screen. It stays visible until a full-screen layer covers the screen, so it does not prove that Aether started or failed.

If the screen is stuck, switch to a text console with `Ctrl+Alt+F2`, log in as your desktop user, and run these commands there. Do not run them as root. Check the user units first.

**ARCH LINUX TERMINAL**

```bash
systemctl --user status aether-shell.service aether-lock.service --no-pager -l
journalctl --user -u aether-shell.service -b --no-pager -n 80
journalctl --user -u aether-lock.service -b --no-pager -n 80
pgrep -af -- '--no-duplicate'
```

- `Condition: ... ConditionEnvironment=WAYLAND_DISPLAY was not met`: the user manager has no Wayland display for that unit. Start Aether from inside Hyprland with `aether`, or import the variables from a TTY with the commands below.
- `Active: failed` or `activating (auto-restart)`: Quickshell failed at startup. The first error lines in the journal name the QML file, line, and cause.
- `Active: active (running)` with no visible bar: the process is running but its layer surfaces are missing or invisible. Search the journal for `TypeError`, `Unable to assign [undefined]`, or `Configuration Error`. If errors mention `Theme`, `Config`, or another Aether singleton, check the installed runtime imports with the command below.
- `Unit aether-shell.service could not be found`: the installer did not finish installing the user units. Re-run the installer.

Check whether the installed runtime still uses the old `qs.*` imports:

**ARCH LINUX TERMINAL**

```bash
grep -Rn '^import qs\.' "$HOME/.config/quickshell/aether" | head
```

Matches mean the installed runtime predates the relative-import fix in this repository; back up your config and reinstall from updated source. No matches mean the import fix is installed; report the first journal error.

Check that Hyprland loaded the Aether Lua modules and what layer surfaces exist. From a TTY logged in as the same user:

**ARCH LINUX TERMINAL**

```bash
export XDG_RUNTIME_DIR="/run/user/$(id -u)"
export HYPRLAND_INSTANCE_SIGNATURE="$(ls "$XDG_RUNTIME_DIR/hypr" | head -n 1)"
hyprctl configerrors
hyprctl layers
```

If more than one signature is listed, use the directory for the running session. A clean Lua load prints nothing for `hyprctl configerrors`; any error names the Lua file and line. Look for the namespaces `aether-background` and `aether-bar` in `hyprctl layers`; `aether-osd` appears only while an on-screen display is active. If the background and bar namespaces are missing, the shell is not creating its layer surfaces; if they are present but invisible, look for QML binding errors in the journal.

If a unit was skipped because `WAYLAND_DISPLAY` was missing, derive the running session's environment from the runtime directory and start the units again:

**ARCH LINUX TERMINAL**

```bash
export XDG_RUNTIME_DIR="/run/user/$(id -u)"
export WAYLAND_DISPLAY="$(basename "$(find "$XDG_RUNTIME_DIR" -maxdepth 1 -name 'wayland-*' ! -name '*.lock' | head -n 1)")"
export HYPRLAND_INSTANCE_SIGNATURE="$(ls "$XDG_RUNTIME_DIR/hypr" | head -n 1)"
export XDG_CURRENT_DESKTOP=Hyprland
systemctl --user import-environment WAYLAND_DISPLAY HYPRLAND_INSTANCE_SIGNATURE XDG_CURRENT_DESKTOP
systemctl --user restart aether-shell.service
systemctl --user status aether-shell.service --no-pager -l
```

If more than one Wayland socket exists, set `WAYLAND_DISPLAY` to the socket used by the running Hyprland session. To see Quickshell's QML errors directly in the terminal, stop the shell unit and run the main entry in the foreground with the same exports:

**ARCH LINUX TERMINAL**

```bash
systemctl --user stop aether-shell.service
qs --no-duplicate -c aether
```

Press `Ctrl+C` to stop it, then run `systemctl --user start aether-shell.service`. Do not stop `aether-lock.service` while the screen is locked. Version and path checks:

**ARCH LINUX TERMINAL**

```bash
qs --version
pacman -Q quickshell qt6-declarative qt6-base hyprland
ls -l "$HOME/.config/quickshell/aether/shell.qml" "$HOME/.config/quickshell/aether/lock.qml"
systemctl --user cat aether-shell.service
```

## 2. The screen is locked and I cannot unlock

The locker is fail-closed by design: if the locker process dies while locked, the compositor keeps the session covered and does not reveal the desktop. Do not kill the locker to try to get back in.

1. Type your password and press Enter. Check that the field accepts input on the focused output. If clicking another output does not focus its field, click directly on that output's field.
2. If the status line says "Authentication is unavailable. Check the PAM configuration.", the PAM policy is missing or invalid. Use a spare TTY (`Ctrl+Alt+F2`) if needed; see section 3. You still need to unlock the graphical session or restart it from a TTY.
3. If the status line says "Too many attempts. Authentication is locked by PAM policy.", wait for PAM's lockout time to expire, then choose **Try again**. Aether adds no timer or local attempt counter.
4. If the locker crashed while locked, switch to a TTY (`Ctrl+Alt+F2`) and log in there. Stop the graphical session cleanly (for example `loginctl terminate-session "$XDG_SESSION_ID"` from the TTY, or restart the machine) before starting a new session. This locks no data behind a hidden window; the old session ends. Do not expect a restarted locker to unlock an existing compositor lock.
5. On a machine you cannot afford to lose, do not test the lock screen outside a disposable VM until the full lock checklist passes.

## 3. "Authentication is unavailable"

Causes:

- `/etc/pam.d/aether-lock` is missing. The installer asks before installing it (or installs it with `--yes`); declining leaves the lock unusable.
- The policy is invalid or references a PAM module that is not installed.
- `PamContext.start()` returned false, or PAM emitted an error (always followed by `completed(Error)`; the locker ignores the paired completion).

Check the policy:

**ARCH LINUX TERMINAL**

```bash
cat /etc/pam.d/aether-lock
```

Expected baseline content:

```text
#%PAM-1.0
# Aether lock screen: inherit Arch's system authentication policy.
auth include system-auth
```

Reinstall the policy after fixing it if needed:

**ARCH LINUX TERMINAL**

```bash
sudo install -Dm644 ./scripts/linux/aether-lock.pam /etc/pam.d/aether-lock
```

If a fingerprint or other optional PAM change was added, remove it until password authentication is proven in a disposable environment.

## 4. The screen does not lock from keys, idle, or the power menu

Manual lock and idle lock share `~/.local/bin/aether-lock-request`. Test the helper directly:

**ARCH LINUX TERMINAL**

```bash
"$HOME/.local/bin/aether-lock-request"; echo "exit=$?"
```

| Helper exit | Meaning | Action |
| --- | --- | --- |
| 0 | Locker accepted the request. | Check the screen changed; if not, read locker logs. |
| 2 | `HOME` is not set. | Run from a normal login environment. |
| 3 | Installed `lock.qml` is missing. | Reinstall with `bash install.sh` or check `~/.config/quickshell/aether`. |
| 4 | `qs` is not in `PATH`. | Install Quickshell or fix `PATH`. |
| 5 | `qs` exited nonzero. | Check `systemctl --user status aether-lock.service` and its logs. |
| 6 | `qs` exited 0 with output other than exact `true`. | A different/old locker answered or the IPC handler failed. Confirm the running locker uses the canonical path `~/.config/quickshell/aether/lock.qml`. |

If the helper works but idle does not:

**ARCH LINUX TERMINAL**

```bash
pgrep -a hypridle
hyprctl configerrors
```

- `hypridle` must be running in the graphical session. If missing, make sure the package is installed and the session or `startup.lua` starts it.
- Check `~/.config/hypr/hypridle.conf` has `lock_cmd = ${HOME}/.local/bin/aether-lock-request` and `before_sleep_cmd = loginctl lock-session`. Use the braces around `HOME`: hypridle's substitution can mis-read bare `$HOME`. If the installer found an existing file, it did not edit it; merge the snippet from `~/.config/hypr/aether/hypridle.conf.example`.
- `hypridle` receives logind lock signals and runs `lock_cmd`. An `unlock_cmd` in hypridle must not be used to unlock; remove any unlock command.
- For display power on Hyprland 0.57, hypridle must call `hyprctl dispatch 'hl.dsp.dpms({ action = "off" })'` / `"on"`; the old `hyprctl dispatch dpms off` form fails with a Lua syntax error on 0.57.
- For keybinds, check `~/.config/hypr/hyprland.lua` contains `require("aether.binds")` and that Hyprland reports no Lua config errors.

## 5. Hyprland did not load Aether settings or shortcuts

**ARCH LINUX TERMINAL**

```bash
hyprctl configerrors
```

- Hyprland 0.57 uses `~/.config/hypr/hyprland.lua`. Aether does not create `hyprland.conf`.
- Confirm `~/.config/hypr/hyprland.lua` contains `require("aether.appearance")`, `require("aether.binds")`, `require("aether.rules")`, and `require("aether.startup")`.
- Confirm the files exist in `~/.config/hypr/aether/`.
- After changing Lua files, reload Hyprland or log out and back in. The installer backs up an existing `hyprland.lua` before appending requires.
- Hyprland's quote at the bottom is its splash screen. Aether sets `misc.disable_splash_rendering = true` in `appearance.lua`; Hyprland applies it on the next start or monitor reload. Seeing the quote alone does not mean the Lua files failed to load. If no Aether bar appears, see section 1.1.

Global shortcuts only work when the shell is running and registered them: `launcher` (Super+Space), `overview` (Super+Tab), `clipboard` (Super+V), plus the optional control center, notifications, media, calendar, power, settings and brightness shortcuts in `aether/binds.lua`.

## 6. Shell does not start or restarts in a loop

**ARCH LINUX TERMINAL**

```bash
systemctl --user status aether-shell.service --no-pager
journalctl --user -u aether-shell.service -b --no-pager -n 120
```

- `ConditionEnvironment=WAYLAND_DISPLAY` can skip the unit if the user manager does not know the Wayland display. `startup.lua` imports the Wayland variables before starting the Aether units when `WAYLAND_DISPLAY` is missing, and `aether` inside Hyprland imports them too. If a unit is still skipped, follow section 1.1.
- Missing runtime files or a QML import error appear in the journal. Reinstall after confirming `~/.config/quickshell/aether/shell.qml` exists.
- One shell instance per user is expected; `--no-duplicate` makes a second copy exit rather than fight over services and global shortcuts.
- A broken config file does not prevent startup. Look for "Aether config:" warnings and check the Settings notice or `~/.config/aether/config.json`.

## 7. Overlays do not open or keyboard focus is stuck

- Overlays open on the focused Hyprland output through a single layer surface (`aether-overlay`) that takes exclusive keyboard focus only while open.
- If an overlay looks open but keys go elsewhere, press `Escape`; if focus is still lost, switch to another workspace or click the bar. The overlay closes when the focused monitor changes.
- If the shell crashed while an overlay was open, restart `aether-shell.service`; the layer surface and keyboard focus are recreated.
- Settings is opened from the Control Center gear, the bar settings icon, or `aether:settings`; `Escape` in Settings returns to the previous overlay or closes.

## 8. Notifications do not appear from other apps

Aether runs its own `NotificationServer` inside the shell; only one process can own `org.freedesktop.Notifications`. Other daemons such as `dunst`, `mako`, or `swaync` must not run at the same time.

**ARCH LINUX TERMINAL**

```bash
busctl --user status org.freedesktop.Notifications --no-pager
```

Settings → System → Diagnostics shows "Ownership conflict" when another PID owns the name. Stop/disable the rival daemon and log out and back in. Until then Aether keeps its own server and shows a diagnostic; it does not start a second daemon.

Other checks: do not disturb may be on (toasts are suppressed, rail still records), or notification previews may be off (content is replaced by app name and "New notification").

## 9. Media panel is empty or controls are disabled

- A media indicator appears only while an MPRIS player is running. Start a player that exports MPRIS.
- Each control follows the player's capability flags (`CanPlay`, `CanGoNext`, `CanSeek`, and so on). Some players do not support seeking or raising; disabled buttons are expected.
- If a player exposes position support, position refreshes once per second only while playing.
- Multiple players: use **Switch player** to cycle the active player.

## 10. Audio, network, Bluetooth, battery, brightness, night light, or clipboard show unavailable

Aether never shows invented devices or values. An unavailable message is the intended fallback.

| Area | Check | Expected fallback |
| --- | --- | --- |
| Audio | `pipewire`, `wireplumber` user services; `wpctl status` | "Audio unavailable. Check PipeWire and WirePlumber." No fake volume. |
| Network | `NetworkManager.service`; `nmcli device status` | Network section explains NetworkManager is unavailable. |
| Bluetooth | `bluetooth.service`; `bluetoothctl show` | Bluetooth control hidden when no adapter; reason shown in Control Center. |
| Battery / profiles | `upower -d`; `power-profiles-daemon` optional | Battery hidden when no battery; profile selector hidden when service is missing. |
| Brightness | `brightnessctl -m` works as your user; udev/backlight permissions | Brightness slider hidden; Settings diagnostics gives the reason (missing tool or no backlight). |
| Night light | `command -v hyprsunset` and `hyprsunset --identity` | Control hidden; reason in diagnostics. Hyprland must support CTM. |
| Clipboard | `command -v cliphist wl-paste wl-copy` | Clipboard panel shows the missing-tool reason. Capture watchers stop when disabled or paused. |

Settings → System → Diagnostics reports current availability for notifications, brightness, night light, clipboard, locker helper, hypridle config, and the locker/hypridle process state.

## 11. Wi-Fi password fails

- Aether supports passphrase prompts for WPA-PSK, WPA2-PSK and SAE (WPA3-Personal) through NetworkManager's `connectWithPsk`. Open and Enhanced Open networks connect without a password.
- WPA Enterprise, WEP and similar networks need a NetworkManager agent; Aether does not collect or send their secrets and reports connection failure in the panel.
- The passphrase is sent directly to NetworkManager, cleared from the field, and never stored in Aether config. Check NetworkManager logs if a supported network still fails.

## 12. Power actions and logout

- **Log out** is enabled only when a UWSM-managed session is detected (`uwsm stop`). In a direct Hyprland session it stays disabled with the reason shown.
- Suspend, restart, and shut down call `systemctl suspend|reboot|poweroff`. Failures show a message in the Power panel; they are never simulated.
- Clipboard history is cleared before logout, restart, and shut down only when `system.clipboardClearOnLogout` is on and cliphist is available.
- Suspend errors usually mean polkit/logind denied the action or the system lacks suspend support. Check `journalctl -b -u systemd-logind`.

## 13. Wallpaper, dynamic accent, or lock wallpaper problems

- Missing or unreadable wallpaper falls back to the opaque Aether gradient. The Wallpaper panel lists local images from the bundled assets, `~/Pictures`, `~/Wallpapers`, and `~/.config/aether/wallpapers` up to depth 2 (PNG, JPEG, WebP).
- Dynamic accent analyzes once per wallpaper version with `ColorQuantizer` and caches the palette in `~/.cache/aether/palette.json`. Monochrome or error-red images fall back to Frost. Delete the cache with `rm -f ~/.cache/aether/palette.json` if you suspect a stale palette; WallpaperService rebuilds it.
- The lock screen reads the cached palette for its chosen lock image, not a live analysis. A custom lock wallpaper with no cached palette uses Frost and an opaque gradient if the image cannot be loaded.
- Lock-screen layout/clock/veil changes apply at the next lock because the locker re-reads config read-only on lock start.

## 14. Config file is corrupt, read-only, or changes do not save

- Settings shows a banner for load warnings, save errors, and read-only configs.
- Corrupt JSON: the previous `config.json.bak` is loaded if valid; the broken file is left in place. Fix it or copy `.bak` over it after inspecting.
- "Newer Aether version" read-only warning: the file's `schemaVersion` is newer than this build. Aether uses defaults read-only and refuses to overwrite it. Use a matching Aether version or edit the file manually.
- "Could not save configuration": check ownership/permissions of `~/.config/aether/` and free disk space. The failed write leaves the previous file untouched.
- Changes to user config made outside Settings need a shell restart to apply everywhere. Lock options refresh on the next lock.

## 15. The `aether` command or first session start fails

`aether` is installed at `/usr/local/bin/aether`. It prints a short `aether: ...` reason and exits nonzero on failure.

- **"Aether is not installed for ..."**: rerun the installer from the repository (`bash install.sh`) and confirm `~/.config/quickshell/aether/shell.qml` exists.
- **"Quickshell (qs) is not installed"**: install `quickshell` and check `command -v qs`.
- **"You are already in another graphical session"**: `aether` does not start a nested session. Log out and run it from a local TTY (`Ctrl+Alt+F2`).
- **"Run 'aether' from a local TTY, not an SSH session"**: log in on the local console or use a display manager session that starts UWSM-managed Hyprland.
- **"A UWSM session is already active"**: run `aether` inside that session, or stop the old session from a TTY with `uwsm stop`.
- **Inside Hyprland, `aether` fails to start a unit**: check the units and logs:

  **ARCH LINUX TERMINAL**

  ```bash
  systemctl --user status aether-lock.service aether-shell.service --no-pager
  journalctl --user -u aether-shell.service -b --no-pager -n 80
  journalctl --user -u aether-lock.service -b --no-pager -n 80
  ```

  For a direct (non-UWSM) Hyprland session, also import the Wayland variables and start the units manually:

  **ARCH LINUX TERMINAL**

  ```bash
  systemctl --user import-environment WAYLAND_DISPLAY HYPRLAND_INSTANCE_SIGNATURE XDG_CURRENT_DESKTOP
  systemctl --user start aether-lock.service aether-shell.service
  ```

- **`aether` returns to the TTY prompt or UWSM fails to start Hyprland**: read the compositor unit log, then try the UWSM command directly to see its error output:

  **ARCH LINUX TERMINAL**

  ```bash
  journalctl --user -b -u wayland-wm@hyprland.desktop.service --no-pager -n 120
  uwsm start -e -D Hyprland hyprland.desktop
  ```

  Check that `hyprland` and `uwsm` are installed, `/usr/share/wayland-sessions/hyprland.desktop` exists, and `~/.config/hypr/hyprland.lua` has no Lua errors. A spare TTY is still available if the graphical session does not appear. See [development.md](development.md#56-recovering-a-stranded-test-lock) if a test lock strands the session.
- **The installer reported failed services**: retry them manually:

  **ARCH LINUX TERMINAL**

  ```bash
  sudo systemctl enable --now NetworkManager.service bluetooth.service upower.service
  systemctl --user enable --now pipewire.service pipewire-pulse.service wireplumber.service
  systemctl --user enable aether-lock.service aether-shell.service
  ```

  Enable `power-profiles-daemon.service` only when that package is installed and no other power daemon such as `tlp` is used.
