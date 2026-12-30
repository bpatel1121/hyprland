#!/usr/bin/env bash
# Install EVERY theme's SDDM greeter system-wide, then point SDDM at the active
# one.
#
# Separate from theme-apply.sh on purpose: SDDM runs as its own user and reads
# /usr/share/sddm/themes, not ~/.config — so this needs root, and the rest of
# theme switching shouldn't.
#
#   sudo ~/.config/hypr/scripts/sddm-apply.sh
#
# Installing ALL themes rather than only themes/current is what makes a later
# SUPER+T survivable: every greeter is already on disk, so re-running this
# after a switch only rewrites one line in the drop-in. A theme without an
# sddm/ dir is skipped, per the repo's rule that everything but theme.lua
# degrades gracefully. One that fails keeps its previous greeter, and the exit
# status says so.
set -euo pipefail

# Repo root from the script's own location — NOT $HOME, which is /root under
# sudo and would resolve to the wrong (nonexistent) clone.
REPO="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
CUR="$REPO/themes/current"

[ "$(id -u)" -eq 0 ] || { echo "needs root: sudo $0" >&2; exit 1; }
[ -d "$CUR" ] || { echo "no active theme (themes/current missing)" >&2; exit 1; }

THEMES=/usr/share/sddm/themes
active="$(basename "$(readlink -f "$CUR")")"
mkdir -p "$THEMES"

# install_greeter <theme-dir> — build one greeter in a staging directory, then
# swap it in whole. Only the files named here are installed, and links are
# refused: root would follow them and publish whatever they point at. A subshell
# so `set -e` and the cleanup trap cover each theme on its own.
install_greeter() (
    set -e
    src="$1" name="hypr-$(basename "$1")"
    dest="$THEMES/$name"
    die() { echo "error: $name: $*" >&2; exit 1; }

    # Same glob-not-`ls` reasoning as theme_wallpaper() in scripts/theme-lib.sh
    # (ls output is not safely parseable — SC2012). Deliberately inlined rather
    # than sourced: this script runs as root under sudo and stays standalone, so
    # it gains neither a hard dependency under `set -e` nor a root-reads-a-
    # user-writable-sibling shape, for the sake of three lines.
    wall=""
    for w in "$src"/wallpaper.*; do
        if [ -e "$w" ] || [ -L "$w" ]; then wall="$w"; break; fi
    done

    for d in "$REPO/sddm" "$src/sddm" "$dest"; do
        [ ! -L "$d" ] || die "$d is a link — refused"
    done
    # The layouts are shared; the theme's metadata.desktop names the one it uses.
    files=("$REPO/sddm/dark.qml" "$REPO/sddm/light.qml"
           "$src/sddm/metadata.desktop" "$src/sddm/theme.conf" ${wall:+"$wall"})
    for f in "${files[@]}"; do
        [ ! -L "$f" ] || die "$f is a link — refused"
        [ -f "$f" ] || die "$f is missing"
    done
    grep -Eqx 'MainScript=(dark|light)\.qml' "$src/sddm/metadata.desktop" \
        || die "MainScript is neither dark.qml nor light.qml"

    # Next to the destination, so the swap is a rename. On any exit the previous
    # greeter goes back if the new one did not make it into place.
    stage="$(mktemp -d "$THEMES/.$name.XXXXXX")"
    trap '[ ! -d "$stage/old" ] || [ -e "$dest" ] || mv -T "$stage/old" "$dest"; rm -rf "$stage"' EXIT
    mkdir -m 755 "$stage/new"
    # 644: files that arrive owner-only (600) would be unreadable to the sddm
    # user — the greeter then silently falls back to its embedded theme with
    # "Permission denied".
    install -m 644 "${files[@]}" "$stage/new/"
    # The theme's own theme.conf carries its colors and layout values; only the
    # wallpaper's name is added here. [General] is the file's last section, so
    # appending is enough.
    printf 'background=%s\n' "${wall##*/}" >> "$stage/new/theme.conf"

    [ ! -e "$dest" ] || mv -T "$dest" "$stage/old"
    mv -T "$stage/new" "$dest"

    # Qt only decodes webp with the imageformats plugin installed.
    case "$wall" in *.webp)
        pacman -Q qt6-imageformats >/dev/null 2>&1 \
            || echo "warn: $name's wallpaper is webp but qt6-imageformats is not" \
                    "installed — that greeter's background will be black." \
                    "Fix: sudo pacman -S qt6-imageformats" >&2
    ;; esac
    echo "installed $dest"
)

failed=0 selectable=0
for theme in "$REPO"/themes/*/; do
    theme="${theme%/}"
    # themes/current is a symlink to one of its own siblings — following it
    # would install the active theme twice, under the name "hypr-current".
    if [ -L "$theme" ]; then continue; fi
    if [ ! -d "$theme/sddm" ]; then
        echo "hypr-${theme##*/}: no sddm/ dir — skipped"
        continue
    fi
    # Not `if install_greeter`: a condition would switch its `set -e` off.
    set +e; install_greeter "$theme"; rc=$?; set -e
    if [ "$rc" -ne 0 ]; then
        failed=1
    elif [ "${theme##*/}" = "$active" ]; then
        selectable=1
    fi
done

# Only a greeter THIS run installed: one left by an older run may be obsolete.
if [ "$selectable" = 0 ]; then
    echo "no greeter installed for the active theme ($active) — login screen left unchanged" >&2
    exit "$failed"
fi

# Point SDDM at the theme via a drop-in (never edits /etc/sddm.conf itself).
# Renamed into place: complete or absent, and never written through a link.
active="hypr-$active"
mkdir -p /etc/sddm.conf.d
tmp="$(mktemp /etc/sddm.conf.d/.hypr-theme.XXXXXX)"
printf '[Theme]\nCurrent=%s\n' "$active" > "$tmp"
chmod 644 "$tmp"
mv -T "$tmp" /etc/sddm.conf.d/10-hypr-theme.conf

# ...but /etc/sddm.conf OUTRANKS /etc/sddm.conf.d/*.conf (sddm.conf(5): files
# load conf.d first, the compat file last, latter wins). A stray Current= there
# beats this drop-in with no error anywhere, which looks exactly like "the
# theme never installed". Cheap to detect, impossible to debug blind.
if [ -f /etc/sddm.conf ] && grep -Eq '^[[:space:]]*Current[[:space:]]*=' /etc/sddm.conf; then
    echo "warn: /etc/sddm.conf sets Current= and OUTRANKS this drop-in —" \
         "remove that line or the greeter will not change" >&2
fi

echo "set $active in /etc/sddm.conf.d/10-hypr-theme.conf"
echo "preview without logging out:  sddm-greeter-qt6 --test-mode --theme /usr/share/sddm/themes/$active"
exit "$failed"
