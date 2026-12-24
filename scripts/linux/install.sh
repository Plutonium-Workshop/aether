#!/usr/bin/env bash
# Aether installer for Arch Linux + Hyprland 0.57 (Lua config).
#
# Run this as the desktop user, not root. With confirmation it:
#   - installs the required Arch packages from the official repositories
#   - enables NetworkManager, BlueZ, UPower, power-profiles-daemon, PipeWire,
#     WirePlumber, and the Aether user units
#   - installs the Quickshell runtime, user config, lock helper, systemd units,
#     Hyprland Lua modules, hypridle config, and the `aether` launcher command
#   - asks before installing /etc/pam.d/aether-lock and backs up replaced files
#
# This script has not been run on Arch Linux yet. Test it in a disposable Arch
# VM or a backed-up system first. Never run it on Windows.

set -euo pipefail

SHOW_HELP=0
ASSUME_YES=0
DO_PACKAGES=1
DO_SERVICES=1
DO_PAM=1

for arg in "$@"; do
    case "$arg" in
    --yes|-y) ASSUME_YES=1 ;;
    --no-packages) DO_PACKAGES=0 ;;
    --no-services) DO_SERVICES=0 ;;
    --no-pam) DO_PAM=0 ;;
    --help|-h) SHOW_HELP=1 ;;
    *)
        printf 'Unknown option: %s\n' "$arg" >&2
        printf 'Run with --help for usage.\n' >&2
        exit 2
        ;;
    esac
done

usage() {
    printf 'Usage: bash scripts/linux/install.sh [options]\n'
    printf '       bash <(curl -fsSL https://raw.githubusercontent.com/Plutonium-Workshop/aether/main/install.sh) [options]\n\n'
    printf 'Options:\n'
    printf '  -y, --yes       accept all prompts, including the PAM policy install\n'
    printf '                  (sudo may still ask for your password)\n'
    printf '      --no-packages  skip pacman package installation\n'
    printf '      --no-services  skip service enable/start and unit restart steps\n'
    printf '      --no-pam       do not install /etc/pam.d/aether-lock\n'
    printf '  -h, --help      show this help\n'
}

if [ "$SHOW_HELP" -eq 1 ]; then
    usage
    exit 0
fi

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
STAMP="$(date +%Y%m%d-%H%M%S)"

PACKAGES=(
    hyprland
    quickshell
    qt6-svg
    qt6-imageformats
    pipewire
    pipewire-pulse
    pipewire-audio
    wireplumber
    networkmanager
    bluez
    bluez-utils
    upower
    pam
    polkit
    mesa
    brightnessctl
    hypridle
    hyprsunset
    uwsm
    xdg-desktop-portal
    xdg-desktop-portal-hyprland
    xdg-desktop-portal-gtk
    hyprpolkitagent
    wl-clipboard
    cliphist
    xdg-utils
    libnotify
)

fail() {
    printf 'Aether installer: %s\n' "$1" >&2
    exit 1
}

warn() {
    printf 'Warning: %s\n' "$1" >&2
}

say() {
    printf '\n== %s ==\n' "$1"
}

if [ "$(id -u)" -eq 0 ]; then
    fail "Do not run the Aether installer as root. Run it as your desktop user."
fi
if [ -z "${HOME:-}" ]; then
    fail "HOME is not set. Run the installer from a normal login environment."
fi

# The runtime, Hyprland files, and user units stay under ~/.config to match the
# launcher, lock helper, systemd units, and documentation. Only the user config
# directory follows XDG_CONFIG_HOME, which the Config service also honours.
CONFIG_HOME="$HOME/.config"
COPY_TARGET="$CONFIG_HOME/quickshell/aether"
USER_CONFIG_DIR="${XDG_CONFIG_HOME:-$CONFIG_HOME}/aether"
USER_CONFIG_FILE="$USER_CONFIG_DIR/config.json"
HYPR_DIR="$CONFIG_HOME/hypr"
UNIT_DIR="$CONFIG_HOME/systemd/user"
STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"
BACKUP_DIR="$STATE_HOME/aether/backups/install-$STAMP"
LOCK_ENTRY="$COPY_TARGET/lock.qml"
LAUNCHER_PATH="/usr/local/bin/aether"
PAM_TEMPLATE="$REPO_ROOT/scripts/linux/aether-lock.pam"
PAM_TARGET="/etc/pam.d/aether-lock"

