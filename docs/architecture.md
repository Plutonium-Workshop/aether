# Aether Architecture

**Status:** Design implemented in source (`shell/`, `hyprland/`, `systemd/`, `scripts/`). Windows static checks pass. Not loaded or tested on Arch Linux + Hyprland yet.  
**Verified baseline:** 23 December 2026. Sources are listed at the end.

## 1. Goals and constraints

Aether is a complete desktop shell for Arch Linux on Hyprland. It must:

- Present one coherent visual and interaction system across every surface.
- Keep system integration separate from presentation.
- Fail visibly and safely when an optional service is missing.
- Never expose a fake lock screen, fake system state, or fake authentication.
- Be editable and statically checked from Windows, while running only on Linux.
- Use native Linux interfaces where Quickshell already provides them. Add command-line tools only where Quickshell has no suitable API.

The hard platform facts below change the design:

| Fact | Consequence |
| --- | --- |
| Hyprland 0.57 dropped legacy `.conf` configuration. | All Aether Hyprland configuration is Lua: `hyprland.lua` plus `require()`d modules. Do not write `hyprland.conf` snippets. |
| Quickshell 0.3.2 is current in Arch Extra and supports Qt 6.12. | Set Quickshell **0.3.2 or newer** as the baseline. It includes fixes relevant to PAM subprocess failures, reentrant session-lock changes, NetworkManager restarts, accessibility, and Hyprland workspace addresses. |
| Quickshell session lock uses `ext-session-lock-v1`. | The lock screen is a protocol lock, not a fullscreen layer-shell window. A crash while locked keeps the session hidden and locked. |
| Quickshell exposes native modules for PAM, Hyprland, PipeWire, NetworkManager, Bluetooth, MPRIS, notifications, and UPower. | Use these modules instead of shelling out to `pactl`, `nmcli`, `bluetoothctl`, `playerctl`, or `notify-send` for normal operation. |
| Quickshell 0.3.2 has **no clipboard history module**. Its `clipboardText` property is empty on Wayland unless a Quickshell window has focus. | Clipboard history uses `wl-clipboard` and `cliphist`, with `wl-paste --watch`, not `Quickshell.clipboardText`. |
| Quickshell restricts runtime access to files inside the config root. | Install assets, themes, and default config inside the `aether` config root. QML must not use `../` to reach repo files at runtime. |
| Hyprland 0.57 recommends `hyprshutdown` for exit. | Use UWSM for session lifecycle and logout, with a documented fallback. |

## 2. Runtime view

Aether runs as two Quickshell processes in one session. They are separate for security and reload isolation.

```text
UWSM-managed Hyprland 0.57 session (Wayland, Lua config)
│
├── aether-lock.service  →  qs --no-duplicate -p .../lock.qml
│     └── WlSessionLock (ext-session-lock-v1) + PamContext
│         shared LockService: full lock layout on every output
│         one PAM conversation, one shared input state
│         no bar, no network/Bluetooth, no launcher, no unlock IPC
│
├── aether-shell.service →  qs -c aether
│     ├── background wallpaper layer
│     ├── top bar (one per screen)
│     ├── overlays: launcher, control center, notifications, media,
│     │   calendar, clipboard, power, overview, settings, OSD
│     └── services: PipeWire, NetworkManager, BlueZ, MPRIS,
│         notifications, UPower, Hyprland, config, palette
│
├── hypridle
│     └── lock_cmd → aether-lock-request → IPC target `lock` → aether-lock
│
├── optional: cliphist capture watchers (wl-paste --watch cliphist store)
├── optional: hyprsunset
└── system D-Bus services:
      NetworkManager, BlueZ (bluetooth.service), UPower,
      power-profiles-daemon (optional), systemd-logind,
      PipeWire + WirePlumber, xdg-desktop-portal-hyprland
```

### 2.1 Why the locker is a separate process

Running the lock screen inside the main shell couples authentication to the code that reloads most often, holds the most dependencies, and has the largest attack surface.

| Event | Main shell only (rejected) | Separate locker (chosen) |
| --- | --- | --- |
| Shell QML edit triggers reload while locked | Lock surface and auth state can be rebuilt at the wrong time. | Locker disables file watching; the main shell reloads independently. |
| Shell crashes while locked | Desktop may become visible or lock state is lost with the process. | Locker is unaffected. If the **locker** dies, the compositor keeps the session locked and hidden. |
| Bug in a media or network service | Can affect the lock screen. | Blast radius is limited to the locker's small dependency set. |

