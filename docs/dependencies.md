# Aether Dependencies

**Verified:** 23 December 2026 against upstream documentation and Arch Linux package pages.  
**Not verified on Arch:** None of these packages have been installed or exercised by Aether yet. After confirmation, the installer installs the packages below with `sudo pacman -S --needed` and enables their services. Package installation and service startup have not been run on Arch yet. Package names can change on a rolling release; verify at install time.

## 1. Environment split

| Environment | Purpose | What is installed |
| --- | --- | --- |
| Windows development PC | Edit source, lint QML syntax, validate JSON/tokens, run isolated QtQuick previews, use Git. | Git, VS Code, Qt 6.12 Windows SDK, optional Python/Node only for developer convenience. |
| Arch Linux test/runtime machine | Run Hyprland, Quickshell, system services, PAM, hardware integration. | Everything in the runtime tables below. |

Do not install Arch packages on Windows. Do not expect Quickshell/Hyprland to run natively on Windows.

## 2. Windows development dependencies

Inspected on this PC on 23 December 2026: Git 2.56.0.windows.2, Node 24.21.0, Python 3.14.8, VS Code, Windows PowerShell 5.1. `qmllint`, `qmlformat`, and `qmlls` are **not** on `PATH` yet because Qt is not installed.

| Tool | Status / version | Why it is needed | Required? |
| --- | --- | --- | --- |
| Git for Windows | 2.56.0 installed | Version control; includes Git Bash if needed. | Yes |
| Visual Studio Code | Installed | Editing; QML syntax, linting, formatting integration. | Recommended |
| Qt Extension (`TheQtCompany.qt-qml`) | Not installed | QML language support, `qmlls` integration, document links. | Recommended |
| Qt 6.12.x SDK for Windows (MSVC 2022 64-bit or MinGW 64-bit) | Not installed | Provides `qmllint`, `qmlformat`, `qmlls`, and `qml` runtime for the isolated preview harness. Match the Quickshell/Qt series (Arch currently uses Qt 6.12.1). No C++ build is planned. | Yes for validation |
| Windows PowerShell 5.1+ | Installed | Project setup and validation commands in this documentation. | Yes |
| Python 3 | 3.14.8 installed; optional | Optional doc/contrast scripts. The product does not depend on Python. | No |
| Node.js | 24.21.0 installed; optional | Optional pure-JS unit checks during design-system work. Not a runtime dependency and not required to run Aether. | No |
| Arch Linux VM / spare machine | Not set up | Required later for any real runtime validation. | Yes for Linux testing |

Notes:

- Qt 6.12 is the current series and the last series supporting Windows 10 (1809+); Windows 11 is supported.
- Qt Online Installer requires a Qt Account. Install the Qt 6.12.x **MSVC 2022 64-bit** (or MinGW 64-bit) kit and its bundled QML tools. No full Qt Creator install is required for command-line checks.
- `qmlformat`, `qmllint`, and `qmlls` parse QML syntax without a Linux runtime, but they **cannot resolve `Quickshell.*` modules** on Windows. Full type-aware checks happen on Arch after Quickshell generates `.qmlls.ini`. Aether uses relative directory imports for its own modules because Quickshell 0.3.2's `qs.*` imports misresolve singleton instances under Qt 6.12.

## 3. Arch Linux runtime dependencies

All packages below are in the official **Extra** or **Core** repositories. None requires AUR at the verified baseline. Versions are the Arch versions seen on 23 December 2026; treat them as a baseline, not a permanent pin. The installer installs the packages in sections 3.1 and 3.2 in one `pacman -S --needed` transaction (except `power-profiles-daemon` when a conflicting power daemon is installed). Section 3.3 is not installed automatically.

### 3.1 Required for the core desktop (installed by the installer)

