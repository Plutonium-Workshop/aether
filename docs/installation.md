# Aether Installation

**Status:** The installer, units, helper, PAM template, `aether` command, and Lua modules are written and pass Windows static/syntax checks. They have **not** been run on Arch Linux. Treat the first install as a test in a disposable Arch VM or a backed-up system.  
**Target:** Arch Linux + Hyprland 0.57 (Lua configuration) + Quickshell 0.3.2.  
**Never run these scripts on Windows.**

## 1. Before you start

- Use a normal desktop user account. Do not run the installer as root. It uses `sudo` for package installation, system services, `/usr/local/bin/aether`, and (with confirmation) `/etc/pam.d/aether-lock`.
- You need an Arch Linux system with `pacman`, `sudo`, and an internet connection. `curl` is needed for the one-command download (or use `git clone`). A minimal Arch install may not include `curl` or `sudo`: install `curl` with `sudo pacman -S --needed curl`, or run `pacman -S --needed curl sudo` from a root shell if `sudo` is also missing.
- Have at least one local TTY available (`Ctrl+Alt+F2`). Keep a spare TTY while testing the lock screen for the first time.
- The installer installs `mesa` for OpenGL. It does not install GPU-specific drivers or firmware (for example NVIDIA drivers or CPU microcode). Install those for your hardware separately if needed.
- Read [lockscreen.md](lockscreen.md) and the recovery notes in [troubleshooting.md](troubleshooting.md).
- The lock screen is not proven safe until the Arch VM and bare-metal PAM/lock tests pass. Do not rely on it on a machine you cannot recover.

## 2. Install

### 2.1 One-command install from GitHub

**ARCH LINUX TERMINAL**

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/Plutonium-Workshop/aether/main/install.sh)
```

The process-substitution form keeps your terminal attached so the installer can ask for confirmation. The root `install.sh` downloads the main branch archive when it is not already inside a repository checkout, then runs `scripts/linux/install.sh`.

For an unattended install (for example over SSH with a TTY, or in a script), pass `--yes`:

**ARCH LINUX TERMINAL**

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/Plutonium-Workshop/aether/main/install.sh) --yes
```

`--yes` accepts the install plan and the PAM policy install. `sudo` can still ask for your password. The Arch check, non-root check, and repository checks still apply.

### 2.2 Install from a clone

**ARCH LINUX TERMINAL**

```bash
git clone https://github.com/Plutonium-Workshop/aether.git
cd aether
bash install.sh
```

`bash install.sh` runs the same installer as the GitHub command. You can also call the inner script directly with `bash scripts/linux/install.sh`.

### 2.3 Installer options

| Option | Effect |
| --- | --- |
| `--yes`, `-y` | Accept the install plan and install the PAM policy without prompts. `sudo` may still ask for a password. |
| `--no-packages` | Skip `pacman`. Use when the required packages are already installed. |
| `--no-services` | Skip service enable/start and unit restart steps. Packages and files are still installed. |
| `--no-pam` | Do not install `/etc/pam.d/aether-lock`. The lock screen will not unlock. |
| `--help`, `-h` | Show usage. |

Without a terminal (stdin is not a TTY), the installer stops with an error unless you pass `--yes`.

## 3. What the installer does

It shows a plan and asks `Continue? [Y/n]` before changing the system. With `--yes` it skips that question.

1. **Checks the system.** Confirms Arch Linux, a non-root user, `HOME`, required commands, and the complete Aether source tree.
2. **Installs Arch packages.** Runs `sudo pacman -S --needed` (with `--noconfirm` when `--yes` is used) for the packages in [dependencies.md](dependencies.md):
   - Desktop and shell: `hyprland`, `quickshell`, `qt6-svg`, `qt6-imageformats`, `hypridle`, `hyprsunset`, `uwsm`, `hyprpolkitagent`, `xdg-desktop-portal`, `xdg-desktop-portal-hyprland`, `xdg-desktop-portal-gtk`.
   - System services: `pipewire`, `pipewire-pulse`, `pipewire-audio`, `wireplumber`, `networkmanager`, `bluez`, `bluez-utils`, `upower`, `pam`, `polkit`, `mesa`.
   - Shell helpers and features: `brightnessctl`, `wl-clipboard`, `cliphist`, `xdg-utils`, `libnotify`, and `power-profiles-daemon`.
   - `power-profiles-daemon` is omitted when `tlp` or `auto-cpufreq` is installed, to avoid a power-daemon conflict.
   - If `pacman` fails, the installer stops before changing user files and prints the `sudo pacman -Syu` retry hint.