Tradeoff: two Quickshell processes use more memory than one, and both need the config root and theme files. This is accepted for a security surface. The locker imports only what it needs.

### 2.2 Process supervision and failure behavior

- `aether-shell.service` and `aether-lock.service` are systemd user units started with the graphical session. `aether-lock` starts resident and idle so a lock request does not pay process-startup time.
- The locker runs with `QS_DISABLE_FILE_WATCHER=1` and sets `Quickshell.watchFiles = false`. QML edits take effect only in a later session or after an explicit unlock and restart.
- Both units use single-instance protection (`--no-duplicate` / `-n`). A second copy must exit, not fight over protocol objects.
- Main shell crashes do not stop the locker. Systemd restarts the main shell with a short backoff.
- Locker crashes **while locked** fail closed: do not call `locked = false` from a destruction handler, and do not assume a restart can clear an existing compositor lock. Recovery is documented in [development.md](development.md) and the lock screen guide.
- Locker crashes **while idle** may be restarted by systemd. A health/selftest result from the locker is a Phase 3 deliverable.
- If `hypridle` is down, idle and pre-sleep triggers do not fire. Manual lock still works because UI actions call `aether-lock-request` directly. Settings exposes a diagnostics line when `hypridle` or the locker is not ready.
- The installed `aether` command starts Hyprland through UWSM. If the user starts Hyprland directly instead, the Aether user units are started from Hyprland autostart and session-dependent actions (logout, suspend, restart, shutdown) use the session-manager path available to them. An action the session cannot perform is shown unavailable, never simulated.

### 2.3 Lock request path

1. A manual action (bar, power menu, keybind) or `hypridle`'s `lock_cmd` runs `aether-lock-request`.
2. The helper invokes the root-level `lock` IPC handler with the locker's canonical absolute path:

   **ARCH LINUX TERMINAL**

   ```bash
   qs ipc --any-display -p "$HOME/.config/quickshell/aether/lock.qml" call lock request
   ```

   `--any-display` avoids display-filter failures when a keybind, `hypridle`, or a systemd unit lacks or mismatches `WAYLAND_DISPLAY`. Quickshell IPC can exit 0 while printing an error, so the helper accepts only exit 0 plus stdout exactly `true`. Anything else is a visible failure: concise stderr, nonzero exit, and a best-effort `notify-send` warning that the screen was not locked. It never evaluates IPC output. This targets one locker path; Aether v1 supports one graphical session per user.
3. The locker sets `WlSessionLock.locked = true`. It does not start PAM until the compositor reports `secure`. Every lock surface renders the full lock layout from one shared state; no output is assumed to own keyboard focus.
4. Only `PamResult.Success` sets the success latch. After that, the locker releases `locked = false` immediately. No IPC function can unlock or quit the locker, and no timer can unlock it.
5. On unlock, the locker asks logind to clear any lock hint with `loginctl unlock-session`. `hypridle`'s `unlock_cmd` stays empty, so this signal never controls unlocking.
6. `hypridle` uses `loginctl lock-session` for idle and pre-sleep locking. Its `lock_cmd` invokes the same helper. Manual lock and logind-triggered lock share one idempotent path.

**Phase 3 pre-work gate:** before lock UI work, a minimal `lock.qml` must prove on Quickshell 0.3.2 and Hyprland 0.57.2 that a root-level `IpcHandler` for target `lock` registers and answers while idle and while locked, including with `WAYLAND_DISPLAY` unset. Do not nest the handler inside `WlSessionLock`; Quickshell issue #887 reports registration failure there. If this spike fails, stop Phase 3 and revise the request transport. The exact contract is in [lockscreen.md](lockscreen.md#25-lock-request-ipc-contract).

`ext-session-lock-v1` is provided by Hyprland, not by a helper. `Quickshell.Wayland.WlLayerShell` keyboard focus must never be used as a lock screen; Quickshell's own documentation states that `Exclusive` keyboard focus cannot make a secure lock.

### 2.4 Session entry and the `aether` command

The installer places `scripts/linux/aether` at `/usr/local/bin/aether`. The command has two paths:

