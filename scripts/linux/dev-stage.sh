#!/usr/bin/env bash
# Stage the Aether runtime into a separate Quickshell config root for Linux
# development without replacing the installed config, PAM, units or Hyprland.
# Usage: scripts/linux/dev-stage.sh [target-dir]

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TARGET="${1:-${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/aether-dev}"

if [ -e "$TARGET" ]; then
    printf 'Target %s already exists. Remove it or pass another path.\n' "$TARGET" >&2
    exit 1
fi

mkdir -p "$TARGET/config"
cp "$REPO_ROOT/shell/shell.qml" "$REPO_ROOT/shell/lock.qml" "$TARGET/"
cp -R \
    "$REPO_ROOT/shell/core" \
    "$REPO_ROOT/shell/ui" \
    "$REPO_ROOT/shell/services" \
    "$REPO_ROOT/shell/features" \
    "$REPO_ROOT/shell/lockscreen" \
    "$TARGET/"
cp -R "$REPO_ROOT/assets" "$REPO_ROOT/themes" "$TARGET/"
cp -R "$REPO_ROOT/config/defaults" "$REPO_ROOT/config/schema" "$TARGET/config/"

printf 'Staged Aether runtime at %s\n\n' "$TARGET"
printf 'Run the main shell:  qs -c %s\n' "$(basename "$TARGET")"
printf 'Run the locker:      qs --no-duplicate -p "%s/lock.qml"\n' "$TARGET"
printf 'The locker still uses /etc/pam.d/aether-lock and the installed helper/units for real locking.\n'
