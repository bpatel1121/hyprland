#!/usr/bin/env bash
# Tests scripts/sddm-apply.sh by really running it as root, so it wants a
# throwaway system. CI uses a container; on a desktop, bubblewrap makes one:
#
#   bwrap --unshare-user --uid 0 --gid 0 --ro-bind / / --dev /dev --proc /proc \
#     --tmpfs /tmp --tmpfs /usr/share/sddm/themes --tmpfs /etc/sddm.conf.d \
#     --setenv THROWAWAY 1 --setenv SRC ~/.config/hypr bash ~/.config/hypr/tests/sddm.sh
# shellcheck disable=SC2329  # check() calls not() and loads()
set -uo pipefail
[ "${THROWAWAY:-}" = 1 ] || { echo "overwrites the installed login themes — see the header" >&2; exit 1; }
SRC="${SRC:-$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)}"
DEST=/usr/share/sddm/themes; CONF=/etc/sddm.conf.d/10-hypr-theme.conf
R=$(mktemp -d); trap 'rm -rf "$R"' EXIT; chmod 755 "$R"
bad=0
check() {
    local what="$1"; shift
    if "$@"; then echo "OK   $what"; else echo "FAIL $what"; bad=1; fi
}
not() { ! "$@"; }
fresh() { # fresh [theme...] — a clean checkout copy with vesper active
    rm -rf "$R/repo"; mkdir -p "$R/repo/themes"
    cp -r "$SRC/scripts" "$SRC/sddm" "$R/repo/"
    for t in "${@:-vesper}"; do cp -r "$SRC/themes/$t" "$R/repo/themes/"; done
    ln -sfn vesper "$R/repo/themes/current"
}
apply() { bash "$R/repo/scripts/sddm-apply.sh" >"$R/out" 2>&1; }
sum() { (cd "$DEST/$1" && cat -- * | md5sum); }

# Offscreen test-mode run as the greeter's own account where this system can
# switch to it. A theme that fails to load logs an error or falls back.
as=(); runuser -u sddm -- true 2>/dev/null && as=(runuser -u sddm --)
loads() {
    local log
    log=$(cd / && HOME=/tmp XDG_RUNTIME_DIR=/tmp QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 \
        timeout 5 "${as[@]}" sddm-greeter-qt6 --test-mode --theme "$DEST/$1" 2>&1)
    if ! grep -q "Adding view" <<<"$log" \
        || grep -iE 'fallback|embedded|cannot open|permission denied|no such file|not a type|unsupported image|is not defined' <<<"$log"; then
        echo "$log"; return 1
    fi
}

all=()
for d in "$SRC"/themes/*/; do [ -L "${d%/}" ] || all+=("$(basename "$d")"); done
fresh "${all[@]}"; mkdir -p "$DEST/hypr-vesper"; echo old > "$DEST/hypr-vesper/Main.qml"
apply; check "installs every theme" [ "$?:$(find "$DEST" -name 'hypr-*' | wc -l)" = "0:${#all[@]}" ]
check "selects the active theme" grep -qx 'Current=hypr-vesper' "$CONF"
check "obsolete files are gone" [ ! -e "$DEST/hypr-vesper/Main.qml" ]
check "no staging left behind" [ -z "$(find "$DEST" -maxdepth 1 -name '.*' ! -path "$DEST")" ]
check "world-readable" [ -z "$(find "$DEST"/hypr-* ! -perm -o=r)" ]
if command -v sddm-greeter-qt6 >/dev/null; then
    cp -r "$DEST/hypr-vesper" "$DEST/broken"; rm "$DEST/broken/dark.qml"
    # A greeter never exits by itself, so each costs its full timeout: together.
    for d in "$DEST"/*/; do
        n=$(basename "$d"); { loads "$n" > "$R/$n.log"; echo $? > "$R/$n.rc"; } &
    done
    wait
    for d in "$DEST"/hypr-*/; do
        n=$(basename "$d")
        check "$n loads ($(sed -n 's/^MainScript=//p' "$d/metadata.desktop"))" [ "$(cat "$R/$n.rc")" = 0 ]
        [ "$(cat "$R/$n.rc")" = 0 ] || cat "$R/$n.log"
    done
    check "a missing layout is noticed" [ "$(cat "$R/broken.rc")" != 0 ]
    rm -r "$DEST/broken"
else
    echo "FAIL sddm-greeter-qt6 is not installed"; bad=1
fi

before=$(sum hypr-vesper)
echo secret > "$R/secret"; chmod 600 "$R/secret"
broken() { # broken <what> — the active theme must fail and nothing may change
    printf '[Theme]\nCurrent=hypr-manga\n' > "$CONF"
    apply; local rc=$?
    check "$1: reported" [ $rc != 0 ]
    check "$1: previous greeter intact" [ "$(sum hypr-vesper)" = "$before" ]
    check "$1: previous selection kept" grep -qx 'Current=hypr-manga' "$CONF"
    check "$1: nothing private published" not grep -rq secret "$DEST"
}
V="$R/repo/themes/vesper"
fresh; rm "$V"/wallpaper.*; ln -s "$R/secret" "$V/wallpaper.webp";       broken "linked wallpaper"
fresh; ln -sf "$R/secret" "$V/sddm/theme.conf";                          broken "linked file"
fresh; mv "$V/sddm" "$R/repo/moved"; ln -s "$R/repo/moved" "$V/sddm";    broken "linked sddm dir"
fresh; mv "$R/repo/sddm" "$R/repo/lay"; ln -s lay "$R/repo/sddm";        broken "linked layouts dir"
fresh; rm "$V/sddm/theme.conf";                                          broken "missing theme.conf"
fresh; rm "$R/repo/sddm/dark.qml";                                       broken "missing layout"
fresh; sed -i 's/^MainScript=.*/MainScript=other.qml/' "$V/sddm/metadata.desktop"; broken "unknown MainScript"

fresh; cp "$R/secret" "$V/sddm/notes.txt"; apply
check "stray files are not published" not grep -rq secret "$DEST"

fresh; rm -r "$V/sddm"; printf '[Theme]\nCurrent=hypr-manga\n' > "$CONF"; apply
check "a theme without sddm/ is not selected from a stale install" grep -qx 'Current=hypr-manga' "$CONF"

fresh; mv "$DEST/hypr-vesper" "$R/away"; ln -s "$R/away" "$DEST/hypr-vesper"; apply
check "linked destination is refused" [ $? != 0 ]
check "linked destination is left alone" [ -L "$DEST/hypr-vesper" ]
rm "$DEST/hypr-vesper"

fresh; rm -f "$CONF"; echo untouched > "$R/target"; ln -s "$R/target" "$CONF"; apply
check "a linked drop-in is replaced, not written through" grep -qx untouched "$R/target"
check "the drop-in is world-readable" [ "$(stat -c %a "$CONF")" = 644 ]

exit $bad