- **Inside Hyprland** (`HYPRLAND_INSTANCE_SIGNATURE` and `WAYLAND_DISPLAY` are set): imports the Wayland variables into the systemd user manager, starts `aether-lock.service`, starts `aether-shell.service` if it is not already active, and otherwise reports that Aether is already running. This works for UWSM and direct Hyprland sessions.
- **On a local TTY outside a graphical session**: refuses root, SSH sessions, sessions with another graphical display, and an already active UWSM session. It checks for `qs`, UWSM, and `/usr/share/wayland-sessions/hyprland.desktop`, then replaces itself with `uwsm start -e -D Hyprland hyprland.desktop`. UWSM creates `wayland-wm@hyprland.desktop.service`, reaches `graphical-session.target`, and starts the enabled `aether-lock.service` and `aether-shell.service`. That unit name is what `PowerService` probes for UWSM-managed logout support.

The command never unlocks the session and handles no credentials.

## 3. Source and install layout

One source tree, one installed Quickshell config root:

```text
Source repo                         Installed runtime copy
aether/                             ~/.config/quickshell/aether/
├── shell/shell.qml          ───▶  shell.qml              main entry
├── shell/lock.qml           ───▶  lock.qml               locker entry
├── shell/core/              ───▶  core/
├── shell/ui/                ───▶  ui/
├── shell/services/          ───▶  services/
├── shell/features/          ───▶  features/
├── shell/lockscreen/        ───▶  lockscreen/
├── assets/                  ───▶  assets/
├── themes/                  ───▶  themes/
└── config/defaults/         ───▶  config/defaults/
```

User data is kept outside the installed config root so updates never overwrite it:

| Data | Path | Owner |
| --- | --- | --- |
| User configuration | `${XDG_CONFIG_HOME:-~/.config}/aether/config.json` | Config service |
| User theme overrides | `${XDG_CONFIG_HOME:-~/.config}/aether/themes/` | Config / Theme service |
| Launcher recents | `${XDG_STATE_HOME:-~/.local/state}/aether/launcher.json` | Launcher service |
| Palette cache | `${XDG_CACHE_HOME:-~/.cache}/aether/palette.json` | Theme service |
| Wallpaper thumbnails | `${XDG_CACHE_HOME:-~/.cache}/aether/thumbs/` | Wallpaper feature |
| Lock helper path | `~/.local/bin/aether-lock-request` | Installer |
| `aether` command | `/usr/local/bin/aether` | Installer with `sudo`; existing copy is backed up |
| PAM policy | `/etc/pam.d/aether-lock` | Installer, with confirmation or `--yes`, and backup |

Both entries live at the config root. `shell.qml` runs as the named config `aether` (`qs -c aether`). `lock.qml` runs as an alternate entry file in the same root: `qs --no-duplicate -p ~/.config/quickshell/aether/lock.qml`. Because the entry file's containing directory is the shell root, both entries can use the same `core`, `ui`, and asset files. Use relative directory imports inside the config root (`import "core"`, `import "../core"`, `import "../../services"`) and resolve runtime assets through `Quickshell.shellPath(...)` or `Qt.resolvedUrl`. Do not use Quickshell `qs.*` root-relative imports: Quickshell 0.3.2 resolves their singletons to type objects instead of instances under Qt 6.12, which leaves Aether windows without their theme or config values. Never use `../` to leave the config root.

The helper and units must use canonical absolute paths. Calling the locker with a symlinked path can produce a different config path ID than the running instance, so IPC selection fails.

The installer also installs the packages and service enablement described in [dependencies.md](dependencies.md), the `aether-lock-request` helper, `/usr/local/bin/aether`, the two user units, the Hyprland Lua modules, and the PAM policy. Existing Aether runtime files, helper, command, units, modules, and Hyprland files are backed up before replacement; user config is never overwritten.

## 4. QML layers

The dependency rule is one-way:

```text
shell.qml / lock.qml
        │
        ▼
features/ + lockscreen/      screens and complete interactions
        │
        ├───────────────┐
        ▼               ▼
ui/ (pure visuals)    services/ (system state + actions)
        │               │
        └───────┬───────┘
                ▼
core/ (Theme, Type, Space, Shape, Motion, Config, Format, JS logic)
```

### 4.1 `core/`

Shared singletons and pure helpers only:

- `Theme` — semantic color tokens, tonal roles, dynamic accent state, contrast-guarded palette.
- `Typography`, `Spacing`, `Shape`, `Motion` — design tokens from [design-system.md](design-system.md).
- `Config` — load, validate, merge defaults, write atomically, emit change signals.
- `Format` — date/time formatting, file sizes, percentages, duration formatting.
- Pure JS libraries for palette math, fuzzy app search scoring, and state formatting.
- No `Quickshell.Networking`, `Pipewire`, `Bluetooth`, `Mpris`, `Pam`, or window types here.

### 4.2 `ui/`

Reusable presentation primitives with no knowledge of where data comes from:

- Surfaces and panels, icon wrapper, icon button, text field, slider, toggle, list row, section header, segmented control, status dot, progress line, focus ring, empty state.
- State is passed in through properties; actions go out through signals. A slider emits `moved(value)`; it does not know PipeWire or `brightnessctl`.
- Every primitive supports hover, pressed, focused, disabled, and selected states where applicable.
- Uses shared tokens only. No hard-coded component colors, radii, or durations.

### 4.3 `services/`

System adapters, one singleton per domain, created once at the shell root:

| Service | Owns | Backing interface |
| --- | --- | --- |
| `WorkspaceService` | Workspaces, focused workspace, monitors, dispatch | `Quickshell.Hyprland` |
| `AudioService` | Default sink/source, volume, mute, devices | `Quickshell.Services.Pipewire` |
| `NetworkService` | Wi-Fi adapters, networks, connect/disconnect, errors | `Quickshell.Networking` |
| `BluetoothService` | Adapter state, devices, pair/connect/trust | `Quickshell.Bluetooth` |
| `MediaService` | Player list, active player, metadata, controls | `Quickshell.Services.Mpris` |
| `NotificationService` | Notification server, tracked list, DND, toast queue | `Quickshell.Services.Notifications` |
| `PowerService` | Battery, power profile, suspend/reboot/poweroff/logout confirmations | `Quickshell.Services.UPower`, `systemctl`, `uwsm` |
| `LauncherService` | Installed applications, recents, favorites, search | `DesktopEntries`, state file |
| `BrightnessService` | Backlight value and set | `brightnessctl` (no polling) |
| `ClipboardService` | History list, search, restore, clear, enable/limit | `cliphist`, `wl-clipboard`, helper |
| `WallpaperService` | Wallpaper path, fit mode, apply, palette update | `ColorQuantizer`, `FileView` |
| `LockService` (inside `lockscreen/`, locker only) | Lock state machine, PAM conversation | `WlSessionLock`, `PamContext` |

Contracts are documented in each service header comment and verified in QML on Linux. Use plain QML properties and signals; do not add an unnecessary interface layer.

Services must:

- Expose an `available` state and a human-readable `unavailableReason`.
- Keep errors as data for the UI, never as silent failures.
- Avoid logging user content, credentials, SSIDs, or notification bodies.
- Never poll when the backend is event-driven.
- Restore gracefully when NetworkManager, PipeWire, BlueZ, UPower, or player services restart.

### 4.4 `features/` and `lockscreen/`

Each feature owns its visual composition, keyboard handling, and local view state. It reads services through their contracts. Features do not start duplicate service objects per monitor.

- **Per-screen surfaces** (background, bar) use `Variants { model: Quickshell.screens }` with each window bound to its injected screen.
- **Focused-monitor overlays** (launcher, control center, calendar, media, notifications, clipboard, power, overview, OSD) have one instance on the focused screen. Close them when focus moves to another output or when the output disappears.
- **Global modal overlay** (settings) uses one layer-shell surface with exclusive keyboard focus and an internal scroll area; it is not an xdg window.
- **Lazy loading**: overlays load on open and unload after the closing transition. Persistent services stay at the root. This avoids creating delegates for closed panels.
- **Keyboard focus**: the overlay surface requests exclusive layer-shell keyboard focus (`WlrKeyboardFocus.Exclusive`) while a panel is open and uses `WlrKeyboardFocus.None` when it closes. It uses no separate Hyprland focus grab. It closes when the focused output changes.
- **Icons and fonts** are loaded from the config root; no download happens at runtime.

### 4.5 Service API notes verified for this plan

These are the specific documented facts the implementation will start from. Exact property names beyond these are checked against the 0.3.2 reference during each phase and on Linux.