# Target Arch Linux (and Arch-based systems that identify as Arch).
OS_ID=""
OS_LIKE=""
if [ -r /etc/os-release ]; then
    OS_ID="$(. /etc/os-release >/dev/null 2>&1; printf '%s' "${ID:-}")"
    OS_LIKE="$(. /etc/os-release >/dev/null 2>&1; printf '%s' "${ID_LIKE:-}")"
fi
case " $OS_ID $OS_LIKE " in
    *" arch "*) ;;
    *) fail "This installer supports Arch Linux only (found ID='${OS_ID:-unknown}')." ;;
esac

if [ ! -f "$REPO_ROOT/shell/shell.qml" ] || [ ! -f "$REPO_ROOT/shell/lock.qml" ]; then
    fail "Missing Aether source files (shell/shell.qml or shell/lock.qml)."
fi
for required in \
    "$REPO_ROOT/assets" \
    "$REPO_ROOT/themes" \
    "$REPO_ROOT/config/defaults/config.json" \
    "$REPO_ROOT/config/schema/config.schema.json" \
    "$REPO_ROOT/scripts/linux/aether" \
    "$REPO_ROOT/scripts/linux/aether-lock-request" \
    "$REPO_ROOT/scripts/linux/aether-lock.pam" \
    "$REPO_ROOT/systemd/user/aether-shell.service" \
    "$REPO_ROOT/systemd/user/aether-lock.service" \
    "$REPO_ROOT/hyprland/hyprland.lua" \
    "$REPO_ROOT/hyprland/modules/appearance.lua" \
    "$REPO_ROOT/hyprland/modules/binds.lua" \
    "$REPO_ROOT/hyprland/modules/rules.lua" \
    "$REPO_ROOT/hyprland/modules/startup.lua" \
    "$REPO_ROOT/hyprland/hypridle.conf" \
    "$REPO_ROOT/hyprland/hyprsunset.conf"; do
    if [ ! -e "$required" ]; then
        fail "Missing Aether source file: $required"
    fi
done

for cmd in install cp mv rm grep sed cmp date mktemp tail wc sudo; do
    command -v "$cmd" >/dev/null 2>&1 || fail "Required command not found: $cmd"
done
if [ "$DO_PACKAGES" -eq 1 ] && ! command -v pacman >/dev/null 2>&1; then
    fail "pacman is required to install packages. Use --no-packages to skip packages."
fi
if [ "$DO_SERVICES" -eq 1 ] && ! command -v systemctl >/dev/null 2>&1; then
    fail "systemctl is required to enable services. Use --no-services to skip service setup."
fi

if [ "$ASSUME_YES" -eq 0 ] && [ ! -t 0 ]; then
    fail "No interactive terminal is attached. Re-run with --yes to install without prompts."
fi

# power-profiles-daemon conflicts with other power daemons on some systems.
POWER_PROFILES_WANTED=1
POWER_PROFILES_SKIP_REASON=""
if command -v pacman >/dev/null 2>&1; then
    if pacman -Qq tlp >/dev/null 2>&1; then
        POWER_PROFILES_WANTED=0
        POWER_PROFILES_SKIP_REASON="tlp is installed"
    elif pacman -Qq auto-cpufreq >/dev/null 2>&1; then
        POWER_PROFILES_WANTED=0
        POWER_PROFILES_SKIP_REASON="auto-cpufreq is installed"
    fi
fi
if [ "$POWER_PROFILES_WANTED" -eq 1 ]; then
    PACKAGES+=(power-profiles-daemon)
fi

printf 'Aether will be installed for user %s.\n\n' "$(id -un)"
printf 'Plan:\n'
if [ "$DO_PACKAGES" -eq 1 ]; then
    printf '  - Install %s Arch packages with sudo pacman (hyprland, quickshell, NetworkManager, PipeWire, BlueZ, UPower, and more).\n' "${#PACKAGES[@]}"
    if [ "$POWER_PROFILES_WANTED" -eq 0 ]; then
        printf '    power-profiles-daemon is skipped because %s.\n' "$POWER_PROFILES_SKIP_REASON"
    fi
else
    printf '  - Skip package installation (--no-packages).\n'
fi
if [ "$DO_SERVICES" -eq 1 ]; then
    printf '  - Enable NetworkManager, Bluetooth, UPower, and (when installed) power-profiles-daemon system services.\n'
    printf '  - Enable PipeWire, PipeWire Pulse, WirePlumber, and the Aether user units.\n'
else
    printf '  - Skip enabling and starting services (--no-services).\n'