3. **Copies the runtime** into `~/.config/quickshell/aether/`. If that folder exists, it is backed up first under `~/.local/state/aether/backups/install-<timestamp>/quickshell-aether` (or the equivalent under `XDG_STATE_HOME`). The runtime, Hyprland files, and user units always use `~/.config` so they match the launcher, lock helper, and systemd units. The user config directory follows `XDG_CONFIG_HOME` when it is set. If a required command (for example `qs`, `Hyprland`, or `uwsm`) is still missing, the installer stops here before changing Aether files or services.
4. **Creates `~/.config/aether/config.json`** from defaults only if no config exists. Existing user config is never overwritten.
5. **Installs `~/.local/bin/aether-lock-request`** (mode 755). An existing helper is backed up.
6. **Installs the `aether` command** at `/usr/local/bin/aether` (mode 755) from `scripts/linux/aether`. An existing command is copied to the backup folder before replacement. `/usr/local/bin` is in the standard Arch `PATH`, so `aether` works in any terminal for the user who ran the installer.
7. **Installs `aether-shell.service` and `aether-lock.service`** into `~/.config/systemd/user/` after backing up existing copies. It runs `systemctl --user daemon-reload`, enables both units, and restarts them when the installer runs inside a Hyprland session. Otherwise they start with the next graphical session.
8. **Enables services**:
   - System units: `NetworkManager.service`, `bluetooth.service`, `upower.service`, and `power-profiles-daemon.service` when that package is installed and no conflicting power daemon exists.
   - User units: `pipewire.service`, `pipewire-pulse.service`, `wireplumber.service`.
   - A failed service start is reported under `Action needed` with the command to retry. The installer does not disable existing network daemons; it warns if `iwd.service` or `systemd-networkd.service` is enabled separately.
   - `xdg-desktop-portal-hyprland` starts through D-Bus when an application asks for a portal. `hyprpolkitagent.service` is started by `startup.lua` in the Hyprland session when the systemd user manager is reachable.
9. **Installs Hyprland 0.57 Lua modules** to `~/.config/hypr/aether/` (`appearance.lua`, `binds.lua`, `rules.lua`, `startup.lua`).
   - If `~/.config/hypr/hyprland.lua` does not exist, it installs the Aether template.
   - If it exists, it backs it up and appends missing `require("aether.<module>")` lines. It never creates or edits `hyprland.conf`.
10. **hypridle**: installs `~/.config/hypr/hypridle.conf` only when no file exists. If one exists, it backs it up, leaves it unchanged, and writes a merge reference to `~/.config/hypr/aether/hypridle.conf.example`.
11. **Installs `~/.config/hypr/hyprsunset.conf`** only when no file exists. The file is informational; night light is controlled through `hyprctl hyprsunset`.
12. **PAM policy** `/etc/pam.d/aether-lock`: shows the policy and asks `Install /etc/pam.d/aether-lock? [y/N]`. With `--yes`, it installs without asking. An existing policy is backed up to `/etc/pam.d/aether-lock.aether-backup-<timestamp>` first. Declining is allowed; the lock screen then remains locked and shows "Authentication is unavailable".

If no systemd user bus is reachable, the installer prints the commands to enable the user units after login and lists the missing step under `Action needed`.

### 3.1 The `aether` command

`aether` is installed at `/usr/local/bin/aether`.

- **From a local TTY outside a graphical session:** checks Quickshell, UWSM, and the Hyprland session entry, refuses root and SSH sessions, then runs `uwsm start -e -D Hyprland hyprland.desktop`. UWSM starts Hyprland as `wayland-wm@hyprland.desktop.service`, reaches `graphical-session.target`, and starts the enabled Aether user units. This is also the unit name the power menu checks for logout support.
- **Inside Hyprland:** imports `WAYLAND_DISPLAY`, `HYPRLAND_INSTANCE_SIGNATURE`, and `XDG_CURRENT_DESKTOP` into the systemd user manager, starts `aether-lock.service`, then starts `aether-shell.service`. If the shell is already running, it prints `Aether is already running.` and exits 0.
- **Inside another graphical session:** refuses with a message that asks you to log out and use a local TTY. It does not start a nested session.
- `aether --help` shows the short usage text.