| Need | Verified API or tool |
| --- | --- |
| App list and launch | `DesktopEntries.applications`; `DesktopEntry.execute()` exists. Quickshell does not provide usage-based sorting, so recents/favorites are Aether state. |
| Palette | `ColorQuantizer` with `source`, `depth`, `rescaleSize`, and read-only `colors`. |
| Session lock | `WlSessionLock.locked`, `secure`, and a default `surface` component; the surface must create a `WlSessionLockSurface`. |
| PAM | `PamContext(config, user)`, `start(): bool`, `abort()`, `respond(response)`, `completed(result)`, `error(error)`, `pamMessage()`, `active`, `message`, `responseRequired`, `responseVisible`, `messageIsError`. `PamResult` = `Success`, `Failed`, `MaxTries`, `Error`. `error()` is always followed by `completed(Error)`. `respond()` is valid only when `responseRequired` is true. Only the `auth` PAM type is supported. |
| Hyprland | `Quickshell.Hyprland` workspace/monitor objects and `GlobalShortcut` using `hyprland_global_shortcuts_v1`. Lua binds use `hl.dsp.global("appid:name")`. |
| PipeWire | `Pipewire.defaultAudioSink`, `defaultAudioSource`, `preferredDefaultAudioSink`, and node audio controls. |
| Network | `Quickshell.Networking` is backed by NetworkManager over D-Bus. |
| Notifications | `NotificationServer` implements the freedesktop notification specification; only one process can own `org.freedesktop.Notifications`. |
| Media | `MprisPlayer`; check each player's capability flags because MPRIS compliance varies. |
| Power | `UPower`, `PowerProfiles`; power profile control requires `power-profiles-daemon`. |
| Clock | `SystemClock` with configurable precision; minute precision on the bar when seconds are hidden. |
| Clipboard | No native history API; use `wl-clipboard` 2.3.0 + `cliphist` 0.7.0. `CLIPBOARD_STATE=sensitive` is honored by this combination. |
| Brightness | `brightnessctl -m` for on-demand read/write; no continuous polling. |

### 4.6 IPC and shortcuts

Each feature can expose a small `IpcHandler` target for Hyprland binds and test scripts. The locker exposes only `request(): bool` on target `lock`, registered at the root of `lock.qml` as a sibling of `WlSessionLock`; nesting inside a lock surface is forbidden because of Quickshell issue #887. There is no unlock, quit, reload, user-change, or credential function over IPC. The helper targets the canonical lock path with `--any-display`; the full contract is in [lockscreen.md](lockscreen.md#25-lock-request-ipc-contract).

Main-shell IPC targets: `launcher`, `controlCenter`, `notifications`, `media`, `calendar`, `clipboard`, `power`, `overview`, `wallpaper`, `settings`. The OSD has no IPC target; brightness keys call `GlobalShortcut` handlers instead. `qs ipc call` arguments and return types must be explicit; functions without explicit types are not registered.

Default user-facing shortcuts are Hyprland keybinds, configurable in the installed Hyprland module. Defaults:

| Action | Binding | Mechanism |
| --- | --- | --- |
| Launcher | `SUPER + Space` | `hl.dsp.global("aether:launcher")` |
| Workspace overview | `SUPER + Tab` | `hl.dsp.global("aether:overview")` |
| Clipboard history | `SUPER + V` | `hl.dsp.global("aether:clipboard")` |
| Lock | `SUPER + L` | `hl.dsp.exec_cmd("$HOME/.local/bin/aether-lock-request")` |
| Control center | none by default | Right bar cluster; a bind can be added by the user. |

The shell registers `GlobalShortcut` objects with `appid: "aether"`. Only one instance may register them; `--no-duplicate` protects this.

## 5. Central configuration

There is one user configuration file: `~/.config/aether/config.json`. Settings, lock options, theme choices, and feature preferences are all read and written through `Config`. QML files do not own preferences.

Rules:

1. `config/defaults/config.json` is the source of truth for defaults. User config is merged over defaults.
2. `schemaVersion` is an integer. Migrations run in order before validation. Unknown keys are preserved so an older shell does not erase a newer setting, but invalid types fall back to defaults.
3. Writes go to `config.json.tmp`, are parsed and validated, then replace `config.json` with an atomic rename. The previous valid file is kept as `config.json.bak`.
4. On a parse error, the app tries `.bak`, then defaults. It shows a user-visible warning; it does not silently reset the file.
5. Settings apply live through change signals. Only settings that cannot apply live (for example, session units) say so.
6. The locker reads config read-only. It re-reads lock-specific values when entering the lock state; it never writes user config. In the locker process, `Config` writes are disabled by default (`writeEnabled: false`); only `shell.qml` calls `Config.enableWrites()`.
7. Palette cache is separate from config and is keyed by wallpaper path, size, and modification time. The locker loads the cached palette rather than recomputing from a 4K image while locking.
8. Secrets are never stored in config. Wi-Fi passphrases go through NetworkManager. PAM responses stay in memory.

Setting groups (full key reference in [configuration.md](configuration.md)):

- **Appearance:** theme preset, accent mode (`frost`, `signal`, `dynamic`), wallpaper, fit mode, surface opacity, reduced motion.
- **Typography:** UI family, monospace family, display family, scale.
- **Desktop:** bar modules and order, workspace behavior, launcher favorites and recents policy, overlay behavior.
- **Lock screen:** 12/24-hour time, seconds, date pattern, clock scale, lock wallpaper source, extra dim, optional battery indicator (read-only UPower).
- **System:** audio defaults display, notification previews and DND, clipboard enabled/limit/clear-on-logout, night-light default. These are preferences; actual device state stays in the system services.

## 6. Security and privacy boundaries

- Locking depends only on `WlSessionLock` and PAM. Never hide the shell behind a fullscreen window and call it locked.
- The locker process has no network, Bluetooth, media, launcher, or notification imports. Its only optional indicator is battery through a read-only UPower adapter. Network and Bluetooth indicators are not offered on the lock screen in v1.
- Every lock surface shares one PAM conversation and one input state. Keyboard focus belongs to the compositor; all surfaces render the field and mirror the draft, so no chosen output must hold focus.
- PAM responses are never written to logs, files, config, IPC, or error reports. `console.log` must not receive field text.
- The input field clears on submit, failure, cancellation, and success. Qt/QML strings cannot be guaranteed zeroized; the documentation and settings must not claim memory hardening that Qt does not provide.
- A failed PAM result never unlocks. A missing `/etc/pam.d/aether-lock` shows "Authentication is unavailable" and keeps the screen locked.
- Clipboard history is local and limited. Capture is done by `cliphist`; `CLIPBOARD_STATE=sensitive` is respected with the verified versions, but not every application marks secrets. Defaults: max 50 items, clear on logout, pause and clear controls. Content is never logged.
- Notifications may contain private text. Lock screen does not show notification previews. Notification bodies stay in memory only.
- No telemetry, analytics, or automatic network requests. Weather is deferred; when added later it must be opt-in, with the provider and privacy effect disclosed.

## 7. Failure isolation

| Missing or broken component | Required behavior |
| --- | --- |
| PipeWire / WirePlumber | Audio controls show "Audio unavailable"; media and the rest of the bar continue. |
| NetworkManager | Network rows are disabled with a reason; no stale or invented networks. |
| BlueZ or Bluetooth adapter | No adapter: hide Bluetooth control. Adapter/service failure: disabled row with reason. |
| UPower | Battery and power profile controls are hidden; no fabricated percentage. |
| power-profiles-daemon | Hide profile selector; battery still works through UPower. |
| MPRIS players | No player: no media indicator or panel entry. Incomplete player: disable unsupported buttons using capability flags. |
| Another notification daemon | Log the ownership conflict, do not start a rival daemon, show a settings diagnostic. No fake notification center. |
| `brightnessctl` or no backlight | Hide brightness slider; settings explains why. External DDC control is out of scope for v1. |
| `hyprsunset` | Night-light control is unavailable or hidden; no fake warmth. |
| `cliphist` / `wl-clipboard` | Clipboard history unavailable; shell still starts. |
| Missing wallpaper file | Fall back to the procedural Aether dark background; show a dismissible error. |
| PAM config missing or PAM error | Stay locked; show "Authentication is unavailable"; log no credentials. |
| Locker process dies while locked | Session stays covered and locked (fail closed). Recovery needs a TTY or session restart. |
| Hyprland IPC unavailable | Workspace indicator shows disconnected state; shell surfaces remain usable. |

Optional components are never allowed to prevent the shell root from loading. Use `Loader`/conditional bindings only where a component would otherwise instantiate a broken backend, and log the reason once rather than every frame.

## 8. Performance rules