fi
printf '  - Install the Aether runtime, user config, lock helper, Hyprland Lua modules, and user units.\n'
printf '  - Install the aether command at %s.\n' "$LAUNCHER_PATH"
if [ "$DO_PAM" -eq 1 ]; then
    printf '  - Show and ask before installing the PAM policy %s.\n' "$PAM_TARGET"
else
    printf '  - Skip the PAM policy (--no-pam).\n'
fi
printf '  - Back up replaced files under %s.\n' "$BACKUP_DIR"

if [ "$ASSUME_YES" -eq 0 ]; then
    answer=""
    if ! read -r -p "Continue? [Y/n] " answer; then
        printf '\nCancelled. No changes were made.\n'
        exit 0
    fi
    case "$answer" in
        ""|y|Y|yes|YES) ;;
        *)
            printf 'Cancelled. No changes were made.\n'
            exit 0
            ;;
    esac
fi

if ! sudo -v; then
    fail "sudo authentication failed. The installer needs sudo for packages, services, %s, and /etc/pam.d." "$LAUNCHER_PATH"
fi

ISSUES=()
HYPRIDLE_CONFIGURED=0
PAM_STATUS="not installed"
ENABLE_PPD=0

stage_dir=""
cleanup() {
    if [ -n "$stage_dir" ] && [ -d "$stage_dir" ]; then
        rm -rf "$stage_dir"
    fi
}
trap cleanup EXIT

say "Installing Arch packages"
if [ "$DO_PACKAGES" -eq 1 ]; then
    PACMAN_ARGS=(-S --needed)
    if [ "$ASSUME_YES" -eq 1 ]; then
        PACMAN_ARGS+=(--noconfirm)
    fi
    if ! sudo pacman "${PACMAN_ARGS[@]}" "${PACKAGES[@]}"; then
        printf '\nPackage installation failed. Update your package lists and system, then run the installer again:\n' >&2
        printf '  sudo pacman -Syu\n' >&2
        exit 1
    fi
    printf 'Package installation finished.\n'
else
    printf 'Skipped package installation (--no-packages).\n'
fi

if [ "$POWER_PROFILES_WANTED" -eq 1 ] && pacman -Qq power-profiles-daemon >/dev/null 2>&1; then
    ENABLE_PPD=1
fi

say "Checking installed commands"
missing=()
for cmd in qs Hyprland hyprctl hypridle hyprsunset uwsm wpctl brightnessctl cliphist wl-paste wl-copy systemctl loginctl; do
    command -v "$cmd" >/dev/null 2>&1 || missing+=("$cmd")
done
if [ "${#missing[@]}" -gt 0 ]; then
    printf 'Missing commands: %s\n\n' "${missing[*]}" >&2
    fail "Required commands are missing (${missing[*]}). Install the matching Arch packages (see docs/dependencies.md) and run the installer again. No Aether files or services were changed."
fi
printf 'Required commands are present.\n'

say "Installing Quickshell runtime to $COPY_TARGET"
stage_dir="$(mktemp -d "${TMPDIR:-/tmp}/aether-install.XXXXXX")"
mkdir -p "$stage_dir/runtime/config"
cp "$REPO_ROOT/shell/shell.qml" "$REPO_ROOT/shell/lock.qml" "$stage_dir/runtime/"
cp -R \
    "$REPO_ROOT/shell/core" \
    "$REPO_ROOT/shell/ui" \
    "$REPO_ROOT/shell/services" \
    "$REPO_ROOT/shell/features" \
    "$REPO_ROOT/shell/lockscreen" \
    "$stage_dir/runtime/"
cp -R "$REPO_ROOT/assets" "$REPO_ROOT/themes" "$stage_dir/runtime/"
cp -R "$REPO_ROOT/config/defaults" "$REPO_ROOT/config/schema" "$stage_dir/runtime/config/"
mkdir -p "$BACKUP_DIR" "$(dirname "$COPY_TARGET")"
if [ -e "$COPY_TARGET" ]; then
    cp -a "$COPY_TARGET" "$BACKUP_DIR/quickshell-aether"
    printf 'Backed up %s -> %s\n' "$COPY_TARGET" "$BACKUP_DIR/quickshell-aether"
    rm -rf "$COPY_TARGET"
fi
mv "$stage_dir/runtime" "$COPY_TARGET"
printf 'Installed runtime files.\n'

say "Preparing user configuration (never overwritten)"
mkdir -p "$USER_CONFIG_DIR"
if [ -f "$USER_CONFIG_FILE" ]; then
    printf 'Keeping existing %s\n' "$USER_CONFIG_FILE"
