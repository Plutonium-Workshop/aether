#!/usr/bin/env bash
# Aether uninstaller. Removes installed runtime files, helper, aether command,
# user units, and Hyprland modules. Keeps user config/state/cache unless --purge
# is passed. Installed packages and enabled system services are left in place.
# Existing files were backed up by install.sh under ~/.local/state/aether/backups.
# Never run this on Windows.

set -euo pipefail
IFS=$'\n\t'

PURGE=0
ASSUME_YES=0
for arg in "$@"; do
    case "$arg" in
    --purge) PURGE=1 ;;
    --yes|-y) ASSUME_YES=1 ;;
    --help|-h)
        printf 'Usage: bash scripts/linux/uninstall.sh [--yes] [--purge]\n'
        printf '  --yes    do not prompt for confirmation\n'
        printf '  --purge  also remove ~/.config/aether, launcher state and palette cache\n'
        printf 'Packages and enabled system services are not removed.\n'
        exit 0
        ;;
    *)
        printf 'Unknown option: %s\n' "$arg" >&2
        exit 2
        ;;
    esac
done

if [ "$(id -u)" -eq 0 ]; then
    printf 'Do not run the Aether uninstaller as root. Run it as your desktop user.\n' >&2
    exit 1
fi
if [ -z "${HOME:-}" ]; then
    printf 'HOME is not set. Run the uninstaller from a normal login environment.\n' >&2
    exit 1
fi

# Match the installer and launcher: runtime, Hyprland, and user units live under
# ~/.config. The user config directory follows XDG_CONFIG_HOME.
CONFIG_HOME="$HOME/.config"
COPY_TARGET="$CONFIG_HOME/quickshell/aether"
USER_CONFIG_DIR="${XDG_CONFIG_HOME:-$CONFIG_HOME}/aether"
HYPR_DIR="$CONFIG_HOME/hypr"
UNIT_DIR="$CONFIG_HOME/systemd/user"
LAUNCHER_PATH="/usr/local/bin/aether"
STAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/aether/backups/uninstall-$STAMP"
mkdir -p "$BACKUP_DIR"

if [ "$ASSUME_YES" -eq 0 ]; then
    if [ ! -t 0 ]; then
        printf 'No interactive terminal; pass --yes to uninstall.\n' >&2
        exit 1
    fi
    printf 'This removes Aether runtime files, the lock helper, the aether command, user units and Hyprland modules.\n'
    printf 'User config, launcher state and palette cache are preserved unless --purge is given.\n'
    printf 'Installed packages and enabled system services are left in place.\n'
    read -r -p 'Continue? [y/N] ' answer || true
    case "$answer" in
    y|Y|yes|YES) ;;
    *) printf 'Cancelled.\n'; exit 0 ;;
    esac
fi

say() {
    printf '\n== %s ==\n' "$1"
}

say "Stopping and disabling user units"
if command -v systemctl >/dev/null 2>&1 && systemctl --user show-environment >/dev/null 2>&1; then
    systemctl --user disable --now aether-shell.service aether-lock.service 2>/dev/null || true
fi
for unit in aether-shell.service aether-lock.service; do
    if [ -f "$UNIT_DIR/$unit" ]; then
        cp -a "$UNIT_DIR/$unit" "$BACKUP_DIR/$unit"
        rm -f "$UNIT_DIR/$unit"
        printf 'Removed %s\n' "$UNIT_DIR/$unit"
    fi
done
if command -v systemctl >/dev/null 2>&1 && systemctl --user show-environment >/dev/null 2>&1; then
    systemctl --user daemon-reload || true
fi

say "Removing Quickshell runtime"
if [ -e "$COPY_TARGET" ]; then
    rm -rf "$COPY_TARGET"
    printf 'Removed %s\n' "$COPY_TARGET"
fi

say "Removing lock helper"
if [ -f "$HOME/.local/bin/aether-lock-request" ]; then
    cp -a "$HOME/.local/bin/aether-lock-request" "$BACKUP_DIR/aether-lock-request"
    rm -f "$HOME/.local/bin/aether-lock-request"
    printf 'Removed %s\n' "$HOME/.local/bin/aether-lock-request"
