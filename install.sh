#!/usr/bin/env bash
# Aether one-command installer for Arch Linux.
#
# From a repository checkout:
#   bash install.sh
#
# From GitHub (keeps the terminal attached for prompts):
#   bash <(curl -fsSL https://raw.githubusercontent.com/Plutonium-Workshop/aether/main/install.sh)
#
# This small entry point runs scripts/linux/install.sh from the local checkout.
# If it is started without the rest of the repository (for example from the
# raw GitHub URL), it downloads the main branch archive into a temporary
# directory and runs the installer from there. Pass --help for installer
# options.

set -euo pipefail

REPO_ARCHIVE_URL="https://github.com/Plutonium-Workshop/aether/archive/refs/heads/main.tar.gz"

script_path="${BASH_SOURCE[0]:-}"
script_dir=""
if [ -n "$script_path" ] && [ -f "$script_path" ]; then
    script_dir="$(cd -- "$(dirname -- "$script_path")" && pwd)"
fi

if [ -n "$script_dir" ] && [ -f "$script_dir/scripts/linux/install.sh" ] && [ -f "$script_dir/shell/shell.qml" ]; then
    exec bash "$script_dir/scripts/linux/install.sh" "$@"
fi

printf 'Aether installer: downloading %s\n' "$REPO_ARCHIVE_URL" >&2

command -v tar >/dev/null 2>&1 || {
    printf 'tar is required to unpack the Aether download.\n' >&2
    exit 1
}
if command -v curl >/dev/null 2>&1; then
    download() { curl -fsSL "$1"; }
elif command -v wget >/dev/null 2>&1; then
    download() { wget -qO- "$1"; }
else
    printf 'curl or wget is required to download Aether.\n' >&2
    exit 1
fi

tmp_dir="$(mktemp -d "${TMPDIR:-/tmp}/aether-download.XXXXXX")"
cleanup() {
    rm -rf "$tmp_dir"
}
trap cleanup EXIT

download "$REPO_ARCHIVE_URL" | tar -xz -C "$tmp_dir"

src_dir=""
for candidate in "$tmp_dir"/*; do
    if [ -d "$candidate" ] && [ -f "$candidate/scripts/linux/install.sh" ]; then
        src_dir="$candidate"
        break
    fi
done
if [ -z "$src_dir" ]; then
    printf 'The downloaded archive did not contain scripts/linux/install.sh.\n' >&2
    exit 1
fi

status=0
bash "$src_dir/scripts/linux/install.sh" "$@" || status=$?
exit "$status"