else
    cp "$REPO_ROOT/config/defaults/config.json" "$USER_CONFIG_FILE"
    printf 'Created %s from defaults.\n' "$USER_CONFIG_FILE"
fi

say "Installing lock request helper"
mkdir -p "$HOME/.local/bin"
if [ -e "$HOME/.local/bin/aether-lock-request" ] || [ -L "$HOME/.local/bin/aether-lock-request" ]; then
    cp -a "$HOME/.local/bin/aether-lock-request" "$BACKUP_DIR/aether-lock-request"
    printf 'Backed up %s -> %s\n' "$HOME/.local/bin/aether-lock-request" "$BACKUP_DIR/aether-lock-request"
fi
install -Dm755 "$REPO_ROOT/scripts/linux/aether-lock-request" "$HOME/.local/bin/aether-lock-request"
printf 'Installed %s\n' "$HOME/.local/bin/aether-lock-request"

say "Installing aether command at $LAUNCHER_PATH"
if [ -e "$LAUNCHER_PATH" ] || [ -L "$LAUNCHER_PATH" ]; then
    if cp "$LAUNCHER_PATH" "$BACKUP_DIR/usr-local-bin-aether" 2>/dev/null; then
        printf 'Backed up %s -> %s\n' "$LAUNCHER_PATH" "$BACKUP_DIR/usr-local-bin-aether"
    else
        warn "Could not back up the existing $LAUNCHER_PATH"
    fi
fi
if ! sudo install -Dm755 "$REPO_ROOT/scripts/linux/aether" "$LAUNCHER_PATH"; then
    fail "Could not install $LAUNCHER_PATH."
fi
printf 'Installed %s\n' "$LAUNCHER_PATH"

say "Installing systemd user units"
mkdir -p "$UNIT_DIR"
for unit in aether-shell.service aether-lock.service; do
    if [ -e "$UNIT_DIR/$unit" ] || [ -L "$UNIT_DIR/$unit" ]; then
        cp -a "$UNIT_DIR/$unit" "$BACKUP_DIR/$unit"
        printf 'Backed up %s -> %s\n' "$UNIT_DIR/$unit" "$BACKUP_DIR/$unit"
    fi
    install -Dm644 "$REPO_ROOT/systemd/user/$unit" "$UNIT_DIR/$unit"
done
printf 'Installed aether-shell.service and aether-lock.service.\n'

say "Enabling services"
if [ "$DO_SERVICES" -eq 0 ]; then
    printf 'Skipped service setup (--no-services).\n'
    printf 'Enable services later with:\n'
    printf '  sudo systemctl enable --now NetworkManager.service bluetooth.service upower.service\n'
    printf '  systemctl --user enable --now pipewire.service pipewire-pulse.service wireplumber.service\n'
    printf '  systemctl --user daemon-reload\n'
    printf '  systemctl --user enable aether-lock.service aether-shell.service\n'
else
    if systemctl is-enabled --quiet iwd.service 2>/dev/null; then
        warn "iwd.service is enabled separately. NetworkManager uses wpa_supplicant by default; do not run standalone iwd and NetworkManager on the same Wi-Fi device."
    fi
    if systemctl is-enabled --quiet systemd-networkd.service 2>/dev/null; then
        warn "systemd-networkd.service is enabled. NetworkManager and systemd-networkd may compete for interfaces."
    fi

    for unit in NetworkManager.service bluetooth.service upower.service; do
        if ! sudo systemctl enable --now "$unit"; then
            warn "Could not enable or start $unit."
            ISSUES+=("System service $unit is not enabled. Run: sudo systemctl enable --now $unit")
        fi
    done
    if [ "$ENABLE_PPD" -eq 1 ]; then
        if ! sudo systemctl enable --now power-profiles-daemon.service; then
            warn "Could not enable or start power-profiles-daemon.service."
            ISSUES+=("System service power-profiles-daemon.service is not enabled. Run: sudo systemctl enable --now power-profiles-daemon.service")
        fi
    fi

    if systemctl --user show-environment >/dev/null 2>&1; then
        for unit in pipewire.service pipewire-pulse.service wireplumber.service; do
            if ! systemctl --user enable --now "$unit"; then
                warn "Could not enable or start user unit $unit."
                ISSUES+=("User unit $unit is not enabled. Run: systemctl --user enable --now $unit")
            fi
        done

        if ! systemctl --user daemon-reload; then
            warn "Could not reload the systemd user manager."
        fi
        if systemctl --user enable aether-lock.service aether-shell.service; then
            printf 'Enabled aether-lock.service and aether-shell.service.\n'
        else
            warn "Could not enable the Aether user units."
            ISSUES+=("Aether user units are not enabled. Run: systemctl --user enable aether-lock.service aether-shell.service")
        fi

        if [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] && [ -n "${WAYLAND_DISPLAY:-}" ]; then
            systemctl --user import-environment WAYLAND_DISPLAY HYPRLAND_INSTANCE_SIGNATURE XDG_CURRENT_DESKTOP >/dev/null 2>&1 || true
            if systemctl --user restart aether-lock.service aether-shell.service; then
                printf 'Restarted both Aether user services.\n'
            else
                warn "Could not restart the Aether user services now."
                ISSUES+=("Aether services did not start in this session. Check: systemctl --user status aether-lock.service aether-shell.service")
            fi
        else
            printf 'Aether user units are enabled and will start with the next graphical session.\n'
        fi
    else
        warn "No systemd user bus is reachable. Enable the user units after logging in."
        ISSUES+=("User services (PipeWire and Aether) are not enabled. After login run: systemctl --user enable --now pipewire.service pipewire-pulse.service wireplumber.service; systemctl --user daemon-reload; systemctl --user enable aether-lock.service aether-shell.service")
    fi
