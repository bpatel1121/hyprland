import QtQuick
import Quickshell
import Quickshell.Io
import "../config"

// The shape Updates and Aur share: a waybar-updates.sh counter that greys out
// at zero, refreshes when pacman.log grows, and opens an upgrade terminal.
ScriptChip {
    id: root

    // The shell command the click runs in a terminal.
    property string upgradeCommand: ""

    script: "waybar-updates.sh"

    readonly property bool pending: root.stateClass === "pending"

    bold: true
    glowOpacity: 0
    accent: root.pending ? Theme.readout : Theme.withAlpha(Theme.dormant, 0.45)
    tintColor: root.pending ? Theme.readout : Theme.dormant
    // pending: 0.10 / 0.12 in the CSS — the chip tint plus the "state" step
    // (0.10 / 0.11). zero: 0.06 in both themes.
    tintOpacity: root.pending ? Theme.chipOpacity + 0.03 : 0.06

    // Instant after any pacman or yay run, wherever it happened: every
    // transaction appends to pacman.log, and a FileView watches it without
    // loading it (preload off — the log is megabytes). One transaction writes
    // many lines, so the refresh waits for the log to go quiet for 3s. The
    // interval poll below only has to catch updates appearing upstream.
    FileView {
        path: "/var/log/pacman.log"
        preload: false
        watchChanges: true
        onFileChanged: settle.restart()
    }

    Timer {
        id: settle
        interval: 3000
        onTriggered: root.refresh()
    }

    // Detached, so a bar reload cannot kill an upgrade halfway through.
    onActivated: Quickshell.execDetached(["wezterm", "start", "--always-new-process", "--", "sh", "-c", root.upgradeCommand])
}
