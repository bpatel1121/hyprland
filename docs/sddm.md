# The login screen (SDDM)

SDDM is the one surface theme-apply.sh cannot reach: it runs as its own user
and reads `/usr/share/sddm/themes`, not `~/.config`. So the greeter is themed
by a separate, root-requiring step you run once per theme (not on every
switch):

```
sudo ~/.config/hypr/scripts/sddm-apply.sh
```

That installs every theme's greeter into `/usr/share/sddm/themes/hypr-<name>`
and points SDDM at the active one via a drop-in in
`/etc/sddm.conf.d/` — `/etc/sddm.conf` itself is never touched. Preview it
without logging out:

```
sddm-greeter-qt6 --test-mode --theme /usr/share/sddm/themes/hypr-cyberpunk
```

Two layouts are shared by all themes, `sddm/dark.qml` and `sddm/light.qml`. What
a theme owns is `themes/<name>/sddm/theme.conf` (its colors, corners and where
the stack sits) and `metadata.desktop`, whose `MainScript` picks the layout.

The greeter mirrors hyprlock — same wallpaper (dimmed the same amount), same
input-field geometry and colors, pink frame / cyan content / red only on
failure — so boot → login → lock reads as one design. It is plain Qt Quick,
no Qt5Compat/GraphicalEffects dependency. One caveat: Qt decodes the `.webp`
wallpaper only with `qt6-imageformats` installed (the script warns if it's
missing). A theme without an `sddm/` dir simply leaves the login screen alone.

Each greeter is built aside and swapped in whole, so a failed install leaves the
previous one in place. Only the two layouts, `metadata.desktop`, `theme.conf` and
the wallpaper are installed, and links are refused: the script runs as root and
everything it installs is world-readable. `Current=` changes only when the active
theme's greeter was installed by that same run.

---

[← docs index](README.md) · [repo root](../README.md)
