<p align="center">
  <img src=".github/assets/hero.svg" alt="Aether — a quiet night instrument for your desktop. A vector wordmark beside a dark lock screen illustration." width="100%">
</p>

Aether is a desktop shell for **Arch Linux**, built on **Hyprland 0.57** and **Quickshell 0.3.2**. It replaces the usual pile of panels and widgets with one system in QML and JavaScript: a three-island top bar, launcher, control center, media and notifications, clipboard history, power menu, settings, and a full-bleed lock screen.

It is dark first. Cool charcoal surfaces, warm off-white text, one Frost blue accent, and dot-matrix seconds in the few places they earn their place. No giant cards, no fake data, no Windows habits.

> **Status:** the source is complete and the Windows checks pass. Aether has **not** run on Arch yet, so the runtime, installer, and lock screen are unverified. Read [Current status](#current-status) before installing on a machine you need.

## Install on Arch

You need Arch Linux (x86_64), a working internet connection, and a normal user account with `sudo`. On a minimal install, install `curl` first with `sudo pacman -S --needed curl`; if `sudo` is missing too, run `pacman -S --needed curl sudo` as root.

**ARCH LINUX TERMINAL**

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/Plutonium-Workshop/aether/main/install.sh)
```

The installer shows its plan, asks before changing anything, and then:

- installs the Arch packages: Hyprland, Quickshell, Qt SVG and image format modules, PipeWire, WirePlumber, NetworkManager, BlueZ, UPower, portals, hypridle, hyprsunset, hyprpolkitagent, UWSM, brightnessctl, clipboard tools, and `power-profiles-daemon` when TLP and auto-cpufreq are absent;
- enables NetworkManager, Bluetooth, UPower, PipeWire, and the Aether user units;
- copies the shell to `~/.config/quickshell/aether`, installs the lock helper, Hyprland 0.57 Lua modules, and systemd user units;
- creates `/usr/local/bin/aether`, so typing `aether` in a terminal starts it.

It asks once more before installing `/etc/pam.d/aether-lock`. Say **yes**; without that rule the lock screen stays locked and cannot verify your password. Pass `--yes` to accept every prompt, or `--no-packages`, `--no-services`, `--no-pam` to skip a step. If you already have `~/.config/hypr/hypridle.conf`, the installer leaves it alone; merge the lock triggers from [installation.md](docs/installation.md) yourself.

Then log out to a local text console (`Ctrl+Alt+F2`) and run:

**ARCH LINUX TERMINAL**

```bash
aether
```

From a TTY, `aether` starts a UWSM-managed Hyprland session. Inside Hyprland it starts the Aether lock and shell services. Options, backups, rollback, and the PAM prompt are covered in [installation.md](docs/installation.md).

## Inside the shell

<p align="center">
  <img src=".github/assets/details.svg" alt="Illustration of Aether's three-island top bar, compact control center, and centered launcher — concept art, not screenshots" width="100%">
</p>

<p align="center"><sub>Concept drawings of the interface language, not screenshots.</sub></p>

- **Lock screen.** Full-bleed wallpaper under a left reading veil, one large light clock, dot-matrix seconds, and a single inline password line. The locker uses real PAM and Wayland `ext-session-lock-v1`; there is no unlock IPC and no release on destruction. An optional battery line is the only system indicator.
- **Top bar.** Three floating islands for workspaces, clock, and live status, on an otherwise empty canvas. Not a solid strip.
- **Control center.** One compact panel for audio, Wi-Fi, Bluetooth, brightness, night light, battery, power profiles, and notification modes. Unavailable rows say why.
- **Launcher and overview.** A centered search field over one result column, with favorites and recents. The overview shows real workspace tiles with a numbered active tile.
- **Everything around it.** Media controls, notification rail and toasts, clipboard history, calendar, power menu, wallpaper picker, settings, and an on-screen display for volume and brightness.
- **Session details.** Hyprland 0.57 Lua modules, `hypridle` lock triggers, `loginctl lock-session` before sleep, systemd user units, and the `aether` launcher.
- **No placeholders.** Empty or unavailable states stay empty or explain themselves. Not in v1: weather, live workspace thumbnails, DDC/CI brightness, calendar accounts, clipboard paste injection, and a built-in Polkit agent.

## The look

<p align="center">
  <img src=".github/assets/palette.svg" alt="Aether's Midnight palette: five charcoal surfaces, warm off-white text, Frost blue accent, and Signal red" width="100%">
</p>

Midnight is the default theme: cool charcoal steps, warm off-white text, and Frost blue for action. Dynamic wallpaper color changes the accent only, after a contrast check; the surfaces stay put. Red means an event, not a theme.

Inter carries the interface, JetBrains Mono handles system labels, and Doto appears only for dot-matrix accents. The rest of the interface borrows narrow ideas from Caelestia, Material Design 3, Nothing OS, macOS, and Serashell, and copies none of their layouts. Noctalia and Windows are not references. The full rules are in [design-system.md](docs/design-system.md).

## Current status

**Written and checked on Windows; not yet run on Arch.** No Qt or QML tools were installed on the Windows machine, so the shell has not been loaded in Quickshell or Qt.

| Area | State |
| --- | --- |
| Design tokens, docs, config defaults, schema, themes | Written. JSON and schema checks pass. |
| Pure JavaScript logic | Tests pass on Windows: palette and contrast, config validation, lock layout, formatting, search, and the PAM state machine. |
| Shell and lock-screen QML | Written. Static checks pass. Not loaded in Quickshell or Qt yet. |
| Hyprland Lua modules, hypridle config, systemd units, lock helper, PAM template | Written. The lock helper passes `sh -n`; these files have no dedicated checker here and have not run on Arch. |
| Installer, uninstaller, dev staging, `aether` command | Written. Syntax checks and mocked launcher checks pass. **Never run on Arch.** |

**Checked on Windows.** 57 Node tests pass. They cover the pure JavaScript logic (palette and contrast, config validation, lock layout, formatting, search, launcher, clipboard parsing, PAM state machine) and static checks (required files, layer boundaries, lock closure, IPC targets, global shortcuts, icons, Lua-only Hyprland config, helper contract, Markdown links, and command labels). JSON parsing, schema checks, SVG structure checks, and `bash -n`/`sh -n` also pass. The README artwork was rendered in Chrome for a visual check.

**Not checked yet.** Quickshell and Qt loading, `qmllint`, PAM, `ext-session-lock-v1`, logind, Hyprland layer-shell behavior and keybinds, multi-monitor and HiDPI, systemd units, UWSM logout, suspend/reboot/shutdown, PipeWire, NetworkManager, BlueZ, UPower, brightnessctl, hyprsunset, cliphist, MPRIS, notifications, package setup, the installer, and the `aether` command on Arch. The lock screen is not proven safe until those checks pass. Start with a disposable Arch VM and a spare TTY, then follow [lockscreen.md](docs/lockscreen.md) and [qa-checklist.md](docs/qa-checklist.md).

## Verified baseline

Checked on 23 December 2026 against upstream documentation and Arch package metadata. These are reference facts, not runtime test results.

| Part | Baseline | What it means here |
| --- | --- | --- |
| Arch Linux | Rolling release | Package names come from `pacman`; exact versions move. |
| Hyprland | 0.57.2 | Hyprland 0.57 no longer loads `hyprland.conf`. Aether uses `hyprland.lua`. |
| Quickshell | 0.3.2 | Supplies native PAM, session-lock, Hyprland, PipeWire, NetworkManager, Bluetooth, MPRIS, notification, and UPower modules. |
| Qt | 6.12.x | Windows QML tooling must match this series. |
| Session manager | UWSM 0.27.x | `aether` starts Hyprland through UWSM for clean user units and logout. |

## In the repository

- **Runtime root:** `shell/shell.qml` for the shell and `shell/lock.qml` for the resident locker. Both share `core/`, `ui/`, `services/`, `features/`, `lockscreen/`, `assets/`, `themes/`, and `config/defaults/` once installed.
- **Lock internals:** a shared `LockService` with one PAM conversation, generation guards, read-only config refresh, a cached palette accent, and the same complete surface on every output.
- **Session integration:** `hyprland/hyprland.lua`, `hyprland/modules/{appearance,binds,rules,startup}.lua`, `hyprland/hypridle.conf`, `systemd/user/aether-{shell,lock}.service`, the `aether-lock-request` helper, the PAM template, and `scripts/linux/aether`.
- **Installer and tools:** `install.sh` (GitHub entry point), `scripts/linux/{install,uninstall,dev-stage}.sh`, `scripts/windows/{validate,check-structure,preview}.ps1`, `tools/preview/Preview.qml`, and the tests in `tests/windows/`.

User data lives outside the runtime root: config in `${XDG_CONFIG_HOME:-~/.config}/aether`, launcher state in `${XDG_STATE_HOME:-~/.local/state}/aether`, and the palette cache in `${XDG_CACHE_HOME:-~/.cache}/aether`.

## What it will not do

- Show fake apps, devices, notifications, battery levels, or passwords.
- Unlock without a successful PAM result through `ext-session-lock-v1`.
- Overwrite an existing Hyprland, hypridle, Quickshell, or PAM setup without a backup and prompt where required.
- Require Linux just to edit, lint, organize, or version the source.
- Call a component done because it compiles or passes a static check.

## Scope decisions kept in v1

The full plan was approved with these v1 choices:

| Item | v1 behavior | Why |
| --- | --- | --- |
| Clipboard paste | Choosing an entry puts it back on the clipboard and closes the picker. You press paste in the target app. | Synthesizing Ctrl+V needs a virtual-keyboard tool and input permissions, uses different shortcuts in terminals, and depends on focus returning after the overlay closes. |
| Lock-screen indicators | Only an optional battery/charging line from UPower. No network or Bluetooth status. | Keeps the locker's imports to PAM, the lock protocol, clock/config, and read-only UPower. |
| Weather | Not in v1. No placeholder data. | Needs a provider, network access, API-key handling, and a privacy decision. |

Live workspace thumbnails, DDC/CI brightness, calendar accounts, and a built-in Polkit agent are also deferred. See [architecture.md](docs/architecture.md#11-deferred-items).

## Documents

**Use it:** [Installation](docs/installation.md) · [Configuration](docs/configuration.md) · [Troubleshooting](docs/troubleshooting.md) · [Lock screen](docs/lockscreen.md)

**Build it:** [Architecture](docs/architecture.md) · [Design system](docs/design-system.md) · [Development](docs/development.md) · [Dependencies](docs/dependencies.md) · [Project structure](docs/project-structure.md) · [Roadmap](docs/roadmap.md) · [Validation matrix](docs/feature-matrix.md) · [QA checklist](docs/qa-checklist.md)

## Next steps on Arch

1. Run the Windows checks after edits on Windows:

   **WINDOWS POWERSHELL**

   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File scripts\windows\validate.ps1
   ```

2. In a disposable Arch VM, run the installer. Keep a spare TTY open.
3. Log in on a local TTY and run `aether`.
4. Work through [lockscreen.md](docs/lockscreen.md), then [qa-checklist.md](docs/qa-checklist.md). Write down real results before calling Aether proven.

<p align="center">
  <img src=".github/assets/mark.svg" width="64" alt="Aether mark">
</p>

<p align="center">
  <sub>Your desktop. Your atmosphere.<br>Arch Linux · Hyprland 0.57 · Quickshell 0.3.2<br>Built for Arch Linux. Written from Windows.</sub>
</p>
