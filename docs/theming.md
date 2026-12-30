# Theming

How the theme system works from the outside: switching between themes,
and adding one of your own.

## Switching

`SUPER+T` opens the shell's **theme picker** over the whole screen: one card
per directory in `themes/`, each its wallpaper, in a carousel with the centre
theme's name, polarity and twelve palette roles under it, so you see what you
are about to get. Left/Right or h/l browse, typing filters the carousel by
name, Enter applies. Nothing applies until then; Escape leaves everything as
it was. Or, from a shell:

```
~/.config/hypr/scripts/theme-switch.sh cyberpunk
```

Either way it is `theme-switch.sh` that runs: repoint `themes/current`, reload
Hyprland, then `theme-apply.sh` for everything outside Hyprland. The shell is
not restarted — the script's last line is a `qs ipc … call theme reload`, and
every surface rebinds to the new palette in place. Open wezterm windows recolor
live too: theme-apply nudges wezterm.lua's mtime, which triggers WezTerm's
config reload.

## Adding a theme

Copy `themes/cyberpunk` to `themes/<name>`, swap the palette and wallpaper,
and it appears in the picker automatically. Ship a `thumb.webp` beside the
wallpaper, 1280px wide (`magick wallpaper.webp -resize 1280x thumb.webp`, or
any tool): the picker draws its cards from that, so opening it never decodes
eight 4K images; CI fails a theme that has a wallpaper and no thumb. Only `theme.lua` is required —
every other file degrades gracefully if absent. A new theme inherits the shell's
behavior (bar modules, launcher grid, power-menu buttons) and the notification
layout for free, so in practice it needs a `palette.json` and a wallpaper. The
palette is the whole look of the bar, launcher, OSD and power menu: the twelve
roles plus the `effects`, `bar`, `launcher`, `osd` and `session` blocks (see
below). There is no stylesheet to write.

Behavior is not per-theme any more. Bar modules, intervals, the launcher's grid
and the power menu's buttons live once in `quickshell/settings.json`; a theme
decides how they look, not what they do.

Beyond the visual table, `theme.lua` takes optional identity keys:
`border_motion = <deciseconds/revolution>` runs the border gradient in motion
(omit it for a still border), `dim_strength = <0..1>` dims unfocused windows
so focus reads at a glance, `transition = "<swww type and flags>"` is the
wallpaper sweep a switch *to* this theme makes (`"wipe --transition-angle 45
--transition-duration 1.2"`; everything after the type passes through to
swww, so a theme can be a wave, a wipe, a grow or a plain dissolve), and
`tab_text` / `tab_text_inactive` are the groupbar's title colors when windows
are grouped (SUPER+G); the group border itself reuses `active_border`.

Themes are **dark by default**. A light theme declares itself with one line in
`theme.lua`:

```
polarity = "light",
```

theme-apply.sh reads that and flips the whole desktop's polarity in one go:
`prefer-light`, `adw-gtk3` instead of `-dark`, `Papirus-Light` — and because
Firefox and most websites honor `prefers-color-scheme`, the browser follows
without being told. [graphite](themes/graphite.md), the light monochrome
theme, is the worked example of what else a light palette has to think about:
a near-opaque island fill (a wallpaper frosted through a light fill goes
muddy), `wallpaper.brightness` near 1 so the lock screen and greeter don't dim
a light picture into slate, a frame that is *ink* rather than a hue (a 1px
near-black rim reads as a drawn line on paper where a colored one reads as a
sticker), and terminal-side files whose ANSI table is built for ≥ 4.5:1 on
near-white — the state colors printed down to ink weight, because a brass
that reads as a dot on the bar is unreadable as text on paper.

## The palette contract

`themes/<name>/theme.lua` owns **window chrome** — gaps, border size and colors,
rounding, blur, shadow. Hyprland reads it directly, and `scripts/theme-lib.sh`
scrapes a few scalars out of it with `sed`.

`themes/<name>/palette.json` owns **color as a vocabulary**, and the look of
every surface the shell in `quickshell/` draws. It is hand-written and validated
in CI; nothing generates it.

The twelve roles are not an invention — they are the `@define-color` block that
sat at the top of every theme's old `waybar/style.css`, which both dark themes
had independently converged on (those stylesheets are gone from the tree; the
roles are what survived them). Graphite, the light monochrome one, was written
straight into the vocabulary:

