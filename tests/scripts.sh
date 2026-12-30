#!/usr/bin/env bash
# Behavior tests for the user-side scripts: power menu, theme switch, calendar.
#
#   tests/scripts.sh
#
# Everything runs against a throwaway $HOME and a PATH holding ONLY stand-ins
# plus a few coreutils, so a broken test can never reach the real systemctl or
# hyprctl and take the session down with it.
# shellcheck disable=SC2016,SC2329  # stub bodies expand later; check() calls not()
set -uo pipefail
REPO="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
export HOME="$T/home" LOG="$T/log" NOTES="$T/notes"
unset XDG_DATA_HOME XDG_CONFIG_HOME
mkdir -p "$HOME" "$T/bin"
bad=0
check() { # check <what> <command...>
    local what="$1"; shift
    if "$@"; then echo "OK   $what"; else echo "FAIL $what"; bad=1; fi
}
not() { ! "$@"; }

PY=$(command -v python3)
for c in awk basename bash cat chmod cp cut date dirname flock grep head ln mkdir mktemp mv \
         readlink rm sed seq sh sleep sort tail timeout touch tr; do
    ln -s "$(command -v "$c")" "$T/bin/$c"
done
stub() { printf '#!/bin/sh\n%s\n' "$2" > "$T/bin/$1"; chmod +x "$T/bin/$1"; }
for c in systemctl hyprlock hyprctl; do
    stub "$c" 'echo "'"$c"' $*" >> "$LOG"; [ -z "${FAIL:-}" ] || { echo "'"$c"' broke"; exit 1; }'
done
stub notify-send 'echo "$*" >> "$NOTES"'
stub busctl 'echo "s \"${CAN:-yes}\""'
for c in pkill pgrep swaync-client gsettings awww awww-daemon qs; do stub "$c" 'exit 0'; done
export PATH="$T/bin"
reset() { : > "$LOG"; : > "$NOTES"; }

# --- power menu ---------------------------------------------------------------
"$PY" - "$REPO/quickshell/settings.json" > "$T/actions" <<'PY'
import json, sys
for b in json.load(open(sys.argv[1]))['surfaces']['session']['buttons']:
    print(b['label'], b.get('capability', '-'), b['action'], sep='\t')
PY
run() { bash "$REPO/scripts/session-action.sh" run "$label" "$cap" "$action" 2>/dev/null; }
check "six power tiles" [ "$(grep -c . "$T/actions")" = 6 ]
while IFS=$'\t' read -r label cap action; do
    [ "$cap" = - ] && cap=""
    reset; run
    check "$label: runs once, quietly" [ "$(grep -c . "$LOG"):$(grep -c . "$NOTES")" = 1:0 ]
    reset; FAIL=1 run
    check "$label: failure is reported with its error" grep -q "$label failed.*broke" "$NOTES"
    [ -n "$cap" ] || continue
    for can in na no; do
        reset; CAN=$can run
        check "$label: $can blocks it and says so" [ "$(grep -c . "$LOG"):$(grep -c "$label" "$NOTES")" = 0:1 ]
    done
    reset; CAN=challenge run
    check "$label: a request needing a password still goes out" [ "$(grep -c . "$LOG")" = 1 ]
done < "$T/actions"
label=ghost cap="" action=no-such-command; reset; run
check "missing executable is reported" grep -q "ghost failed.*not found" "$NOTES"

action=$(awk -F'\t' '$1 == "logout" { print $3 }' "$T/actions"); label=logout
reset; run
check "logout uses the Lua dispatcher" grep -qxF "hyprctl dispatch hl.dsp.exit()" "$LOG"
stub hyprshutdown 'echo hyprshutdown >> "$LOG"; exit 1'
reset; run
check "a failed hyprshutdown does not force an exit" [ "$(cat "$LOG")" = hyprshutdown ]
rm "$T/bin/hyprshutdown"
check "no hook or tile uses the old dispatcher syntax" \
    not grep -rnE 'hyprctl dispatch [a-z]' "$REPO/hypridle.conf" "$REPO/quickshell" "$REPO/hyprland.lua"

# --- theme switch ---------------------------------------------------------------
H="$HOME/.config/hypr"; mkdir -p "$H/themes"
cp -r "$REPO/scripts" "$REPO/swaync" "$H/"
for t in cyberpunk vesper; do cp -r "$REPO/themes/$t" "$H/themes/"; done
mkdir "$H/themes/empty"
# The real one loops until pkill, a stand-in here, stops it.
echo : > "$H/scripts/border-motion.sh"
ln -s cyberpunk "$H/themes/alias"
switch() { bash "$H/scripts/theme-switch.sh" "$1" >/dev/null 2>&1; }
active() { readlink "$H/themes/current"; }