| Package | Verified version | Why Aether needs it | If missing |
| --- | --- | --- | --- |
| `hyprland` | 0.57.2-5 | Wayland compositor; Lua config; layer shell; `ext-session-lock-v1`; global shortcuts. Minimum **0.57** because Aether uses `hyprland.lua`. | Cannot run |
| `quickshell` | 0.3.2-1 | QML shell runtime with PAM, session-lock, Hyprland, PipeWire, networking, Bluetooth, MPRIS, notifications, UPower, ColorQuantizer. Minimum **0.3.2**. | Cannot run |
| `qt6-svg` | 6.12.x | SVG icons bundled with Aether. Also a Quickshell dependency. | Icons fail |
| `qt6-imageformats` | 6.12.1-2 | WebP wallpaper and image support. | WebP unsupported |
| `pipewire`, `pipewire-pulse`, `pipewire-audio` | 1:1.6.12-1 | Audio graph, Pulse-compatible routing for apps, and Bluetooth audio profiles. | Audio controls unavailable |
| `wireplumber` | 0.5.21-1 | PipeWire session/policy manager. | Audio devices may not appear |
| `networkmanager` | 1.58.1-3 | Backend for `Quickshell.Networking`; Wi-Fi and wired state. Pulls `wpa_supplicant` for Wi-Fi. | Network controls unavailable |
| `bluez`, `bluez-utils` | 5.88-1 | Bluetooth daemon and diagnostic tools. Quickshell talks to BlueZ over D-Bus. | Bluetooth controls unavailable |
| `upower` | 1.91.6-1 | Battery and power device data through `Quickshell.Services.UPower`. | Battery hidden |
| `pam` | 1.7.4-1 (Core) | Authentication library/subprocess used by `Quickshell.Services.Pam`. | Locker cannot authenticate |
| `polkit` | Extra | Authorization for privileged desktop actions. Quickshell also links against it. | Privileged actions may fail |
| `mesa` | Extra | OpenGL userspace drivers used by Hyprland and Quickshell. It does not replace GPU-specific drivers such as NVIDIA's. | Compositor may not start on some systems |
| `brightnessctl` | 0.5.1-3 | Internal backlight read/write with on-demand updates. | Brightness control hidden/unavailable |
| `hypridle` | 0.1.8-2 | Idle and pre-sleep lock triggers through `loginctl lock-session`. | Idle/suspend auto-lock does not trigger; manual lock still works |
| `uwsm` | 0.27.3-1 | Session manager used by the `aether` command for clean systemd user units, environment, and logout. | `aether` cannot start the session; fallback startup/logout is less clean; see architecture ADR-07 |
| `xdg-desktop-portal`, `xdg-desktop-portal-hyprland`, `xdg-desktop-portal-gtk` | 1.22.2-1, 1.5.0-3, 1.15.3-2 | Screen sharing, global shortcuts, and GTK file pickers for applications in the desktop session. Not used for lock or auth. | Apps lose portal features; shell still runs |

Transitive dependencies checked: `qt6-wayland` is required by `quickshell`, and `qt6-declarative` (6.12.1-1) provides the QML runtime and the full-shell lint tools listed in section 6. `pacman` installs them as dependencies of `quickshell`; the installer does not list them separately. `networkmanager` pulls `wpa_supplicant` and `libnewt`. `qt6-multimedia` is **not** needed: Aether controls MPRIS sessions and does not play audio/video itself. `qt6-5compat` is not needed; Qt 6 `MultiEffect` covers effects.

### 3.2 Feature packages (installed by the installer)

| Package | Verified version | Feature | When missing |
| --- | --- | --- | --- |
| `wl-clipboard` | 1:2.3.0-1 | Required by `cliphist`; `wl-paste --watch` sets `CLIPBOARD_STATE` for sensitive/clear handling. | Clipboard history unavailable |
| `cliphist` | 1:0.7.0-2 | Local clipboard history database and `store/list/decode/delete/wipe`. | Clipboard history unavailable |
| `xdg-utils` | 1.2.1-2 | MIME inference for `cliphist`/`wl-clipboard` when writing non-text entries. | Image MIME inference may fail |
| `libnotify` | 0.8.9-1 | `notify-send` for manual notification testing and the lock helper's best-effort warning when a lock request fails. | Test helper only; helper still exits nonzero with stderr |
| `hyprsunset` | 0.4.0-3 | Night-light/color temperature via `hyprctl hyprsunset`. | Hide night-light control |
| `power-profiles-daemon` | 0.30-2 | Power profile selector via `Quickshell.Services.UPower.PowerProfiles`. The installer skips it when `tlp` or `auto-cpufreq` is installed. | Hide profile selector |
| `hyprpolkitagent` | 0.2.0-5 | GUI Polkit authentication agent for applications. Aether does not implement its own agent in v1. `startup.lua` starts its user unit when the systemd user manager is reachable. | Apps needing admin auth may have no prompt unless another agent is provided |