- Prefer push/event APIs. Do not poll services on a timer. Clocks use the coarsest precision needed (minutes unless seconds are visible).
- Keep one service instance at the shell root. Never create a `Process`, timer, or backend connection inside a per-monitor delegate.
- Load heavy overlays on demand; destroy their items after the closing animation.
- Use `Image.sourceSize` for wallpapers and thumbnails; quantize at `rescaleSize: 64`, `depth: 3` only when the wallpaper changes.
- Wallpaper is static: set `updatesEnabled: false` after a successful frame where supported, and avoid live wallpapers in v1. No continuous blur animation.
- Use opacity and small transforms. Avoid animating layouts, shaders, blur size, or per-digit clock elements.
- Refresh brightness on panel open, after a set, or when Aether handles the brightness key. Do not poll sysfs.
- Cache thumbnails and the palette. Bound caches and clipboard history.
- Log once per failure state transition, not per retry or per binding evaluation.

## 9. Accessibility rules

- Every actionable control is reachable by keyboard, has a visible focus ring, and has an accessible name and role.
- Hover-only controls do not hide required actions. Pointer targets are at least 36×36 logical pixels; slider hit areas are 36 px high even when the visible track is 4 px.
- State is never communicated by color alone: add text, icon shape, position, underline, or count.
- Body text meets WCAG AA contrast (4.5:1) on its actual surface; controls and focus indicators meet 3:1. The lock screen uses a minimum readability veil so contrast does not depend on the wallpaper.
- Reduced motion removes translation, scale, parallax, and looping motion; state changes remain clear. Text scaling and the 4 px spacing grid keep layouts usable at larger type.
- Icon-only buttons get tooltips and accessible names. Iconography is not emoji.

## 10. Architecture decisions and tradeoffs

| ID | Decision | Alternative and tradeoff |
| --- | --- | --- |
| ADR-01 | Separate resident locker process (`lock.qml`) with one shared state across all lock surfaces. | Same process is simpler and lighter, but reloads/crashes touch the auth surface. Security wins. |
| ADR-02 | One config root with `shell.qml` and `lock.qml` entries. | Two config roots isolate code better but duplicate shared theme/QML files or need import-path setup. The alternate entry keeps one root and still uses separate processes. |
| ADR-03 | Hyprland Lua configuration only. | Legacy `.conf` has wider example coverage but is no longer loaded by Hyprland 0.57. Target current stable. |
| ADR-04 | Draw wallpaper inside Quickshell; no `hyprpaper`. | `hyprpaper` survives shell restarts and can be lighter, but adds an IPC daemon and two sources of truth. In-shell wallpaper simplifies picker, crossfade, palette, and lock synchronization. Tradeoff: a shell crash removes the background until restart. |
| ADR-05 | Native Quickshell modules first; CLI tools only where no module exists. | CLI wrappers are easy to prototype but add parsing, latency, and duplicate state. Native modules reduce polling and improve updates. |
| ADR-06 | `cliphist` + `wl-clipboard` for history. | Quickshell 0.3.2 has no history API and its clipboard property is focus-bound. Spawning watchers is the supported Hyprland approach. |
| ADR-07 | UWSM manages the session, and the installed `aether` command starts Hyprland through UWSM. | Starting Hyprland directly has fewer packages, but clean logout, environment propagation, and systemd unit binding are manual. Without UWSM, Aether user units are started from Hyprland autostart and session-dependent power actions rely on the available session manager path. Direct Hyprland remains a documented fallback. |
| ADR-08 | Central JSON config with schema version and atomic replace. | QML-local settings are simpler per feature but violate one-source-of-truth and are hard to migrate. |
| ADR-09 | Dedicated `/etc/pam.d/aether-lock` policy, password-only baseline, optional fingerprint. | Using `login` inherits unrelated policies such as `pam_nologin`/`pam_shells`. A dedicated policy can include `system-auth` cleanly. |
| ADR-10 | No weather in v1. | Weather needs a provider, API key handling, geolocation, and network failure policy. Do not show a fake temperature. Add it only after approval of a concrete provider. |

## 11. Deferred items

