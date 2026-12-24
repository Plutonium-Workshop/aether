# Aether QA Checklist

**Status:** Test plan. Implementation source exists, but **no item below has been run** because no Arch/Hyprland runtime was available; Windows logic/static checks do not substitute for these runtime checks. The lock screen has its own detailed security checklist in [lockscreen.md](lockscreen.md#10-test-checklist-for-phase-3-and-phase-9).

## 1. How to run and record

- Use a **disposable Arch Linux VM with 3D acceleration** for first runs. Repeat hardware, service, security, and installation items on **bare-metal Arch Linux + Hyprland**.
- Test both under **UWSM** and, once supported, the direct-Hyprland session fallback.
- Record for every run: Arch snapshot date, kernel, GPU, Hyprland, Quickshell, Qt, session manager, outputs, scales, and the git commit under test.
- Use the labels from [development.md](development.md#6-reporting-status-and-evidence). A check is not passed because code exists, lint passes, or Windows preview looks correct.
- Evidence is a journal excerpt with no secrets, a screen capture where visual, or a copy of the relevant command output.
- Never run this checklist on a production desktop until the lock and recovery items have passed in a disposable environment.

## A. Startup and shutdown

- [ ] A1 From a local TTY, `aether` starts a UWSM-managed Hyprland session (`wayland-wm@hyprland.desktop.service`) with `aether-shell` and `aether-lock` active; the locker is resident with no visible window.
- [ ] A2 First run with no `~/.config/aether/config.json` creates valid defaults; no QML load errors or missing assets in the journal.
- [ ] A3 Desktop has wallpaper on every output, one top bar per output, working focus, and no empty gaps or overlap where panels should be.
- [ ] A4 Restarting `aether-shell` returns the bar and shortcuts without disturbing the resident locker or triggering a lock.
- [ ] A5 Restarting `aether-lock` while idle returns it resident; a later lock request still works.
- [ ] A6 Logout through the power menu / UWSM ends the session cleanly; no orphan `qs`, helper, `cliphist` watcher, `hypridle`, or `hyprsunset` processes remain.
- [ ] A7 Logging in again succeeds with the previous configuration and wallpaper restored.
- [ ] A8 Direct-Hyprland fallback (when implemented): Aether starts from the compositor autostart, lock works, and session actions the fallback cannot verify are disabled with a reason, not simulated.
- [ ] A9 Malformed config does not prevent startup: `.bak` or defaults load and a visible warning appears.

## B. Locking, authentication, and unlocking

The full security checklist is in [lockscreen.md](lockscreen.md#10-test-checklist-for-phase-3-and-phase-9); every item there is required. Cross-feature checks:

- [ ] B1 Lock from the bar, power menu, `SUPER+L`, and a direct helper call; every output is covered.
- [ ] B2 Idle lock through `hypridle` and lock-before-sleep both engage the same path; resume shows the lock, not the desktop.
- [ ] B3 Wrong password, PAM error, `pam_faillock` lockout, and `MaxTries` behave as specified; no lockout message is replaced by "Incorrect password".
- [ ] B4 Correct password unlocks immediately with no animation delay and leaves no lock surface behind.
- [ ] B5 Locking while notifications, media, a launcher overlay, or clipboard are open still covers everything; no notification content appears on the lock screen.
- [ ] B6 Killing the locker while locked keeps the session covered; killing the main shell does not break lock or PAM.
- [ ] B7 No password or response text appears in the journal, Quickshell logs, config, IPC output, or crash output.
- [ ] B8 Lock-request failure (no locker, missing handler, IPC error with exit 0) is visible and never reported as locked.

## C. Theme, wallpaper, and appearance

- [ ] C1 Switch Frost, Signal, and Dynamic accent modes; every open surface and the next lock screen update consistently.
- [ ] C2 Dynamic accent from a bright, dark, monochrome, and saturated wallpaper stays readable; the contrast guard falls back to Frost when needed.
- [ ] C3 Change theme and restart; the same theme is restored on shell, lock screen, and settings.
- [ ] C4 Change wallpaper with Fill, Fit, and Center; the image updates on every output without stretching, and the palette cache updates once.
- [ ] C5 Invalid, missing, or unreadable wallpaper falls back to the procedural dark background and reports the error without crashing the shell.
- [ ] C6 Lock-only custom wallpaper differs from the desktop wallpaper when configured, and reappears correctly on the next lock.
- [ ] C7 No hard-coded component colors remain: components follow tokens in light/dark extremes of wallpaper behind translucent surfaces.
- [ ] C8 Unrelated applications are not recolored by Aether theme or wallpaper changes.

## D. Display scaling and multiple monitors

- [ ] D1 100%, 125%, 150%, and 200% scale: text, icons, panels, sliders, and focus rings stay sharp and unclipped.
- [ ] D2 Mixed-DPI two-monitor setup: bars sit on the correct outputs, overlays open on the focused output, and the pointer crosses outputs normally.
- [ ] D3 Launcher, control center, notifications, calendar, clipboard, media, overview, power, and settings open fully on-screen at 1366×768, 1920×1080, 2560×1440, ultrawide, and portrait.
- [ ] D4 Large typography (1.25 scale) and compact screen layouts do not clip text or hide controls.
- [ ] D5 Hotplug a monitor while unlocked: new bar and wallpaper appear; existing bars stay aligned.
- [ ] D6 Unplug a monitor while an overlay is open: the overlay closes or relocates, and no stale window or keyboard focus remains.
- [ ] D7 Lock with outputs in different focus/creation orders: every output shows the full lock layout and accepts input after a click; removing or adding an output while locked follows the lock-screen focus rules.

## E. Keyboard, mouse, and accessibility

- [ ] E1 `SUPER+Space`, `SUPER+Tab`, `SUPER+V`, and `SUPER+L` work; Escape closes each overlay and returns focus to the previously focused window.
- [ ] E2 Launcher: typing filters live, arrows move selection, Enter launches, Escape closes, focus returns correctly.
- [ ] E3 Every actionable control is reachable by keyboard in visual order with a visible focus ring; overlays trap focus and release it on close.
- [ ] E4 Enter activates the default action; Space toggles the focused toggle; sliders move with arrow keys and Page keys where implemented.
- [ ] E5 Pointer targets are at least 36×36 logical pixels; sliders have a 36 px hit area; hover/pressed/focused/disabled/selected states are distinct.
- [ ] E6 Icon-only buttons have accessible names and tooltips; no emoji is used as an icon.
- [ ] E7 Status is never color-only: workspace, network, mute, DND, errors, and lock states include text, icon shape, position, or count.
- [ ] E8 Reduced motion removes translation, scale, parallax, looping three-dot animation, and lock shake without hiding state changes.
- [ ] E9 Screen reader announces control names, overlay changes, notification arrivals, and lock error/status updates on a real Linux accessibility stack.
- [ ] E10 All text and focus indicators meet [design-system.md](design-system.md) contrast minimums against their actual surfaces; test with a white and a busy wallpaper behind translucent elements.

## F. Audio

- [ ] F1 Slider shows the real default sink volume; dragging updates audible volume and the OSD; the slider does not jump back while dragging.
- [ ] F2 Mute toggles actual sink mute and displays a non-color-only muted state.
- [ ] F3 Output device list matches real PipeWire sinks; switching output changes where sound plays.
- [ ] F4 Microphone mute/source controls match real source state; no fake input device appears when none exists.
- [ ] F5 Hotplugging a headset/USB audio device updates the list and default without a restart.
- [ ] F6 Stopping WirePlumber/PipeWire shows "Audio unavailable"; restarting recovers automatically without a shell restart.
- [ ] F7 No continuous polling or duplicate `wpctl` processes are used for UI state.

## G. Network

- [ ] G1 Control center shows real adapter, connection state, and available Wi-Fi networks from NetworkManager; no SSID is invented.
- [ ] G2 Connecting to a secured network prompts for credentials, reports a wrong password clearly, and never logs or stores the passphrase in Aether config.
- [ ] G3 Disconnect/reconnect and switching networks update the bar indicator and list.
- [ ] G4 Wired-only and no-adapter cases show correct state and hide or disable unsupported controls.
- [ ] G5 Restarting NetworkManager recovers the network list and state without restarting the shell or showing stale networks as live.
- [ ] G6 The bar's network indicator matches real connectivity; disconnecting the cable changes it within a short, visible interval.

## H. Bluetooth

- [ ] H1 No adapter: Bluetooth control is hidden or unavailable with a reason; no crash.
- [ ] H2 Adapter off/on reflects real `bluetooth.service` and adapter state.
- [ ] H3 Scan, pair, connect, disconnect, trust, and remove work with a real device; failures show a clear message.
- [ ] H4 Device list updates on connect/disconnect and adapter power changes.
- [ ] H5 Restarting BlueZ recovers cleanly; a stale paired/detected list is not shown after a failure.
- [ ] H6 Bluetooth is absent from the lock screen in v1; no placeholder Bluetooth status appears there.

## I. Notifications

- [ ] I1 A real `notify-send` test notification appears with app name, summary, body, and timestamp; no fake notifications exist.
- [ ] I2 Actions, default action, replacement by ID, timeout/expiry, and urgency are handled per the freedesktop specification when sent by a real app.
- [ ] I3 Toasts stack without overlapping, dismiss cleanly, and the notification rail groups by application with counts.
- [ ] I4 Dismiss and clear-all remove notifications from the server state; clear-all respects DND if specified.
- [ ] I5 DND suppresses toasts/OSD-style interruption but keeps notifications in the rail; state is clear in the UI.
- [ ] I6 If another notification daemon owns `org.freedesktop.Notifications`, Aether logs a conflict once, shows a settings diagnostic, and does not start a rival daemon or fake an empty notification list.
- [ ] I7 Reloading the shell while notifications exist follows the documented policy (lost or persisted), and notification bodies never appear in logs or on the lock screen.
- [ ] I8 Notification bodies are not written to config, clipboard history, or offline files by Aether.

## J. Media

- [ ] J1 Play/pause, previous, next, and seek work against a real MPRIS player, and reflected state follows playback changes made outside Aether.
- [ ] J2 Progress updates while playing and stops/starts correctly on pause and seek.
- [ ] J3 With two players, switching the active player updates metadata and controls; unsupported controls are disabled.
- [ ] J4 Album artwork loads and scales without distortion; missing artwork uses the Aether fallback tile, not a broken image.
- [ ] J5 Closing a player removes it without errors; with zero players the media panel is unavailable/hidden as specified, not filled with placeholder data.
- [ ] J6 Players with incomplete MPRIS support show only controls they advertise; no button lies about its action.
- [ ] J7 The media panel is compact and stays usable at 800×600 and 200% scaling.

## K. Workspaces and window flow

- [ ] K1 Workspace indicators match real Hyprland workspaces, active workspace, and occupied state.
- [ ] K2 Clicking/activating a workspace switches immediately; new windows and moves update indicators.
- [ ] K3 `SUPER+Tab` overview shows real workspaces/window counts, navigates by keyboard, and switches or closes without leaving keyboard focus behind.
- [ ] K4 Multiple monitors: workspaces appear on the correct output and switching is monitor-aware.
- [ ] K5 Focus changes, fullscreen windows, and window closes update the bar and overview without polling.
- [ ] K6 No Windows-style Task View imitation appears; layout stays Aether's own.

## L. Utilities: calendar, clipboard, OSD, wallpaper, settings, power

- [ ] L1 Calendar opens on the local month with today highlighted; previous/next navigation works across year boundaries; system local date/time and locale are used; no account is required.
- [ ] L2 Clock matches local time across midnight and a simulated timezone change; bar precision matches the seconds setting.
- [ ] L3 Clipboard captures real text and image copies through `cliphist`; search, restore-to-clipboard, delete, and clear work.
- [ ] L4 Selecting a clipboard entry restores it to the clipboard and closes the picker; paste in the target app inserts it. Automatic paste into the previous app is not claimed in v1.
- [ ] L5 Clipboard history enforces its limit, clears on logout when enabled, pauses capture, and clears on demand; sensitive copies marked by the source app are not stored.
- [ ] L6 Clipboard contents never appear in logs, config, or on the lock screen.
- [ ] L7 Volume, microphone mute, output-change, and brightness OSDs appear briefly, replace duplicates instead of stacking, and match real values; brightness OSD is absent when no backlight exists.
- [ ] L8 Wallpaper picker lists real local images, marks the current one, applies fit mode and selection, and updates palette only when dynamic accent is enabled.
- [ ] L9 Settings categories (Appearance, Typography, Animations, Desktop, Lock screen, System) apply changes live where possible and state clearly when a restart is required.
- [ ] L10 Unsupported settings are unavailable with a reason (for example power profiles without `power-profiles-daemon`, night light without `hyprsunset`); no toggle pretends to work.
- [ ] L11 Power menu actions lock, log out, suspend, restart, and shut down through real OS/session paths; restart/shutdown/suspend require confirmation; no action is simulated.
- [ ] L12 Cancelling a confirmation leaves the session untouched. Power actions unavailable in the current session are disabled with a reason.

## M. Configuration persistence

- [ ] M1 Change at least one setting in every group; restart only the shell, then the whole session: all changes persist.
- [ ] M2 Lock-screen settings (clock format, seconds, date pattern, wallpaper, optional battery) apply on the next lock and on relock after restart.
- [ ] M3 Invalid types fall back to defaults with visible warning; unknown keys from a newer version are preserved.
- [ ] M4 Corrupt `config.json` loads `.bak`, or defaults if `.bak` is also invalid, and reports the problem without silently overwriting both files.
- [ ] M5 Reset-to-defaults works and does not delete user wallpapers or clipboard data unexpectedly.
- [ ] M6 Palette cache is keyed by wallpaper path/size/mtime and is refreshed when the image changes; a stale cache does not color the lock screen incorrectly.

## N. Missing dependencies and service failures

Run each failure on a disposable test session; restore services afterward.

- [ ] N1 `hypridle` stopped: manual lock still works; settings diagnostics reports that idle/pre-sleep locking is not ready.
- [ ] N2 PipeWire/WirePlumber stopped: audio rows show unavailable; media, network, bar, lock, and launcher still work.
- [ ] N3 NetworkManager stopped: network rows disable with a reason; no stale network SSIDs remain; shell stays usable.
- [ ] N4 BlueZ stopped or adapter absent: Bluetooth unavailable/hidden as specified; no crash.
- [ ] N5 UPower stopped or no battery: battery rows and lock battery line hide; no invented percentage.
- [ ] N6 `power-profiles-daemon` absent: profile selector hidden; battery still works.
- [ ] N7 `brightnessctl` missing or no backlight: brightness control hidden with a settings explanation; no external DDC fallback is claimed.
- [ ] N8 `hyprsunset` missing: night-light control unavailable; no fake warmth.
- [ ] N9 `cliphist` or `wl-clipboard` missing: clipboard history unavailable; shell still starts and launches apps.
- [ ] N10 Lock helper failed or locker missing: clear user-visible failure; no false "locked" state.
- [ ] N11 After restoring each service, the affected component recovers without restarting unrelated parts of the shell.
- [ ] N12 A broken optional component never prevents shell startup or covers the desktop with an error dialog. Errors are logged once per state change, not repeatedly.

## O. Recovery

- [ ] O1 Locker killed while locked: session remains covered (fail closed). Recovery through a spare TTY/session termination works as documented; unlock on restart never happens automatically.
- [ ] O2 Main shell killed while unlocked: systemd restarts it with backoff; the desktop recovers; shortcuts re-register.
- [ ] O3 A lock surface frozen while locked can be recovered from a TTY or VM snapshot without exposing desktop content.
- [ ] O4 Hyprland reload/restart of Aether components leaves no duplicate panel, duplicated IPC target, or stale layer surface.
- [ ] O5 A failed shell reload leaves the previous known-good configuration or restarts cleanly; the locker is never reloaded while locked.
- [ ] O6 Installer backup can be restored (Phase 8) after a failed installation without losing the previous Quickshell/Hyprland/PAM configuration.

## P. Performance and privacy

- [ ] P1 Idle 10-minute run: no persistent timer loop, excessive wakeups, or rising CPU; record process CPU and memory for shell and locker.
- [ ] P2 Open/close every overlay 20 times: no growing item count, process count, memory, or log spam; closing transitions unload lazy content.
- [ ] P3 One event-driven update path: stopping a service and restarting it does not create duplicate handlers, watchers, or processes.
- [ ] P4 Animations do not animate layout loops, blur kernels, or per-digit elements; performance is acceptable on the test GPU.
- [ ] P5 No telemetry or unexpected outbound connections. Only configured network features (NetworkManager, future approved weather) and user-initiated actions use the network.
- [ ] P6 Logs contain no passwords, Wi-Fi passphrases, notification bodies, clipboard contents, SSIDs, or PAM responses.
- [ ] P7 File permissions: Aether config/cache/state are readable only by the user; PAM policy is root-owned as installed; no plaintext secrets exist in Aether files.
- [ ] P8 Lock screen IPC exposes only `request(): bool`; shell IPC exposes no credential, unlock, reload-while-locked, or arbitrary command primitive.

## Q. Installation and deployment (Phase 8)

- [ ] Q1 Fresh Arch VM: the GitHub one-command installer (and the clone form) checks Arch/non-root, explains the package and file plan, asks for confirmation, installs the required packages, enables the services, installs `/usr/local/bin/aether`, and succeeds.
- [ ] Q2 Declining confirmation makes no package or file changes.
- [ ] Q3 Existing Quickshell, Hyprland Lua, hypridle, helper, `/usr/local/bin/aether`, PAM, and user-unit files are backed up before any change; nothing is silently overwritten.
- [ ] Q4 Hyprland changes are Lua (`hyprland.lua` plus modules); no `hyprland.conf` is created or modified.
- [ ] Q5 `/etc/pam.d/aether-lock` is installed only with explicit confirmation (or `--yes`) and backup; missing/declined PAM leaves a clear unavailable state, not a fake login.
- [ ] Q6 Uninstall removes the command and files using documented steps; packages and enabled services remain, and the user can recover a working session even if the lock screen fails.
- [ ] Q7 `docs/installation.md` and `docs/troubleshooting.md` match what the installer actually does.
- [ ] Q8 `aether` from a local TTY starts UWSM-managed Hyprland; the session reaches `graphical-session.target`, both Aether services start, and the power menu offers logout.
- [ ] Q9 `aether` inside Hyprland starts the Aether services when they are stopped and prints "Aether is already running." when the shell is active.
- [ ] Q10 `aether` refuses root, an SSH session, another graphical session, and an already active UWSM session, with a clear message and no nested session.
- [ ] Q11 Installer `--yes`, `--no-packages`, `--no-services`, `--no-pam`, and non-TTY behavior match the documented options; failed service starts appear under `Action needed` with retry commands.

## Status record

| Area | Environment tested | Result | Evidence |
| --- | --- | --- | --- |
| A–Q | Not run (no Arch/Hyprland runtime on this Windows host) | Not run | Windows static/logic checks only; see [feature-matrix.md](feature-matrix.md) |
