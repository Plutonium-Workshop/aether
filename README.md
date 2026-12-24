# Aether

**Your desktop. Your atmosphere.**

Aether is a custom desktop environment for **Arch Linux**, built on **Hyprland** and **Quickshell** with **QtQuick / QML** and JavaScript.

Development happens on **Windows**. The runtime target is **Arch Linux + Hyprland**. These are separate environments: Aether does not ship a fake Windows shell, and nothing in this repository claims Linux runtime validation until it has run on Linux.

## Install on Arch Linux

Run the installer from an Arch Linux terminal. A minimal Arch install may not include `curl` or `sudo`: install `curl` with `sudo pacman -S --needed curl`, or run `pacman -S --needed curl sudo` from a root shell if `sudo` is also missing.

**ARCH LINUX TERMINAL**

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/Plutonium-Workshop/aether/main/install.sh)
```

It asks for confirmation, then installs the required Arch packages (Hyprland, Quickshell, NetworkManager, PipeWire, BlueZ, UPower, and more), enables their services, installs Aether, and creates the `aether` command. It asks before installing the PAM policy `/etc/pam.d/aether-lock`. `--yes` accepts all prompts for an unattended install.

After installation, start Aether from a local TTY:

**ARCH LINUX TERMINAL**

```bash
aether
```

From a local TTY, `aether` starts a UWSM-managed Hyprland session. Inside Hyprland, it starts the Aether shell and locker services. See [installation.md](docs/installation.md) for options, backups, and verification. **The installer has not been run on Arch yet.**

## Current status

**Implementation is complete in source. Windows logic and static checks pass. Linux/Arch runtime behavior is not yet tested, and no Qt/QML tooling was available on this Windows machine.**

| Layer | State |
| --- | --- |
| Documentation, config defaults and schema, themes | Written. |
| Core tokens/config services and pure JS libraries | Written. Node logic tests pass. |
| UI primitives, services, features, lock screen, `shell.qml` and `lock.qml` | Written. Static checks pass. Not loaded in Quickshell or Qt yet. |
| Hyprland 0.57 Lua modules, hypridle config, systemd units, lock helper, PAM template | Written. Lock helper passes `sh -n`; Lua, hypridle, systemd unit, and PAM files have no dedicated checker here and are not run on Arch yet. |
| Arch installer, uninstaller, dev staging script, `aether` launcher | Written. `bash -n`/`sh -n` syntax checks pass. The installer installs Arch packages, enables services, installs Aether, and creates `/usr/local/bin/aether`. **Never run on Arch yet.** |
| Windows validation and preview scripts | Written. `validate.ps1` passes on Windows; `preview.ps1` needs a local Qt 6 `qml` runtime and was not run here (none installed). |

### What was checked on Windows

- Pure JS tests for palette/contrast, config validation, lock layout math, formatting/search, and the PAM state machine: **pass**.
- Static tests for required files, layer import boundaries, lock closure, IPC targets, GlobalShortcuts, icon names, Lua-only Hyprland config, helper contract, Markdown links, and command labels: **pass**.
- JSON parsing and default/schema group parity: **pass**.
- `sh -n`/`bash -n` syntax checks for `install.sh`, `scripts/linux/install.sh`, `scripts/linux/aether`, `aether-lock-request`, `uninstall.sh`, and `dev-stage.sh`: **pass**.

### What was not checked on Windows

- No `qmllint`, `qmlformat`, `qml`, or Quickshell runtime was installed. QML syntax was reviewed by hand and by static tests only.
- Quickshell 0.3.2 load, `.qmlls.ini`, Hyprland layer-shell behavior, layer-shell keyboard focus, and multi-monitor/HiDPI behavior are untested.
- PAM, `WlSessionLock`, `ext-session-lock-v1`, fail-closed behavior, IPC from real binds, logind, systemd units, UWSM logout, suspend/reboot/shutdown, PipeWire, NetworkManager, BlueZ, UPower, brightnessctl, hyprsunset, cliphist/wl-clipboard, MPRIS, notification ownership, package and service setup, the installer, and the `aether` launcher are untested on Arch.

Do not call the lock screen proven safe until the Arch VM and bare-metal checks in [lockscreen.md](docs/lockscreen.md) pass. The first Linux test should be a disposable Arch VM with a spare TTY.

## Documents

| Document | Purpose |
| --- | --- |
| [Installation](docs/installation.md) | One-command install, Arch packages and services, `aether` command, PAM confirmation, verification, rollback, uninstall. |
| [Configuration](docs/configuration.md) | Config files, save/validation rules, and the full key reference. |
| [Troubleshooting](docs/troubleshooting.md) | Failure symptoms, lock recovery, service diagnostics, and unavailable-state explanations. |
| [Architecture](docs/architecture.md) | Process model, QML layers, service boundaries, configuration, security, and failure handling. |
| [Design system](docs/design-system.md) | Aether's colors, type, spacing, shape, surfaces, icons, motion, and accessibility rules. |
| [Lock screen](docs/lockscreen.md) | Layout, states, PAM flow, multi-monitor behavior, transitions, and security rules. |
| [Dependencies](docs/dependencies.md) | Verified Windows development tools and Arch Linux runtime packages. |
| [Development guide](docs/development.md) | Windows setup and validation, plus the separate Arch Linux test workflow. |
| [Project structure](docs/project-structure.md) | Directories, install mapping, and ownership rules. |
| [Roadmap](docs/roadmap.md) | Phases, deliverables, exit criteria, and current status. |
| [Validation matrix](docs/feature-matrix.md) | What can be validated on Windows and what requires Linux. |
| [QA checklist](docs/qa-checklist.md) | Cross-feature test checklist for startup, shutdown, locking, services, displays, accessibility, failures, recovery, and installation. |

## Verified baseline

Checked on **23 December 2026** against current upstream and Arch package documentation. These are documentation facts, not runtime test results.

| Part | Baseline | Important consequence |
| --- | --- | --- |
| Arch Linux | Rolling release | Package names are resolved by `pacman` during install; exact versions will move. |
| Hyprland | 0.57.2 | Hyprland 0.57 no longer loads `hyprland.conf`; Aether uses `hyprland.lua`. |
| Quickshell | 0.3.2 | Provides native PAM, session-lock, Hyprland, PipeWire, NetworkManager, Bluetooth, MPRIS, notification, and UPower modules. |
| Qt | 6.12.x | Windows tooling must match the Qt series used for QML validation. |
| Session manager | UWSM 0.27.x | The `aether` command starts Hyprland through UWSM for clean systemd user units and logout; see the tradeoff in the architecture. |

## What exists

- **Runtime root:** `shell/shell.qml` (main shell) and `shell/lock.qml` (resident locker), sharing `core/`, `ui/`, `services/`, `features/`, `lockscreen/`, `assets/`, `themes/`, and `config/defaults/` after install.
- **Locker:** shared `LockService` with one PAM conversation and generation guards, full layout on every output, real `WlSessionLock`, no unlock IPC, no on-destruction release, read-only config refresh, cached palette accent, optional read-only battery line.
- **Desktop:** background wallpaper, three-island top bar, application launcher, control center (audio, Wi-Fi, Bluetooth, brightness, night light, battery, power profiles, notification modes), calendar, notification rail and toasts, media panel, clipboard history, power menu, workspace overview, wallpaper picker, settings, and OSD.
- **Services:** native Quickshell modules first for Hyprland workspaces, PipeWire, NetworkManager, BlueZ, MPRIS, notifications, UPower, and power profiles; `brightnessctl`, `cliphist` + `wl-clipboard`, `hyprsunset` only where Quickshell has no module.
- **Session integration:** Hyprland 0.57 Lua modules (`hyprland.lua` template plus `appearance`, `binds`, `rules`, `startup`), `hypridle.conf`, systemd user units `aether-shell.service` and `aether-lock.service`, `aether-lock-request` helper, `/etc/pam.d/aether-lock` template, and the installed `aether` command at `/usr/local/bin/aether`.
- **Tooling:** `install.sh` (GitHub entry point), `scripts/linux/{install.sh,uninstall.sh,dev-stage.sh,aether}`, `scripts/windows/{validate.ps1,check-structure.ps1,preview.ps1}`, a small static token preview fixture in `tools/preview/Preview.qml`, and Node tests in `tests/windows/`.

No weather, live workspace thumbnails, DDC/CI brightness, calendar accounts, clipboard paste injection, or built-in Polkit agent exist in v1.

## Verified baseline details and design

Aether is dark-first and calm: layered charcoal surfaces, warm off-white text, and one restrained **Frost** accent. It borrows **Caelestia's** motion and atmosphere, **Material Design 3's** hierarchy, **Nothing OS's** dot-matrix restraint, **macOS's** useful conveniences, and **Serashell's** modular organization. It does not copy any of them. Noctalia and Windows are explicit exclusions. The lock screen is the signature surface: a full-bleed wallpaper, a quiet clock with dot-matrix seconds, and a small inline authentication field. There is no giant card around it.

## What Aether will not do

- It will not show fake applications, devices, notifications, battery levels, or passwords.
- It will not unlock without a successful PAM result through `ext-session-lock-v1`.
- It will not overwrite an existing Hyprland, hypridle, Quickshell, or PAM configuration without a backup and explicit prompt where required.
- It will not require Linux to edit, lint, organize, or version the source.
- It will not claim that a component works because it builds or passes a static check.

## Scope decisions applied in v1

The project owner approved building the full plan, with these v1 decisions kept as documented:

| Item | v1 behavior | Why |
| --- | --- | --- |
| Clipboard: pasting an entry | Selecting an entry restores it to the clipboard and closes the picker. You press paste in the target app. | Synthesizing Ctrl+V needs a virtual-keyboard tool and input permissions, uses different shortcuts in terminals, and depends on focus returning after the overlay closes. |
| Lock screen: optional system indicator | Only an optional battery/charging line from UPower. No network or Bluetooth status on the lock screen. | Keeps the locker's imports limited to PAM, the lock protocol, clock/config, and read-only UPower; network/Bluetooth indicators would add modules to the security boundary. |
| Weather (lock screen and desktop) | Not in v1. No placeholder data. | Needs an approved provider, network access, API-key handling, and a privacy decision. |

Other deferred items (live workspace previews, DDC/CI brightness, calendar accounts, a built-in Polkit agent) are listed in [architecture.md](docs/architecture.md#11-deferred-items).

## Next steps on Arch Linux

1. Run the Windows checks if you edit anything on Windows:

   **WINDOWS POWERSHELL**

   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File scripts\windows\validate.ps1
   ```

2. On a **disposable Arch VM** (not first on bare metal), run the installer as described in [installation.md](docs/installation.md). It installs the Arch packages, enables services, and creates the `aether` command.
3. Log in on a local TTY and run `aether` to start the UWSM-managed Hyprland session.
4. Run the lock-screen checklist in [lockscreen.md](docs/lockscreen.md) and then the broader [qa-checklist.md](docs/qa-checklist.md). Record actual results before treating the environment as proven.
