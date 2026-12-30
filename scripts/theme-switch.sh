#!/usr/bin/env bash
# Switch the active theme: theme-switch.sh <name> — any directory in themes/
set -uo pipefail
# shellcheck source=scripts/theme-lib.sh
. "$(dirname -- "${BASH_SOURCE[0]}")/theme-lib.sh"
name="${1:?usage: theme-switch.sh <name>}"

fail() {
    echo "$1" >&2
    notify-send -u critical "Theme" "$1" 2>/dev/null
    exit 1
}

# A real directory directly under themes/. `current` is a link, and accepting it
# would point the link at itself.
dir="$HYPR/themes/$name"
if [[ "$name" == */* ]] || [ -L "$dir" ] || [ ! -f "$dir/theme.lua" ]; then
    fail "no such theme: $name"
fi

activate() {
    # RELATIVE symlink, deliberately. An absolute target would bake this machine's
    # username and clone path into a tracked path and break on any box where
    # either differs. "cyberpunk" resolves relative to themes/ and is portable.
    ln -sfn "$1" "$CUR" &&                      # 1. repoint symlink
        hyprctl reload >/dev/null 2>&1 &&       # 2. re-run hyprland.lua (dofile picks up theme)
        bash "$HYPR/scripts/theme-apply.sh"     # 3. sync wallpaper/GTK/swaync, poke the shell
}

previous=$(readlink "$CUR")
if ! activate "$name"; then
    [ -z "$previous" ] || activate "$previous"
    fail "Could not switch to $name — kept ${previous:-no theme}"
fi
if command -v notify-send >/dev/null 2>&1; then
    notify-send "Theme" "Switched to $name" 2>/dev/null || true
fi