| role | what it is | cyberpunk | gruvbox | glacier | harbor | verdigris | vesper | graphite | inkwash | mercury | manga |
|---|---|---|---|---|---|---|---|---|---|---|---|
| `ground` | the desktop floor | `#030408` | `#1d2021` | `#0b1838` | `#0e1a20` | `#151712` | `#0a1c36` | `#e9e4e8` | `#ebe9e5` | `#000000` | `#e8e8e8` |
| `surface` | raised panels, popovers, inputs | `#0A0E1A` | `#282828` | `#15295a` | `#172730` | `#202928` | `#102a4e` | `#f6f3f5` | `#f6f5f2` | `#101010` | `#f5f5f5` |
| `hairline` | separators, unfocused borders | `#212638` | `#3c3836` | `#223b6e` | `#243a44` | `#2b372f` | `#1d3d66` | `#cfc8cf` | `#d6d3cb` | `#2a2a2a` | `#cfcfcf` |
| `dim` | de-emphasised text and glyphs | `#4D5A80` | `#665c54` | `#51578c` | `#4f7a84` | `#6a8460` | `#4d87b5` | `#8f8181` | `#8a8a7a` | `#6a6a6a` | `#858585` |
| `frame` | **the identity color** | `#F230B2` | `#fe8019` | `#5bd7fa` | `#e0ab5a` | `#7ea763` | `#f25a3c` | `#2b2427` | `#c89a3e` | `#dedede` | `#111111` |
| `readout` | every telemetry value | `#29BECC` | `#83a598` | `#e8f4ff` | `#f6c870` | `#cfdcc3` | `#eebfa6` | `#8a4f96` | `#3f4d2a` | `#b4b4b4` | `#2e2e2e` |
| `warn` | do-not-disturb; the warning step in the terminal-side ramps | `#F2D230` | `#fabd2f` | `#c3b1f0` | `#f27c35` | `#c9b85a` | `#f2c96b` | `#c0862a` | `#b8641e` | `#c8c8c8` | `#5c5c5c` |
| `ok` | a charging battery | `#30F291` | `#98971a` | `#8de6ff` | `#7dd3a6` | `#a6d98a` | `#7fbdea` | `#4f8a5a` | `#6f9a3a` | `#7e7e7e` | `#8e8e8e` |
| `urgent` | low battery, overdue, offline | `#F24848` | `#fb4934` | `#ff6b81` | `#eb4030` | `#d05f51` | `#ee4068` | `#c4475c` | `#c0392b` | `#ffffff` | `#000000` |
| `dormant` | empty workspaces, zeroed counters | `#898D99` | `#928374` | `#7f8fbf` | `#62939f` | `#8c9a74` | `#839aab` | `#877c82` | `#7d7d74` | `#8c8c8c` | `#767676` |
| `text` | default foreground | `#C8D0E0` | `#ebdbb2` | `#e6eefc` | `#efe6d3` | `#d9dcc8` | `#f3e6dd` | `#1d1719` | `#1c1b14` | `#ececec` | `#161616` |
| `launcher` | the one hue the bar never uses | `#A130F2` | `#d3869b` | `#b6ecf9` | `#82e0fa` | `#e3e894` | `#e48c74` | `#92589e` | `#286884` | `#9a9a9a` | `#4a4a4a` |

Alongside them, the per-surface identity — the structural differences between
the themes, which used to be scattered across four stylesheets:

| block | what it holds |
|---|---|
| `effects` | `glow` (cyberpunk's `text-shadow`, drawn by `GlowText.qml`), `glowRadius`, and `texture` — the overlay every panel fill carries, drawn by `Texture.qml` and clipped to the panel's corners: `scanlines` (gruvbox), `hatch` (graphite's pencil lines), `grain` (inkwash's paper speckle), `sheen` (glacier's light on ice), `horizon` (harbor's lamplight from the bottom edge), `vignette` (verdigris's stone lit from the middle), `rim` (vesper's light catching the right edge), `halftone` (manga's screentone), `chrome` (mercury's polished split) or `none` (cyberpunk, whose glow is the signature). `textureAlpha` overrides a kind's resting strength. A theme declares these; no surface guesses from the colors. |
| `bar.island` / `bar.chip` | island fill, opacity, radius, frame weight and alpha, chip radius and tint; `accentLine` is cyberpunk's 2px lit hairline along the inside top edge (0 draws none) |
| `launcher` | window opacity, radius, frame weight, input and row radii, font size |
| `osd` | pill opacity, radius (999 is a full pill), frame weight, track radius |
| `session` | backdrop and tile opacity, tile radius, frame weight and resting alpha, font size |
| `font` | family and two sizes |
| `wallpaper` | `brightness`, shared by `hyprlock.conf` and the SDDM greeter so boot → login → lock read as one design |

This is where "cyberpunk glows, gruvbox scans, graphite hatches" lives:
rounded glass with a pink bloom, versus sharp 4px corners, chunky 2px frames
and scanlines, versus near-opaque paper with a 1px ink rim and pencil
hatching, all come from these numbers, read through `Theme.qml`, and from
nothing in the QML itself. Every theme has exactly one panel texture or
glow as its signature, so a panel is recognizably its theme's even with the
colors covered.

[glacier](themes/glacier.md) frosts: the same numbers pushed the other way —
islands at 0.55 and the launcher at 0.62 over the repo's heaviest blur, 1px
ice-cyan hairlines at low alpha, a quiet cyan `glow` (the one glow theme
besides cyberpunk) and `readoutBright` declared so the active workspace is a
white → ice lozenge, with a white `sheen` from the top edge of every pane.
Frost is low opacity plus blur, not a color.

[harbor](themes/harbor.md) is dusk over water: a teal-black fill under a teal
sky, amber as both the frame and the readout, the smoke's cyan kept for the
launcher, and the `horizon` texture — lamplight in `frame` rising from the
bottom edge of every panel — with the window border turned to 90° so sky
sits over ground on every window.

[verdigris](themes/verdigris.md) is candlelit stone: a near-black fill at
0.82 under an olive sky, a witchlight-green frame and bone readouts, the
sun's pale yellow-green kept for the launcher, one 6px radius everywhere, and
the `vignette` texture — black closing in from the corners of every panel,
clear at the centre — with the slowest border drift in the set.

[vesper](themes/vesper.md) is rim light on cobalt: a night fill at 0.80
under a cobalt sky, a red-orange frame and peach readouts, the rim's lit
skin kept for the launcher, one 10px radius everywhere, and the `rim`
texture — `frame` catching the right edge of every panel and fading in over
its last 18% — with the window border turned horizontal, red fading to peach
left to right, and no drift at all.

[mercury](themes/mercury.md) and [manga](themes/manga.md) are the two
black-and-white themes, one dark and one light, and every role in both is a
grey: state is read by weight (an alert is the brightest thing on mercury
and the blackest on manga, and the pulse carries it) rather than by hue. The
one place a real hue survives is the terminal's ANSI table, muted toward
grey, because `ls` and `git` are not legible without one. Mercury sits on
true black (an OLED's pixels are off there) with the `chrome` texture, a lit
top half over a shadowed bottom; manga is ink on a printed page with
`halftone`, a screentone dot grid.

`schema/palette.schema.json` describes all of it; the `$schema` key at the top of
each palette gives editors completion and inline validation.

### Two rules CI enforces

- **`name` must match the directory.** A mismatch silently loads the wrong
  palette through the `current` symlink.
- **Every color `theme.lua` names must be a role in `palette.json`.** Window
  chrome sits pixel-adjacent to the bar and is not drawn by the shell, so this
  is what stops a border color and a bar frame drifting apart. A hueless shadow
  (`0x59000000`, as gruvbox uses — it has no glow by design) is exempt: absence
  of color is not a palette choice.

### What is NOT in palette.json

Everything the shell does not draw. The bar, launcher, OSD and power menu have no
stylesheet any more — `palette.json` is their only source, and a hue that is
not a role in it cannot appear on them (the QML holds no hex literal outside
`Theme.qml`'s fallbacks). The files that still carry their own hex
literals are the ones belonging to other programs: `theme.lua` (Hyprland's
borders and shadow), `gtk/gtk.css`, `swaync/style.css`, `hyprlock.conf`,
`sddm/theme.conf`, `wezterm/colors.lua`, `starship.toml`, `btop/theme.theme`,
`cava/config`, `fastfetch/config.jsonc` and `nvim.lua`. Each is hand-tuned to
its program's own quirks; generating them from the palette would mean rewriting
a dozen files for a vocabulary most of their formats cannot express. The
`theme.lua` cross-check above is the one place CI holds a literal-carrying file
to the palette, because it is the one that sits pixel-adjacent to the shell.

---

[← docs index](README.md) · [repo root](../README.md)