### 3.2 If you already have hypridle.conf

The installer does not edit an existing `hypridle.conf`. Merge the Aether lock triggers yourself:

| Setting | Value | Why |
| --- | --- | --- |
| `general.lock_cmd` | `${HOME}/.local/bin/aether-lock-request` | Starts the Aether lock screen. Use `${HOME}` braces: hypridle's variable substitution can mis-match bare `$HOME`. |
| `general.before_sleep_cmd` | `loginctl lock-session` | Locks before suspend using the same helper path. |
| `general.after_sleep_cmd` | `hyprctl dispatch 'hl.dsp.dpms({ action = "on" })'` | Turns the displays back on after resume (Hyprland 0.57 Lua dispatcher syntax). |
| `general.unlock_cmd` | leave empty or unset | PAM success is the only unlock path. Never put an unlock command here. |
| Idle listener | `timeout = 300`, `on-timeout = loginctl lock-session` | Idle lock. Adjust the timeout to taste. |
| Display-off listener | `timeout = 420`, `on-timeout = hyprctl dispatch 'hl.dsp.dpms({ action = "off" })'`, `on-resume = hyprctl dispatch 'hl.dsp.dpms({ action = "on" })'` | Turns displays off after locking and restores them. |

The complete reference is in the repository at `hyprland/hypridle.conf` and at `~/.config/hypr/aether/hypridle.conf.example` after install.

## 4. First start and verification

After installation, log out to a local TTY (or switch with `Ctrl+Alt+F2`) and run:

**ARCH LINUX TERMINAL**

```bash
aether
```

This starts a UWSM-managed Hyprland session. On later boots, run `aether` from a TTY again, or select the UWSM-managed Hyprland session in a display manager if you use one.

If you installed while already inside Hyprland, log out and back in so Hyprland loads the new Lua modules; running `aether` in a terminal inside Hyprland starts the Aether user services without restarting the compositor.

Check the user units and processes inside the session:

**ARCH LINUX TERMINAL**

```bash
systemctl --user status aether-lock.service aether-shell.service --no-pager
```

**ARCH LINUX TERMINAL**

```bash
pgrep -a hypridle
```

For a direct (non-UWSM) Hyprland start, `startup.lua` starts both Aether units from `hyprland.start`. If the systemd user manager has no `WAYLAND_DISPLAY`, `startup.lua` imports `WAYLAND_DISPLAY`, `HYPRLAND_INSTANCE_SIGNATURE`, and `XDG_CURRENT_DESKTOP` before starting them, so the units' `ConditionEnvironment=WAYLAND_DISPLAY` is met. `aether` inside Hyprland imports these variables too. hypridle is started when it is installed. hyprpolkitagent is started when it is installed and the systemd user manager is reachable.

Test the lock request:

**ARCH LINUX TERMINAL**

```bash
qs ipc --any-display -p "$HOME/.config/quickshell/aether/lock.qml" call lock request
```

The command must print exactly `true`. To check IPC from a different working environment, unset `WAYLAND_DISPLAY` in that terminal first, or run the helper:

**ARCH LINUX TERMINAL**

```bash
"$HOME/.local/bin/aether-lock-request"; echo "exit=$?"
```

A successful helper call prints nothing and exits 0. A failed call prints a short reason to stderr, exits nonzero, and tries to send a `notify-send` warning.