fi

say "Installing Hyprland 0.57 Lua modules"
mkdir -p "$HYPR_DIR/aether"
for module in appearance binds rules startup; do
    if [ -e "$HYPR_DIR/aether/$module.lua" ] || [ -L "$HYPR_DIR/aether/$module.lua" ]; then
        cp -a "$HYPR_DIR/aether/$module.lua" "$BACKUP_DIR/hypr-aether-$module.lua"
        printf 'Backed up %s/aether/%s.lua -> %s\n' "$HYPR_DIR" "$module" "$BACKUP_DIR/hypr-aether-$module.lua"
    fi
    install -Dm644 "$REPO_ROOT/hyprland/modules/$module.lua" "$HYPR_DIR/aether/$module.lua"
done
printf 'Installed modules to %s/aether/\n' "$HYPR_DIR"

if [ -f "$HYPR_DIR/hyprland.lua" ]; then
    cp -a "$HYPR_DIR/hyprland.lua" "$BACKUP_DIR/hyprland.lua"
    printf 'Backed up %s/hyprland.lua -> %s\n' "$HYPR_DIR" "$BACKUP_DIR/hyprland.lua"
    for module in appearance binds rules startup; do
        if ! grep -Eq "require\\(['\"]aether\\.$module['\"]\\)" "$HYPR_DIR/hyprland.lua"; then
            if [ ! -s "$HYPR_DIR/hyprland.lua" ] || [ "$(tail -c 1 "$HYPR_DIR/hyprland.lua" | wc -l)" -eq 0 ]; then
                printf '\n' >> "$HYPR_DIR/hyprland.lua"
            fi
            printf 'require("aether.%s")\n' "$module" >> "$HYPR_DIR/hyprland.lua"
        fi
    done
    printf 'Appended missing Aether require() lines to existing %s/hyprland.lua (backup kept).\n' "$HYPR_DIR"
else
    install -Dm644 "$REPO_ROOT/hyprland/hyprland.lua" "$HYPR_DIR/hyprland.lua"
    printf 'Installed %s/hyprland.lua (Lua only; no hyprland.conf is created).\n' "$HYPR_DIR"
fi

if [ -f "$HYPR_DIR/hypridle.conf" ]; then
    cp -a "$HYPR_DIR/hypridle.conf" "$BACKUP_DIR/hypridle.conf"
    cp "$REPO_ROOT/hyprland/hypridle.conf" "$HYPR_DIR/aether/hypridle.conf.example"
    printf 'Backed up existing %s/hypridle.conf and kept it unchanged.\n' "$HYPR_DIR"
    printf 'Merge the lock triggers from %s/aether/hypridle.conf.example yourself (see docs/installation.md).\n' "$HYPR_DIR"
else
    install -Dm644 "$REPO_ROOT/hyprland/hypridle.conf" "$HYPR_DIR/hypridle.conf"
    HYPRIDLE_CONFIGURED=1
    printf 'Installed %s/hypridle.conf.\n' "$HYPR_DIR"
fi

if [ ! -f "$HYPR_DIR/hyprsunset.conf" ]; then
    install -Dm644 "$REPO_ROOT/hyprland/hyprsunset.conf" "$HYPR_DIR/hyprsunset.conf"
