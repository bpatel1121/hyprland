# Future fixes

From the audit on 2026-12-30. Nothing here is fixed yet. Delete an entry once it
is done. Line numbers are from that day and will drift.

## Must fix

### 1. Clicking a workspace on the bar does nothing

`quickshell/modules/Workspaces.qml:189,237`

- **Problem:** The dots and the scratchpad ghost send the old commands
  (`workspace 3`, `togglespecialworkspace magic`). Hyprland now reads dispatches
  as Lua and rejects them. Quickshell 0.3.2 passes the text through unchanged, so
  the click only leaves a warning in the log. Found by reading the source; the
  live bar was not clicked.
- **Fix:** Send `hl.dsp.focus({ workspace = 3 })` with the clicked number, and
  `hl.dsp.workspace.toggle_special("magic")`.
- **Test:** Make the old-syntax check in `tests/scripts.sh` also match
  `Hyprland.dispatch("[a-z]`.

### 2. One event title can stop all calendar alerts

`scripts/calendar-lib.sh:44-47`, `scripts/calendar-notify.sh:28`

- **Problem:** Bash reads the `08` in a `[08m]` tag as a base-8 number, which is
  invalid, and the alert daemon exits until the next login (tested). The `m` is
  also optional, so `Exam [204]` alerts 204 minutes early and loses its room
  number.
- **Fix:** Make the `m` required and read the number as `10#`.
- **Test:** Add both titles to the calendar section of `tests/scripts.sh`.

### 3. Alerts are lost if the laptop was asleep

`scripts/calendar-notify.sh:30,38`

- **Problem:** Each alert is sent only during the exact minute it is due. Wake at
  9:55 for a 10:00 meeting and the 9:50 alert is skipped for good (tested with an
  event 5 minutes away: no alert).
- **Fix:** Send the early alert at any time between its due time and the start;
  the `.fired` file already stops repeats. Show the real minutes left, not the
  tag's number.
- **Test:** An event 5 minutes away with a 10 minute lead sends one alert.

## Should fix

### 4. A failed screenshot can still say "copied"

`hyprland.lua:356-380`

- **Problem:** In `grim - | wl-copy && notify-send`, only `wl-copy` is checked, so
  a failed `grim` still reports success. Cancelling the annotate shortcut
  (`SUPER+SHIFT+Print`) also runs `grim` with an empty region.
- **Fix:** Run the two copy commands in bash with `set -o pipefail`. For annotate,
  reuse the `g=$(slurp) || exit 0` step from the region shortcut.

### 5. The AUR counter says "up to date" when it could not check

`scripts/waybar-updates.sh:44`

- **Problem:** Every `yay` error is ignored. With no network it shows `0` and "up
  to date" (tested), for up to an hour. The pacman branch correctly shows `?`.
- **Fix:** Keep the error text. If the list is empty and there was an error or a
  timeout, show `?` like the pacman branch.
- **Test:** One offline run.

### 6. The music chip can control the wrong player

`quickshell/modules/Media.qml:44-51`

- **Problem:** It takes the first controllable player, even a paused one. A paused
  Firefox video listed before Spotify hides Spotify while it plays, and a click
  starts the video.
- **Fix:** Choose a player that is playing first, then fall back to today's rule.

### 7. A broken theme still reports success

`hyprland.lua:127-146`, `scripts/theme-switch.sh`

- **Problem:** With an error in `theme.lua`, Hyprland silently uses the built-in
  fallback colors and the message still says "Switched to…". Found by reading the
  code, not run.
- **Fix:** Send a notification with the load error when the fallback is used.

## Nice to have

### 8. The sound wave listens all day

`quickshell/modules/Cava.qml`, `scripts/waybar-cava.sh`

- **Problem:** `cava` runs even with no player open: 0.4% CPU, and the speaker
  stayed idle instead of suspending. The battery cost was not measured.
- **Fix:** Start this chip only while a media player is playing.

### 9. Two cursor commands do nothing

`scripts/theme-apply.sh:108-109`

- **Problem:** `hyprctl keyword env` answers `unknown request` on this Hyprland,
  and the script hides it. The reload in `theme-switch.sh` already runs the
  `XCURSOR_THEME` line in `hyprland.lua`.
- **Fix:** Delete both lines and correct the comment above them.

### 10. Two theme colors are loaded but never used

`quickshell/config/Theme.qml:46,59,161,171`

- **Problem:** No part of the shell uses the `dim` or `surfaceAlt` properties.
- **Fix:** Delete these four lines. Keep the colors in `palette.json`: the theme
  picker and CI read those directly.

### 11. Some docs describe steps that are gone

`docs/theming.md:21-24`, `docs/architecture.md`, `quickshell/README.md:75`,
`scripts/waybar-cava.sh:18-24`

- **Problem:** They say the shell reload is the last line of `theme-apply.sh` (it
  runs near the start), that the script touches `wezterm.lua`, and that it kills
  the sound wave script. It does neither.
- **Fix:** Correct the sentences and delete the old Waybar history.

---

[← docs index](README.md) · [repo root](../README.md)