### 3.3 Optional extras not installed automatically

| Package | Verified version | Capability | Fallback |
| --- | --- | --- | --- |
| `fprintd` | Extra | Optional fingerprint PAM policy for the lock screen. Requires hardware and Linux testing. | Password-only lock |

### 3.4 Services and startup on Arch

The installer enables these units after confirmation. Names were verified from package documentation and package file lists:

- System units enabled with `sudo systemctl enable --now`: `NetworkManager.service`, `bluetooth.service`, `upower.service`, and `power-profiles-daemon.service` when that package is installed and no conflicting power daemon exists.
- User units enabled with `systemctl --user enable --now`: `pipewire.service`, `pipewire-pulse.service`, `wireplumber.service`.
- Aether user units: `aether-shell.service`, `aether-lock.service`. They are enabled for `graphical-session.target`; the installer restarts them only when it runs inside a Hyprland session.
- `hypridle` is started by `startup.lua` in the Hyprland session when installed and not already running. It reads `~/.config/hypr/hypridle.conf` (hyprlang syntax; Hyprland's move to Lua did **not** move hypridle to Lua at the verified baseline).
- `hyprpolkitagent.service` is started by `startup.lua` in the Hyprland session when the systemd user manager is reachable. The package also ships a D-Bus activation file.
- `xdg-desktop-portal` and `xdg-desktop-portal-hyprland` are D-Bus activated when an application requests a portal. `/usr/share/xdg-desktop-portal/hyprland-portals.conf` is provided by `hyprland`.
- Clipboard capture (optional; started by `ClipboardService` while clipboard is enabled): `wl-paste --type text --watch cliphist store` and `wl-paste --type image --watch cliphist store`. See the clipboard notes in [architecture.md](architecture.md).
- `aether` (installed at `/usr/local/bin/aether`) starts a UWSM-managed Hyprland session from a local TTY with `uwsm start -e -D Hyprland hyprland.desktop`. Inside Hyprland it starts `aether-lock.service` and `aether-shell.service`.

The installer does not disable other network daemons or a display manager. It warns when `iwd.service` or `systemd-networkd.service` is enabled because they can compete with NetworkManager. Never enable a network-facing service just for Aether; Aether uses the user's existing desktop services.

## 4. Dependencies deliberately avoided

| Not used | Why |
| --- | --- |
| `hyprlock` | Aether has its own lock screen using Quickshell `WlSessionLock` + PAM. Keeping hyprlock as an unused second locker adds confusion. A fallback/recovery path is documented instead. |
| `hyprpaper` | Wallpaper is rendered by Aether's background layer and lock surfaces. This avoids a second wallpaper daemon and state source. |
| `matugen` / external theme generator | Dynamic accent comes from Quickshell `ColorQuantizer` + Aether's contrast-guarded palette code. No external palette daemon. |
| `dunst`, `mako`, `swaync` | Only one process can own `org.freedesktop.Notifications`. Aether's `NotificationServer` is that process; another daemon would conflict. |
| `waybar`, `rofi`, `wofi`, `fuzzel` | Aether provides its own bar, launcher, control center, and clipboard UI. |
| `playerctl` | MPRIS is read and controlled through `Quickshell.Services.Mpris`. |
| `pactl` / `wpctl` for UI state | Audio state and control use `Quickshell.Services.Pipewire`. `wpctl` is installed with WirePlumber and is used by the optional Hyprland media-key binds. |
| `nmcli`, `bluetoothctl` for UI state | Quickshell exposes native D-Bus modules; these CLIs are diagnostic tools, not the UI backend. |
| Node.js/npm runtime, Electron, React | The shell is QML + Quickshell. Node is not shipped or required at runtime. |
| AUR helper | Verified dependencies are in official repositories. |

## 5. Configuration files Aether will own

| Path | Installed by | Notes |
| --- | --- | --- |
| `~/.config/quickshell/aether/` | Installer | Runtime QML config root; backups kept before replacement. |
| `~/.config/aether/config.json` | Installer, if absent; also created by the main shell on first run | User preferences. Never overwritten by upgrades. |
| `~/.config/hypr/hyprland.lua` + `~/.config/hypr/aether/*.lua` | Installer, with merge/backup | Hyprland 0.57 uses Lua. Do not install `hyprland.conf`. |
| `~/.config/hypr/hypridle.conf` | Installer, with merge/backup | Still hyprlang `key = value` format. |
| `~/.config/hypr/hyprsunset.conf` | Installer, if absent | Optional reference; user may already have one. |
| `/etc/pam.d/aether-lock` | Installer with root confirmation or `--yes` | Dedicated PAM auth policy; never overwrite silently. |
| `~/.config/systemd/user/aether-shell.service`, `aether-lock.service` | Installer | User units; not system-wide. |
| `~/.local/bin/aether-lock-request` | Installer | IPC lock helper used by Hyprland/hypridle. |
| `/usr/local/bin/aether` | Installer with `sudo` | Terminal command that starts the session or the Aether user services. Existing copy is backed up. |

## 6. Verification limits

- Package names, versions, module names, and documented behavior were checked on 23 December 2026. None of this is a substitute for installing on Arch and running the verification register in [architecture.md](architecture.md#12-verification-register).
- The installer, package transaction, service enablement, and `aether` command have not been run on Arch yet. Test them on a disposable Arch VM before bare-metal use.
- Quickshell is pre-1.0; API changes between 0.3.x releases are possible. Aether pins a minimum and tests upgrades explicitly.
- Linux QML lint tools come from `qt6-declarative` 6.12.1-1, a transitive dependency of `quickshell`. Its verified file list provides `/usr/lib/qt6/bin/qmllint`, `/usr/lib/qt6/bin/qmlformat`, and `/usr/lib/qt6/bin/qmlls`, plus `/usr/bin/qmlls6` and `/usr/bin/qml6`. They are not added as a separate direct package; confirm the paths with `pacman -Ql qt6-declarative` on the Arch test machine before linting with `qmllint`.
- `polkit` / `hyprpolkitagent` interaction, Secure Boot/TPM, and fingerprint behavior are environment-specific and out of scope for v1 claims.

## Sources checked (23 December 2026)

- Quickshell installation guide and 0.3.2 module listing, changelog.
- Arch package pages and file lists: `hyprland` (including `hyprland.desktop`), `quickshell`, `qt6-declarative` (file list for QML tools), `qt6-svg`, `qt6-imageformats`, `pipewire`, `pipewire-pulse`, `pipewire-audio`, `wireplumber`, `networkmanager`, `bluez`, `bluez-utils`, `upower`, `pam`, `polkit`, `mesa`, `brightnessctl`, `uwsm`, `hypridle`, `hyprsunset`, `xdg-desktop-portal`, `xdg-desktop-portal-gtk`, `xdg-desktop-portal-hyprland`, `wl-clipboard`, `cliphist`, `xdg-utils`, `libnotify`, `power-profiles-daemon`, `hyprpolkitagent` (including its user unit and D-Bus activation file).
- Arch manual page `uwsm(1)` for `start` options and Desktop Entry ID handling.
- ArchWiki: PAM, Bluetooth, Hyprland, NetworkManager, PipeWire, WirePlumber, XDG Desktop Portal.
- Hyprland wiki: UWSM, hypridle, hyprsunset, hyprpolkitagent, clipboard managers.
- `cliphist` repository README and configuration/security documentation.
- Qt 6.12 documentation: `qmllint`, `qmlformat`, QML Language Server, Windows supported configurations.
