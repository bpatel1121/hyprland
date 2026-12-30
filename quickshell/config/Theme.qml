pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// The active theme's colors, read from themes/current/palette.json.
//
// NAMED `Theme`, NOT `Palette`, on purpose: QtQuick exports its own `Palette`
// type (QQuickPalette) from 6.0 onward, and any file that imports QtQuick
// resolves the bare name to THAT instead of to this singleton. The symptom is
// not an import error — it is every color silently reading as undefined, with
// "Property 'withAlpha' of object QtQuick/Palette is not a function" as the only
// clue. Do not rename this back.
//
// That file is the CANONICAL color source for every shell surface. It is
// hand-written per theme and validated in CI; nothing generates it. The twelve
// role names were the @define-color block at the top of the old waybar
// stylesheets (git history), so this is the vocabulary the CSS always used.
//
// Every role has a fallback below. hyprland.lua guards its own theme load with
// pcall for the same reason: a missing or malformed theme must degrade to
// something readable, never to an unusable surface.
Singleton {
    id: root

    // Parsed palette.json, or {} before the first successful load.
    //
    // Every derived property below goes through a helper that tolerates this
    // being empty. Bindings are evaluated once at construction, BEFORE FileView
    // has read anything, and a helper that indexes into an undefined sub-object
    // throws there — which QML reports as "Unable to assign [undefined]" and
    // leaves the island with no color at all.
    property var data: ({})

    readonly property string themeName: Config.or_(root.data, "name", "unknown")

    // --- roles ---------------------------------------------------------------
    // Fallbacks are the Nord-ish set hyprland.lua falls back to, so a broken
    // palette looks deliberate rather than broken.
    readonly property var roles: Config.obj(root.data, "roles")

    property color ground:   root.role("ground",   "#2e3440")
    property color surface:  root.role("surface",  "#3b4252")
    property color hairline: root.role("hairline", "#434c5e")
    property color dim:      root.role("dim",      "#4c566a")
    property color frame:    root.role("frame",    "#88c0d0")
    property color readout:  root.role("readout",  "#88c0d0")
    property color warn:     root.role("warn",     "#ebcb8b")
    property color ok:       root.role("ok",       "#a3be8c")
    property color urgent:   root.role("urgent",   "#bf616a")
    property color dormant:  root.role("dormant",  "#616e88")
    property color text:     root.role("text",     "#eceff4")
    property color launcher: root.role("launcher", "#b48ead")

    // Optional roles fall back to their required neighbour rather than to a
    // literal, so a theme that omits them stays internally consistent.
    property color readoutBright: root.role("readoutBright", root.readout)
    property color surfaceAlt:    root.role("surfaceAlt",    root.surface)

    // --- font ----------------------------------------------------------------
    readonly property var fontData: Config.obj(root.data, "font")
    readonly property string fontFamily: Config.or_(root.fontData, "mono", "monospace")
    readonly property int fontSize: Config.or_(root.fontData, "size", 13)
    readonly property int fontSizeAccent: Config.or_(root.fontData, "sizeAccent", 16)

    // --- bar identity --------------------------------------------------------
    // Geometry that differs BY THEME (cyberpunk's rounded glass vs. gruvbox's
    // sharp CRT). Geometry that is the same for every theme lives in
    // quickshell/settings.json instead.
    readonly property var barData: Config.obj(root.data, "bar")
    readonly property var islandData: Config.obj(root.barData, "island")
    readonly property var chipData: Config.obj(root.barData, "chip")

    property color islandColor: Config.or_(root.islandData, "color", root.ground)
    property real islandOpacity: Config.or_(root.islandData, "opacity", 0.75)
    property real islandRadius: Config.or_(root.islandData, "radius", 12)
    property real islandBorderWidth: Config.or_(root.islandData, "borderWidth", 1)
    property real islandBorderOpacity: Config.or_(root.islandData, "borderOpacity", 0.2)

    // The 2px `frame` hairline along the inside top edge of each island — the
    // old `box-shadow: inset 0 2px 0`. 0 draws none (gruvbox).
    readonly property real islandAccentLine: Config.or_(root.islandData, "accentLine", 0)
    // Outer bloom in `frame`: alpha and blur radius. 0 alpha draws nothing.
    property real islandGlow: Config.or_(root.islandData, "glow", 0)
    property real islandGlowRange: Config.or_(root.islandData, "glowRange", 18)

    property real chipRadius: Config.or_(root.chipData, "radius", 8)
    property real chipOpacity: Config.or_(root.chipData, "opacity", 0.08)

    // The island fill, alpha already applied.
    readonly property color islandFill: root.withAlpha(root.islandColor, root.islandOpacity)
    // The island hairline: `frame` at the theme's declared edge alpha.
    readonly property color islandBorder: root.withAlpha(root.frame, root.islandBorderOpacity)

    // --- effects -------------------------------------------------------------
    // The structural tricks a theme uses. Glow is cyberpunk's signature (the
    // old `text-shadow: 0 0 Npx`); the panel texture is every other theme's —
    // gruvbox's scanlines, graphite's hatching, inkwash's grain, glacier's
    // sheen, harbor's horizon. Every surface asks these rather than guessing
    // from the colors — see components/GlowText.qml and components/Texture.qml.
    readonly property var effectsData: Config.obj(root.data, "effects")
    readonly property bool glow: Config.or_(root.effectsData, "glow", false) === true
    readonly property real glowRadius: Config.or_(root.effectsData, "glowRadius", 8)
    readonly property string texture: Config.or_(root.effectsData, "texture", "none")
    // -1: use the kind's resting strength (Texture.qml knows it).
    readonly property real textureAlpha: Config.or_(root.effectsData, "textureAlpha", -1)

    // --- launcher identity ---------------------------------------------------
    // What used to be wofi/style.css. Colors are roles; only geometry varies.
    readonly property var launcherData: Config.obj(root.data, "launcher")
    readonly property real launcherOpacity: Config.or_(root.launcherData, "opacity", 0.8)
    readonly property real launcherRadius: Config.or_(root.launcherData, "radius", 12)
    readonly property real launcherBorderWidth: Config.or_(root.launcherData, "borderWidth", 2)
    readonly property real launcherInputRadius: Config.or_(root.launcherData, "inputRadius", 8)
    readonly property real launcherEntryRadius: Config.or_(root.launcherData, "entryRadius", 8)
    readonly property int launcherFontSize: Config.or_(root.launcherData, "fontSize", 15)

    // --- osd identity --------------------------------------------------------
    // What used to be swayosd/style.css.
    readonly property var osdData: Config.obj(root.data, "osd")
    readonly property real osdOpacity: Config.or_(root.osdData, "opacity", 0.85)
    readonly property real osdRadius: Config.or_(root.osdData, "radius", 999)
    readonly property real osdBorderWidth: Config.or_(root.osdData, "borderWidth", 2)
    readonly property real osdTrackRadius: Config.or_(root.osdData, "trackRadius", 4)

    // --- session-menu identity -----------------------------------------------
    // What used to be wlogout/style.css.
    readonly property var sessionData: Config.obj(root.data, "session")
    readonly property real sessionWindowOpacity: Config.or_(root.sessionData, "windowOpacity", 0.85)
    readonly property real sessionTileOpacity: Config.or_(root.sessionData, "tileOpacity", 0.92)
    readonly property real sessionRadius: Config.or_(root.sessionData, "radius", 16)
    readonly property real sessionBorderWidth: Config.or_(root.sessionData, "borderWidth", 1)
    readonly property real sessionBorderOpacity: Config.or_(root.sessionData, "borderOpacity", 0.35)
    readonly property int sessionFontSize: Config.or_(root.sessionData, "fontSize", 18)

    // Re-read palette.json on demand. theme-switch.sh calls this over IPC
    // after repointing themes/current: the file watcher follows the resolved
    // inode, so a symlink that now points somewhere else is not a change it
    // can see — the file it was watching is byte-for-byte what it was.
    function reload() {
        paletteFile.reload();
    }

    // --- the crossfade -------------------------------------------------------
    // SUPER+T repoints themes/current and theme-apply.sh pokes reload() first,
    // before the wallpaper starts its sweep. Without these every surface
    // snapped to the new palette in one frame while the picture behind it took
    // two seconds to arrive. With them the bar, launcher, OSD and tiles fade
    // between palettes and the islands morph between the two themes' corners
    // and weights, in step with the wallpaper. The roles and the island
    // identity above are plain (not readonly) properties for exactly this:
    // a Behavior cannot ride a readonly property, and it leaves the binding
    // intact, so the next reload still re-reads palette.json. 600ms, a literal
    // in each line: qmllint cannot see this file's id through Quickshell's
    // Singleton type, and the wallpaper sweep this keeps step with is 1.8s.

    Behavior on ground   { ColorAnimation { duration: 600 } }
    Behavior on surface  { ColorAnimation { duration: 600 } }
    Behavior on hairline { ColorAnimation { duration: 600 } }
    Behavior on dim      { ColorAnimation { duration: 600 } }
    Behavior on frame    { ColorAnimation { duration: 600 } }
    Behavior on readout  { ColorAnimation { duration: 600 } }
    Behavior on warn     { ColorAnimation { duration: 600 } }
    Behavior on ok       { ColorAnimation { duration: 600 } }
    Behavior on urgent   { ColorAnimation { duration: 600 } }
    Behavior on dormant  { ColorAnimation { duration: 600 } }
    Behavior on text     { ColorAnimation { duration: 600 } }
    Behavior on launcher { ColorAnimation { duration: 600 } }
    Behavior on readoutBright { ColorAnimation { duration: 600 } }
    Behavior on surfaceAlt    { ColorAnimation { duration: 600 } }

    Behavior on islandColor         { ColorAnimation  { duration: 600 } }
    Behavior on islandOpacity       { NumberAnimation { duration: 600 } }
    Behavior on islandRadius        { NumberAnimation { duration: 600 } }
    Behavior on islandBorderWidth   { NumberAnimation { duration: 600 } }
    Behavior on islandBorderOpacity { NumberAnimation { duration: 600 } }
    Behavior on islandGlow          { NumberAnimation { duration: 600 } }
    Behavior on islandGlowRange     { NumberAnimation { duration: 600 } }
    Behavior on chipRadius          { NumberAnimation { duration: 600 } }
    Behavior on chipOpacity         { NumberAnimation { duration: 600 } }

    // --- helpers -------------------------------------------------------------

    // One role, or `fallback` when the palette omits it.
    function role(name, fallback) {
        const v = Config.or_(root.roles, name, "");
        return (typeof v === "string" && v.length > 0) ? v : fallback;
    }

    // Qt.alpha() is not available across every Qt 6 minor, so rebuild the color
    // explicitly. Colors in palette.json are deliberately opaque — alpha is the
    // consumer's decision, not the palette's.
    //
    // There is no Qt.color(): every caller passes one of the `color` properties
    // above, which already exposes r/g/b as reals in 0..1.
    function withAlpha(c, a) {
        return Qt.rgba(c.r, c.g, c.b, a);
    }

    FileView {
        id: paletteFile
        path: Paths.currentTheme + "/palette.json"
        watchChanges: true
        onFileChanged: this.reload()
        onLoaded: {
            try {
                root.data = JSON.parse(this.text());
            } catch (e) {
                console.warn("Palette: themes/current/palette.json is not valid JSON:", e);
            }
        }
        onLoadFailed: function (error) {
            console.warn("Palette: could not read themes/current/palette.json:", error,
                         "— falling back to built-in defaults.");
        }
    }
}