- Weather on the lock screen and bar. Not in v1 (approved scope decision; see the README scope table).
- Live workspace previews; v1 overview uses real workspace metadata and window counts, not screencopy. Live preview is optional later and only while open.
- External-monitor DDC/CI brightness.
- Calendar event accounts.
- Clipboard paste injection into another application. Not in v1 (approved scope decision): selecting an entry restores it to the clipboard and closes the picker; it does not synthesize keystrokes.
- System-tray support (not requested in the first scope).
- Full Polkit agent UI. Aether can use a separate agent such as `hyprpolkitagent`; if it later implements one, that is a separate service.
- Lock-screen fingerprint as a default. It is opt-in and only after Linux validation.

## 12. Verification register

Before Phase 3/5 code is considered usable on Linux, confirm these against the installed 0.3.2/Qt 6.12 modules and real hardware:

1. Root-level `lock` IPC handler registers and answers on `lock.qml` while idle and while locked; `qs ipc --any-display -p ... call lock request` works with `WAYLAND_DISPLAY` set and unset; the helper accepts only exit 0 plus exact `true` and rejects IPC errors printed with exit 0. Issue #887 must not reproduce with root placement. The locker config shares the `core` modules and assets with `shell.qml`.
2. PAM: prompt sequence with password and, separately, fingerprint fallback; cancellation; failure; success; `error()` followed by `completed(Error)`; `MaxTries`; missing PAM config; `pam_faillock` lockout message preservation; fresh prompt after `Failed`.
3. `WlSessionLock`: all outputs covered with the full layout, one shared state, keyboard focus and input working on each output, hotplug during lock, output removal, suspend/resume and VT switch, and fail-closed behavior if the locker exits.
4. `GlobalShortcut` registration with Hyprland 0.57 Lua binds; single-instance collision behavior.
5. `Quickshell.Hyprland` workspace switching and monitor data with Hyprland 0.57.
6. NetworkManager connect/disconnect with secured Wi-Fi and errors; NetworkManager restart recovery.
7. PipeWire device changes and default sink switching.
8. Bluetooth adapter absent, adapter off, pairing failure, device connect.
9. Notification ownership conflict, actions, replacement, expiry, DND, reload behavior.
10. `loginctl`/UWSM logout, suspend, restart, shutdown from an active local session.
11. Brightness permissions with `brightnessctl` and absence of a backlight.
12. `hypridle` lock trigger and `before_sleep_cmd` ordering.

## Sources checked

All checked 23 December 2026:

- Quickshell 0.3.2 documentation: <https://quickshell.org/docs/v0.3.2/> — module listing, `WlSessionLock`, `WlSessionLockSurface`, `PamContext` and `PamResult`/`PamError`, PAM configuration notes, `ColorQuantizer`, `DesktopEntries`, `IpcHandler`, `GlobalShortcut`, installation and distribution guides, changelog.
- Quickshell IPC behavior: [issue #452](https://github.com/quickshell-mirror/quickshell/issues/452) and [issue #742](https://github.com/quickshell-mirror/quickshell/issues/742) (`WAYLAND_DISPLAY` filtering, `--any-display`); [issue #887](https://github.com/quickshell-mirror/quickshell/issues/887) (`IpcHandler` inside `WlSessionLock`, open at check date).
- Arch Linux packages: [quickshell 0.3.2-1](https://archlinux.org/packages/extra/x86_64/quickshell/), [hyprland 0.57.2-5](https://archlinux.org/packages/extra/x86_64/hyprland/).
- Hyprland 0.57 release notes: <https://hypr.land/news/update57>; Hyprland wiki for Lua autostart, binds, window rules, layer rules, IPC, `hypridle`, `hyprsunset`, `hyprpolkitagent`, UWSM.
- Arch package file list for [hyprland 0.57.2-5](https://archlinux.org/packages/extra/x86_64/hyprland/files/) (`hyprland.desktop`, `hyprland-uwsm.desktop`, `hyprland-portals.conf`); [uwsm(1)](https://man.archlinux.org/man/extra/uwsm/uwsm.1.en) (`start` options and Desktop Entry IDs).
- Wayland `ext-session-lock-v1`: <https://wayland.app/protocols/ext-session-lock-v1>.
- Hyprland clipboard managers and `cliphist`: <https://wiki.hypr.land/useful-utilities/clipboard-managers/>; <https://github.com/sentriz/cliphist>.
- Arch packages for `cliphist`, `wl-clipboard`, `upower`, `pipewire`, `wireplumber`, `networkmanager`, `bluez`, `brightnessctl`, `uwsm`.