echo mine > "$HOME/.config/starship.toml"
mkdir -p "$HOME/.icons/default" "$HOME/.config/cava"
echo mine > "$HOME/.icons/default/index.theme"
ln -s /my/own/cava "$HOME/.config/cava/config"
reset; switch cyberpunk
check "switch selects the theme" [ "$(active)" = cyberpunk ]
check "unmanaged file is kept" grep -qsx mine "$HOME/.config/starship.toml.pre-hypr"
check "unmanaged cursor default is kept" grep -qsx mine "$HOME/.icons/default/index.theme.pre-hypr"
check "unmanaged link is kept" [ "$(readlink "$HOME/.config/cava/config.pre-hypr")" = /my/own/cava ]
check "theme file is linked" [ "$(readlink "$HOME/.config/starship.toml")" = "$H/themes/current/starship.toml" ]
switch vesper
check "own links are not backed up again" [ ! -e "$HOME/.config/starship.toml.pre-hypr.~1~" ]
check "own cursor file is not backed up again" grep -qsx mine "$HOME/.icons/default/index.theme.pre-hypr"
rm "$HOME/.config/starship.toml"; echo second > "$HOME/.config/starship.toml"; switch vesper
check "an older backup is never overwritten" \
    [ "$(cat "$HOME"/.config/starship.toml.pre-hypr* | sort | tr '\n' ' ')" = "mine second " ]

rm "$HOME/.config/starship.toml"; echo keep > "$HOME/.config/starship.toml"
real_mv=$(readlink "$T/bin/mv"); rm "$T/bin/mv"; stub mv 'exit 1'
switch vesper
check "a failed backup leaves the file alone" grep -qx keep "$HOME/.config/starship.toml"
rm "$T/bin/mv"; ln -s "$real_mv" "$T/bin/mv"

for n in current alias empty nope . .. ../themes/cyberpunk cyberpunk/; do
    reset; switch "$n"; rc=$?
    check "'$n' is rejected, selection unchanged" [ "$rc:$(active):$(grep -c 'Switched' "$NOTES")" = 1:vesper:0 ]
done
reset; FAIL=1 switch cyberpunk; rc=$?
check "a failed reload restores the selection" [ "$rc:$(active):$(grep -c 'Switched' "$NOTES")" = 1:vesper:0 ]

# --- calendar -------------------------------------------------------------------
# Two meetings at the same minute, starting now, plus a third seen by its lead.
# The alert window is one minute, so do not start at the end of one.
[ "$(date +%-S)" -lt 55 ] || sleep 6
now=$(date +%s); at=$(date -d "@$((now - now % 60))" '+%Y-%m-%d %H:%M')
soon=$(date -d "@$((now - now % 60 + 600))" '+%Y-%m-%d %H:%M')
cat > "$T/bin/khal" <<EOK
#!/bin/sh
fmt=\$3
row() { printf '%s\n' "\$fmt" | sed "s/{start-date} {start-time}/\$1/; s/{uid}/\$2/; s/{title}/\$3/"; }
row "$at" u1 "alpha | one"; row "$at" u2 beta; row "$soon" u3 gamma; row "$soon" u4 delta
EOK
chmod +x "$T/bin/khal"
# Two passes of the daemon's loop: the second must stay silent.
rm "$T/bin/sleep"; stub sleep 'echo x >> "$HOME/passes"; [ "$(grep -c . "$HOME/passes")" -lt 2 ] || kill "$PPID"'
reset; (timeout 20 bash "$REPO/scripts/calendar-notify.sh"; :) 2>/dev/null
check "each simultaneous event alerts exactly once" \
    [ "$(grep -c 'alpha | one now' "$NOTES"):$(grep -c 'beta now' "$NOTES"):$(grep -c 'gamma in 10' "$NOTES"):$(grep -c 'delta in 10' "$NOTES")" = 1:1:1:1 ]
out=$(bash "$REPO/scripts/waybar-agenda.sh")
check "agenda chip shows titles, not ids" grep -q 'alpha | one.*beta' <<<"$out"
check "agenda chip leaks no id" not grep -qE 'u[1-4]' <<<"$out"

exit $bad