fi

say "Removing aether command"
if [ -e "$LAUNCHER_PATH" ] || [ -L "$LAUNCHER_PATH" ]; then
    cp "$LAUNCHER_PATH" "$BACKUP_DIR/usr-local-bin-aether" 2>/dev/null || true
    if command -v sudo >/dev/null 2>&1; then
        if sudo rm -f "$LAUNCHER_PATH"; then
            printf 'Removed %s\n' "$LAUNCHER_PATH"
        else
            printf 'Warning: could not remove %s. Remove it manually with: sudo rm -f %s\n' "$LAUNCHER_PATH" "$LAUNCHER_PATH" >&2
        fi
    else
        printf 'Warning: sudo is not available; remove %s manually.\n' "$LAUNCHER_PATH" >&2
    fi
fi

say "Removing Hyprland modules and require lines"
if [ -d "$HYPR_DIR/aether" ]; then
    cp -a "$HYPR_DIR/aether" "$BACKUP_DIR/hypr-aether"
    rm -rf "$HYPR_DIR/aether"
    printf 'Removed %s/aether\n' "$HYPR_DIR"
fi
if [ -f "$HYPR_DIR/hyprland.lua" ] && grep -Eq "require\(['\"]aether\." "$HYPR_DIR/hyprland.lua"; then
    cp -a "$HYPR_DIR/hyprland.lua" "$BACKUP_DIR/hyprland.lua"
    tmp="$(mktemp "${TMPDIR:-/tmp}/aether-hyprland.XXXXXX")"
    grep -Ev "require\(['\"]aether\." "$HYPR_DIR/hyprland.lua" | grep -v -F -- '-- Aether modules' > "$tmp" || true
    cat "$tmp" > "$HYPR_DIR/hyprland.lua"
    rm -f "$tmp"
    printf 'Removed Aether require() lines from %s/hyprland.lua (backup kept).\n' "$HYPR_DIR"
fi
if [ -f "$HYPR_DIR/hypridle.conf" ] && grep -Fq 'aether-lock-request' "$HYPR_DIR/hypridle.conf"; then
    printf 'Note: %s/hypridle.conf still references aether-lock-request; edit it if you no longer use Aether.\n' "$HYPR_DIR"
fi
if [ -f "$BACKUP_DIR/hypr-aether/hypridle.conf.example" ]; then
    printf 'Note: a copy of the Aether hypridle snippet was saved to %s/hypr-aether/ before removal.\n' "$BACKUP_DIR"
fi

say "PAM policy"
if [ -f /etc/pam.d/aether-lock ] && grep -Fq 'Aether lock screen' /etc/pam.d/aether-lock 2>/dev/null; then
    if [ "$ASSUME_YES" -eq 1 ]; then
        printf 'Leaving /etc/pam.d/aether-lock in place. Remove it manually with: sudo rm /etc/pam.d/aether-lock\n'
    elif [ -t 0 ]; then
        read -r -p 'Remove /etc/pam.d/aether-lock? [y/N] ' answer || true
        case "$answer" in
        y|Y|yes|YES)
            sudo rm -f /etc/pam.d/aether-lock
            printf 'Removed /etc/pam.d/aether-lock. Restore any .aether-backup-* file yourself if you had one before.\n'
            ;;
        *) printf 'Kept /etc/pam.d/aether-lock.\n' ;;
        esac
    fi
fi

if [ "$PURGE" -eq 1 ]; then
    say "Purging user config, state and cache"
    rm -rf "$USER_CONFIG_DIR"
    rm -rf "${XDG_STATE_HOME:-$HOME/.local/state}/aether"
    rm -rf "${XDG_CACHE_HOME:-$HOME/.cache}/aether"
    printf 'Removed user config, launcher state and palette cache.\n'
else
    printf '\nKept user config at %s, launcher state and palette cache. Use --purge to remove them.\n' "$USER_CONFIG_DIR"
fi

printf '\nUninstall finished. Backups from this run: %s\n' "$BACKUP_DIR"
printf 'Files backed up by install.sh are under ~/.local/state/aether/backups/install-*.\n'
printf 'Installed Arch packages and enabled system services were not removed.\n'
