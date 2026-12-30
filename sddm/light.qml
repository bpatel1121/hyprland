// The light login screen (SDDM greeter), shared by: graphite, inkwash, manga.
//
// Everything a theme owns — colors, corners, where the stack sits — comes from
// its themes/<name>/sddm/theme.conf through SDDM's `config` object; the theme
// picks this layout with MainScript in its metadata.desktop. Same wallpaper,
// palette and input geometry as that theme's hyprlock.conf, so boot -> login
// -> lock reads as one design. Offsets are fractions of the screen so the
// stack lands on the same patch of picture at any resolution or Qt scale.
//
// Deliberately plain Qt Quick: no Qt5Compat.GraphicalEffects (blur/glow),
// which would add a package dependency for one visual flourish.
//
// Installed system-wide by scripts/sddm-apply.sh (SDDM runs as its own user
// and cannot read ~/.config). Preview without logging out:
//   sddm-greeter-qt6 --test-mode --theme /usr/share/sddm/themes/hypr-<name>

import QtQuick 2.15
import QtQuick.Controls 2.15

Rectangle {
    id: root
    width: 1920
    height: 1080          // greeter resizes the root item to the real screen
    color: root.cGround   // in case the wallpaper fails to load

    // Colors carry the theme's palette.json role names.
    readonly property color cGround:  config.ground
    readonly property color cFrame:   config.frame
    readonly property color cUrgent:  config.urgent
    readonly property color cDim:     config.dim
    readonly property color cSurface: config.surface
    readonly property color cSeam:    config.hairline
    readonly property string mono:    "JetBrainsMono Nerd Font"

    // The paper tile under the login fields and, with `powerPane`, the power row.
    readonly property color cardFill: Qt.rgba(root.cGround.r, root.cGround.g, root.cGround.b, Number(config.cardOpacity))
    readonly property color cardEdge: Qt.rgba(root.cFrame.r, root.cFrame.g, root.cFrame.b, Number(config.cardEdgeOpacity))

    // One flag drives the failure state (border + message) so the card never
    // has to re-layout: the message keeps its row and only changes opacity.
    property bool failed: false

    // Fractions of the screen, plus a pixel offset for clock and card.
    readonly property real stackX: root.width * Number(config.stackX)
    readonly property real clockY: root.height * Number(config.clockY) + Number(config.clockOffset)
    readonly property real cardY:  root.height * Number(config.cardY) + Number(config.cardOffset)

    // --- wallpaper
    Image {
        anchors.fill: parent
        source: config.background
        fillMode: Image.PreserveAspectCrop
    }
    Rectangle { anchors.fill: parent; color: config.scrim; opacity: Number(config.scrimOpacity) }

    // --- clock
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.horizontalCenterOffset: root.stackX
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: root.clockY
        spacing: 8

        Text {
            id: clockText
            anchors.horizontalCenter: parent.horizontalCenter
            color: config.clock
            font.family: root.mono
            font.pixelSize: 96
            font.bold: true
            text: Qt.formatTime(new Date(), "HH:mm")
        }
        Text {
            id: dateText
            anchors.horizontalCenter: parent.horizontalCenter
            color: config.date
            font.family: root.mono
            font.pixelSize: 16
            text: Qt.formatDate(new Date(), "dddd, dd MMMM")
        }
    }
    Timer {
        interval: 1000; running: true; repeat: true
        onTriggered: {
            clockText.text = Qt.formatTime(new Date(), "HH:mm")
            dateText.text  = Qt.formatDate(new Date(), "dddd, dd MMMM")
        }
    }

    // --- login card
    Rectangle {
        id: card
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.horizontalCenterOffset: root.stackX
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: root.cardY
        width: panel.width + 48
        height: panel.height + 40
        radius: Number(config.cardRadius)
        color: root.cardFill
        border.width: 1
        border.color: root.cardEdge

        Column {
            id: panel
            anchors.centerIn: parent
            spacing: 10

            Rectangle {
                width: 320; height: 34; radius: Number(config.inputRadius)
                color: root.cSurface
                border.width: 1
                border.color: userInput.activeFocus ? config.focus : root.cSeam
                anchors.horizontalCenter: parent.horizontalCenter
                TextInput {
                    id: userInput
                    anchors.fill: parent
                    anchors.leftMargin: 14; anchors.rightMargin: 14
                    verticalAlignment: TextInput.AlignVCenter
                    color: root.cDim
                    font.family: root.mono
                    font.pixelSize: 13
                    text: userModel.lastUser
                    selectByMouse: true
                    onAccepted: passInput.forceActiveFocus()
                }
            }

            Rectangle {
                id: passBox
                width: 320; height: 52; radius: Number(config.passwordRadius)
                color: root.cSurface
                border.width: root.failed ? Number(config.failedBorder) : 1
                border.color: root.failed ? root.cUrgent : root.cFrame
                anchors.horizontalCenter: parent.horizontalCenter
                TextInput {
                    id: passInput
                    anchors.fill: parent
                    anchors.leftMargin: 16; anchors.rightMargin: 16
                    verticalAlignment: TextInput.AlignVCenter
                    color: config.password
                    font.family: root.mono
                    font.pixelSize: 15
                    echoMode: TextInput.Password
                    passwordCharacter: "•"
                    focus: true
                    selectByMouse: true
                    onTextChanged: root.failed = false
                    onAccepted: sddm.login(userInput.text, passInput.text, sessionBox.currentIndex)
                }
                Text {
                    anchors.centerIn: parent
                    visible: passInput.text.length === 0
                    text: "enter password"
                    color: root.cDim
                    font.family: root.mono
                    font.pixelSize: 13
                }
            }

            // Always laid out, so the card does not jump when it appears.
            Text {
                id: failText
                opacity: root.failed ? 1 : 0
                anchors.horizontalCenter: parent.horizontalCenter
                text: "authentication failed"
                color: root.cUrgent
                font.family: root.mono
                font.pixelSize: 13
                font.bold: Number(config.failedBold)
            }
        }
    }

    // --- session picker
    ComboBox {
        id: sessionBox
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.margins: 28
        width: 200
        model: sessionModel
        textRole: "name"
        currentIndex: sessionModel.lastIndex
        font.family: root.mono
        font.pixelSize: 12

        background: Rectangle {
            color: root.cSurface; radius: Number(config.inputRadius)
            border.width: 1; border.color: root.cSeam
        }
        contentItem: Text {
            leftPadding: 12
            verticalAlignment: Text.AlignVCenter
            text: sessionBox.displayText
            color: root.cDim
            font: sessionBox.font
        }
    }

    // --- power row
    Rectangle {
        anchors.fill: powerRow
        anchors.margins: -10
        visible: Number(config.powerPane)
        radius: Number(config.cardRadius)
        color: root.cardFill
        border.width: 1
        border.color: root.cardEdge
    }
    Row {
        id: powerRow
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 28
        spacing: 22

        Text {
            visible: sddm.canSuspend
            text: "⏾"          // fallback-safe glyph; nerd font shows it fine
            color: powerSuspend.containsMouse ? config.hover : config.power
            font.family: root.mono; font.pixelSize: 20
            MouseArea { id: powerSuspend; anchors.fill: parent; hoverEnabled: true; onClicked: sddm.suspend() }
        }
        Text {
            visible: sddm.canReboot
            text: "↻"
            color: powerReboot.containsMouse ? config.hover : config.power
            font.family: root.mono; font.pixelSize: 20
            MouseArea { id: powerReboot; anchors.fill: parent; hoverEnabled: true; onClicked: sddm.reboot() }
        }
        Text {
            visible: sddm.canPowerOff
            text: "⏻"
            color: powerOff.containsMouse ? root.cUrgent : config.power
            font.family: root.mono; font.pixelSize: 20
            MouseArea { id: powerOff; anchors.fill: parent; hoverEnabled: true; onClicked: sddm.powerOff() }
        }
    }

    // --- sddm signals
    Connections {
        target: sddm
        // Clear FIRST, then flag: clearing fires onTextChanged, which resets
        // the flag — in the other order the message is wiped the instant it
        // appears.
        function onLoginFailed() {
            passInput.text = ""
            root.failed = true
            passInput.forceActiveFocus()
        }
        function onLoginSucceeded() { }
    }

    Component.onCompleted: passInput.forceActiveFocus()
}
