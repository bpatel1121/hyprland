// The dark login screen (SDDM greeter), shared by: cyberpunk, glacier, gruvbox, harbor,
// mercury, verdigris, vesper.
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
    readonly property color cDormant: config.dormant
    readonly property color cSurface: config.surface
    readonly property color cSeam:    config.hairline
    readonly property string mono:    "JetBrainsMono Nerd Font"

    // Centre of the whole stack.
    readonly property real stackX: root.width * Number(config.stackX)
    readonly property real stackY: root.height * Number(config.stackY)

    // --- wallpaper
    Image {
        anchors.fill: parent
        source: config.background
        fillMode: Image.PreserveAspectCrop
    }
    Rectangle { anchors.fill: parent; color: root.cGround; opacity: Number(config.scrimOpacity) }

    // --- clock
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.horizontalCenterOffset: root.stackX
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: -140 + root.stackY
        spacing: 8

        Text {
            id: clockText
            anchors.horizontalCenter: parent.horizontalCenter
            color: config.clock
            font.family: root.mono
            font.pixelSize: 96
            font.bold: true
            style: Number(config.glow) ? Text.Raised : Text.Normal
            styleColor: Qt.rgba(root.cFrame.r, root.cFrame.g, root.cFrame.b, 128 / 255)
            text: Qt.formatTime(new Date(), "HH:mm")
        }
        Text {
            id: dateText
            anchors.horizontalCenter: parent.horizontalCenter
            color: root.cDormant
            font.family: root.mono
            font.pixelSize: 16
            // Ground outline for type that crosses bright, unblurred picture.
            style: Number(config.dateOutline) ? Text.Outline : Text.Normal
            styleColor: root.cGround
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

    // --- login panel
    Column {
        id: panel
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.horizontalCenterOffset: root.stackX
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: 60 + root.stackY
        spacing: 10

        Rectangle {
            width: 320; height: 34; radius: Number(config.inputRadius)
            color: root.cSurface
            border.width: 1
            border.color: userInput.activeFocus ? root.cFrame : root.cSeam
            anchors.horizontalCenter: parent.horizontalCenter
            TextInput {
                id: userInput
                anchors.fill: parent
                anchors.leftMargin: 14; anchors.rightMargin: 14
                verticalAlignment: TextInput.AlignVCenter
                color: root.cDormant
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
            border.width: 2
            border.color: failText.visible ? root.cUrgent : root.cFrame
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
                onTextChanged: failText.visible = false
                onAccepted: sddm.login(userInput.text, passInput.text, sessionBox.currentIndex)
            }
            Text {
                anchors.centerIn: parent
                visible: passInput.text.length === 0
                text: "enter password"
                color: root.cDormant
                font.family: root.mono
                font.pixelSize: 13
                opacity: 0.7
            }
        }

        Text {
            id: failText
            visible: false
            anchors.horizontalCenter: parent.horizontalCenter
            text: "authentication failed"
            color: root.cUrgent
            font.family: root.mono
            font.pixelSize: 13
            style: Number(config.failOutline) ? Text.Outline : Text.Normal
            styleColor: root.cGround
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
            color: root.cDormant
            font: sessionBox.font
        }
    }

    // --- power row
    Rectangle {
        anchors.fill: powerRow
        anchors.margins: -10
        visible: Number(config.powerPane)
        radius: 12
        color: root.cSurface
        opacity: 0.85
        border.width: 1
        border.color: root.cSeam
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
            color: powerSuspend.containsMouse ? config.hover : root.cDormant
            font.family: root.mono; font.pixelSize: 20
            MouseArea { id: powerSuspend; anchors.fill: parent; hoverEnabled: true; onClicked: sddm.suspend() }
        }
        Text {
            visible: sddm.canReboot
            text: "↻"
            color: powerReboot.containsMouse ? config.hover : root.cDormant
            font.family: root.mono; font.pixelSize: 20
            MouseArea { id: powerReboot; anchors.fill: parent; hoverEnabled: true; onClicked: sddm.reboot() }
        }
        Text {
            visible: sddm.canPowerOff
            text: "⏻"
            color: powerOff.containsMouse ? root.cUrgent : root.cDormant
            font.family: root.mono; font.pixelSize: 20
            MouseArea { id: powerOff; anchors.fill: parent; hoverEnabled: true; onClicked: sddm.powerOff() }
        }
    }

    // --- sddm signals
    Connections {
        target: sddm
        // Clear FIRST, then show: clearing fires onTextChanged, which hides
        // the message — in the other order it is wiped the instant it appears.
        function onLoginFailed() {
            passInput.text = ""
            failText.visible = true
            passInput.forceActiveFocus()
        }
        function onLoginSucceeded() { }
    }

    Component.onCompleted: passInput.forceActiveFocus()
}