fi

say "PAM policy $PAM_TARGET"
if [ "$DO_PAM" -eq 0 ]; then
    printf 'Skipped PAM policy installation (--no-pam).\n'
    printf 'The lock screen will stay locked and report "Authentication is unavailable" until the policy is installed.\n'
    PAM_STATUS="not installed (--no-pam)"
    ISSUES+=("PAM policy $PAM_TARGET is not installed. The lock screen cannot unlock until it is installed.")
elif [ -f "$PAM_TARGET" ] && cmp -s "$PAM_TEMPLATE" "$PAM_TARGET" 2>/dev/null; then
    printf '%s already matches the Aether template; nothing to change.\n' "$PAM_TARGET"
    PAM_STATUS="installed (unchanged)"
else
    printf 'The lock screen authenticates through this PAM policy:\n\n'
    sed 's/^/  /' "$PAM_TEMPLATE"
    printf '\nIt includes Arch system-auth (password verification and PAM lockout policy).\n'
    install_pam=0
    if [ "$ASSUME_YES" -eq 1 ]; then
        install_pam=1
    else
        answer=""
        read -r -p "Install $PAM_TARGET? [y/N] " answer || true
        case "$answer" in
            y|Y|yes|YES) install_pam=1 ;;
        esac
    fi
    if [ "$install_pam" -eq 1 ]; then
        backup_ok=1
        if [ -f "$PAM_TARGET" ]; then
            if sudo cp -a "$PAM_TARGET" "$PAM_TARGET.aether-backup-$STAMP"; then
                printf 'Backed up existing policy to %s.aether-backup-%s\n' "$PAM_TARGET" "$STAMP"
            else
                warn "Could not back up the existing $PAM_TARGET; it was not changed."
                backup_ok=0
            fi
        fi
        if [ "$backup_ok" -eq 1 ]; then
            if sudo install -Dm644 "$PAM_TEMPLATE" "$PAM_TARGET"; then
                printf 'Installed %s.\n' "$PAM_TARGET"
                PAM_STATUS="installed"
            else
                warn "Could not install $PAM_TARGET."
                PAM_STATUS="not installed"
                ISSUES+=("PAM policy $PAM_TARGET could not be installed. The lock screen cannot unlock until it is installed.")
            fi
        else
            PAM_STATUS="not installed"
            ISSUES+=("PAM policy $PAM_TARGET was not installed because its backup failed.")
        fi
    else
        printf 'PAM policy not installed. The locker will stay locked and report "Authentication is unavailable" until you install it.\n'
        PAM_STATUS="not installed"
        ISSUES+=("PAM policy $PAM_TARGET is not installed. The lock screen cannot unlock until it is installed.")
    fi
fi

say "Installation complete"
printf 'Runtime:        %s\n' "$COPY_TARGET"
printf 'User config:    %s\n' "$USER_CONFIG_FILE"
printf 'Lock helper:    %s\n' "$HOME/.local/bin/aether-lock-request"
printf 'Aether command: %s\n' "$LAUNCHER_PATH"
printf 'PAM policy:     %s\n' "$PAM_STATUS"
printf 'Backups:        %s\n' "$BACKUP_DIR"
printf 'Hyprland Lua:   %s/hyprland.lua (requires aether.* modules)\n' "$HYPR_DIR"
if [ "$HYPRIDLE_CONFIGURED" -eq 0 ]; then
    printf 'Action needed:  merge %s/aether/hypridle.conf.example into %s/hypridle.conf for idle/pre-sleep locking.\n' "$HYPR_DIR" "$HYPR_DIR"
fi
printf '\nNext steps:\n'
if [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then
    printf '  1. Restart Hyprland or log out so the Hyprland Lua modules load.\n'
    printf '  2. Start the desktop from a local TTY with: aether\n'
else
    printf '  1. From a local TTY, start Aether with: aether\n'
    printf '  2. Inside Hyprland, run: aether (starts the Aether shell and locker services).\n'
fi
printf '  3. Confirm the locker answers: qs ipc --any-display -p "%s" call lock request\n' "$LOCK_ENTRY"
printf '  4. Test the lock screen from a disposable session before relying on it. See docs/lockscreen.md.\n'

if [ "${#ISSUES[@]}" -gt 0 ]; then
    printf '\nAction needed:\n'
    for issue in "${ISSUES[@]}"; do
        printf '  - %s\n' "$issue"
    done
fi
exit 0
