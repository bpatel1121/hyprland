#!/usr/bin/env bash
# Backs the power menu (quickshell/session/SessionMenu.qml).
#
#   session-action.sh can                            one "<CanX> <answer>" line each
#   session-action.sh run <label> <CanX|""> <cmd>    run cmd, notify if it can't or didn't
#
# The menu starts `run` detached: a Process owned by the shell dies with it, and
# a shell restart must never take a running hyprlock down.
set -uo pipefail

# logind's answer: yes, challenge (needs a password), no (denied), na (unsupported).
ask() {
    busctl call org.freedesktop.login1 /org/freedesktop/login1 \
        org.freedesktop.login1.Manager "$1" 2>/dev/null | tr -d '"' | cut -d' ' -f2
}

fail() {
    echo "$1: $2" >&2
    notify-send -u critical "$1" "$2"
    exit 1
}

if [ "${1:-}" = can ]; then
    for c in CanSuspend CanHibernate CanReboot CanPowerOff; do echo "$c $(ask "$c")"; done
    exit 0
fi

label="$2" capability="$3" action="$4"
if [ -n "$capability" ]; then
    # Anything else goes ahead: systemctl prompts, or fails with a better reason.
    case "$(ask "$capability")" in
        na) fail "$label unavailable" "This machine is not set up for it (see docs/power.md)" ;;
        no) fail "$label denied" "The system policy does not allow it" ;;
    esac
fi
out=$(sh -c "$action" 2>&1) || fail "$label failed" "$(tail -n 3 <<<"${out:-no error message}")"