Run the lock-screen checklist in [lockscreen.md](lockscreen.md#10-test-checklist-for-phase-3-and-phase-9) on a disposable VM before bare-metal use. Recovery steps are in [troubleshooting.md](troubleshooting.md#2-the-screen-is-locked-and-i-cannot-unlock).

## 5. Installed paths

| Source in repository | Installed path |
| --- | --- |
| `shell/shell.qml`, `shell/lock.qml`, `shell/{core,ui,services,features,lockscreen}` | `~/.config/quickshell/aether/` |
| `assets/`, `themes/`, `config/defaults/`, `config/schema/` | `~/.config/quickshell/aether/{assets,themes,config}/` |
| `scripts/linux/aether-lock-request` | `~/.local/bin/aether-lock-request` |
| `scripts/linux/aether` | `/usr/local/bin/aether` |
| `systemd/user/aether-shell.service`, `aether-lock.service` | `~/.config/systemd/user/` |
| `hyprland/modules/*.lua` | `~/.config/hypr/aether/*.lua` |
| `hyprland/hyprland.lua` | `~/.config/hypr/hyprland.lua` (template or appended `require`s) |
| `hyprland/hypridle.conf` | `~/.config/hypr/hypridle.conf` (only if absent) |
| `scripts/linux/aether-lock.pam` | `/etc/pam.d/aether-lock` (with confirmation or `--yes`) |
| `scripts/windows/`, `tools/preview/`, `tests/`, `docs/` | Not installed. |

User data stays outside the runtime root: `~/.config/aether/config.json`, `~/.local/state/aether/launcher.json`, `~/.cache/aether/palette.json`, and cliphist's own clipboard store.

## 6. Development staging without a system install

**ARCH LINUX TERMINAL**

```bash
bash scripts/linux/dev-stage.sh
```

This copies the runtime into `~/.config/quickshell/aether-dev` without touching the installed `aether` root, units, PAM, or Hyprland config. It prints the `qs` commands for the staged main shell and locker. Real locking still requires the installed helper/service and `/etc/pam.d/aether-lock`.

## 7. Backups and rollback

The installer prints the backup folder at the end: `~/.local/state/aether/backups/install-<timestamp>/`. It can contain `quickshell-aether`, `aether-lock-request`, `usr-local-bin-aether`, unit files, `hypr-aether-<module>.lua`, `hyprland.lua`, `hypridle.conf`, and other replaced files.

Manual rollback outline:

1. Stop the services:
   **ARCH LINUX TERMINAL**
   ```bash
   systemctl --user disable --now aether-shell.service aether-lock.service
   ```
2. Replace `~/.config/quickshell/aether` with the backed-up `quickshell-aether`, or remove it.
3. Restore the previous `aether` command if needed with `sudo install -Dm755 <backup>/usr-local-bin-aether /usr/local/bin/aether`, or remove it with `sudo rm -f /usr/local/bin/aether`.
4. Restore `~/.config/hypr/hyprland.lua` from the backup if you do not want the appended `require` lines. Keep or restore `hyprland.lua`; do not create `hyprland.conf`.
5. Restore any unit or helper files you want to keep. Run `systemctl --user daemon-reload`.
6. If you had a previous PAM policy, restore `/etc/pam.d/aether-lock.aether-backup-<timestamp>` with `sudo`; otherwise remove `/etc/pam.d/aether-lock`.

## 8. Uninstall

**ARCH LINUX TERMINAL**

```bash
bash scripts/linux/uninstall.sh
```

The script asks for confirmation. It stops and removes the two user units, the runtime copy, the helper, `/usr/local/bin/aether` (with `sudo`), and `~/.config/hypr/aether/`. It removes Aether `require("aether.*")` lines from `hyprland.lua` after saving a copy. It asks before removing `/etc/pam.d/aether-lock` and only does so when the file contains the Aether marker. It keeps user config, launcher state and palette cache unless `--purge` is given, and it never edits an existing `hypridle.conf`; it prints a note if that file still references `aether-lock-request`.

The uninstaller does not remove Arch packages and does not disable `NetworkManager`, `bluetooth`, `upower`, `power-profiles-daemon`, PipeWire, or WirePlumber. Remove packages with `pacman` yourself if you no longer need them.

## 9. Known installer limits

- The installer has not been run on Arch yet. Package names, service startup, file permissions, PAM prompts, and the `aether` command need real testing.
- It installs packages from the official Arch repositories only. It does not enable the `multilib` repository and does not install AUR packages, GPU drivers, firmware, or a display manager.
- It does not merge an arbitrary existing `hypridle.conf` or PAM policy beyond the backup and explicit prompt described above.
- It targets one graphical session per user for the locker IPC path. Concurrent same-user sessions are not handled by v1.
- If a service fails to start, the installer reports the retry command and continues. Check the `Action needed` list at the end of the run.
