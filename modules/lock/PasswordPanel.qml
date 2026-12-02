pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Wayland
import "../../config"
import "../../services"

// Password input for the lock screen. Holds focus while locked and forwards
// every keystroke to LockPam. A circular enter button appears when the buffer
// has content and submits directly.
Rectangle {
    id: root

    required property WlSessionLock lock
    required property LockPam pam
    property real centerScale: 1
    property int centerWidth: 520

    readonly property real _scale: Math.min(1, Math.max(0.8, root.centerScale))
    readonly property string _dots: "●".repeat(pam.buffer.length > 8 ? 8 : pam.buffer.length)
    readonly property bool _hasInput: pam.buffer.length > 0

    implicitWidth: Math.min(Math.round(460 * _scale), Math.round(centerWidth * 0.9))
    implicitHeight: Math.round(58 * _scale)
    radius: Math.round(29 * _scale)
    color: pam.active
        ? Theme.withAlpha(Theme.menuControl, 0.95)
        : Theme.withAlpha(Theme.menuCard, 0.6)
    border.width: 1
    border.color: root._hasInput || pam.active
        ? Theme.withAlpha(Theme.accent, 0.5)
        : Theme.menuCardBorder
    antialiasing: true

    focus: true
    onActiveFocusChanged: {
        if (!activeFocus && !pam.unlocking)
            forceActiveFocus()
    }

    Keys.onPressed: event => {
        if (pam.unlocking) return
        pam.handleKey(event)
        event.accepted = true
    }

    // ---- lock icon (left, in a soft chip) ----
    Rectangle {
        anchors.left: parent.left
        anchors.leftMargin: Math.round(6 * root._scale)
        anchors.verticalCenter: parent.verticalCenter
        width: Math.round(44 * root._scale)
        height: Math.round(44 * root._scale)
        radius: Math.round(22 * root._scale)
        color: root._hasInput || pam.active
            ? Theme.withAlpha(Theme.accent, 0.18)
            : Theme.withAlpha(Theme.menuControl, 0.8)

        Text {
            anchors.centerIn: parent
            text: "󰌾"
            color: root.pam.active ? Theme.accent : (root._hasInput ? Theme.withAlpha(Theme.accent, 0.85) : Theme.withAlpha(Theme.subtext, 0.65))
            font.family: Settings.font
            font.pixelSize: Math.round(20 * root._scale)
            renderType: Text.NativeRendering
        }
    }

    // ---- dots / placeholder ----
    Text {
        anchors.left: parent.left
        anchors.leftMargin: Math.round(62 * root._scale)
        anchors.right: parent.right
        anchors.rightMargin: Math.round(64 * root._scale)
        anchors.verticalCenter: parent.verticalCenter
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideMiddle
        text: root._dots.length > 0 ? root._dots : "Enter password"
        color: root._dots.length > 0
            ? Theme.text
            : Theme.withAlpha(Theme.subtext, 0.5)
        font.family: Settings.font
        font.pixelSize: Math.round(16 * root._scale)
        font.letterSpacing: root._dots.length > 0 ? 7 : 0
        renderType: Text.NativeRendering
    }

    // ---- enter / spinner button (right) ----
    Rectangle {
        id: _enter
        anchors.right: parent.right
        anchors.rightMargin: Math.round(6 * root._scale)
        anchors.verticalCenter: parent.verticalCenter
        width: Math.round(44 * root._scale)
        height: Math.round(44 * root._scale)
        radius: Math.round(22 * root._scale)
        color: root._hasInput || pam.active
            ? Theme.accent
            : Theme.withAlpha(Theme.menuControl, 0.8)
        Behavior on color { ColorAnimation { duration: Motion.color } }

        scale: (_press.containsPress && root._hasInput) ? 0.85 : 1
        Behavior on scale { NumberAnimation { duration: Motion.fast; easing.type: Easing.OutCubic } }

        Text {
            anchors.centerIn: parent
            visible: !root.pam.active
            text: "󰌨"
            color: root._hasInput ? "#0a0a0c" : Theme.withAlpha(Theme.subtext, 0.45)
            font.family: Settings.font
            font.pixelSize: Math.round(20 * root._scale)
            font.weight: Font.DemiBold
            renderType: Text.NativeRendering
        }

        // Spinner while authenticating
        Text {
            anchors.centerIn: parent
            visible: root.pam.active
            text: "󰞉"
            color: "#0a0a0c"
            font.family: Settings.font
            font.pixelSize: Math.round(20 * root._scale)
            font.weight: Font.DemiBold
            renderType: Text.NativeRendering

            SequentialAnimation on rotation {
                running: root.pam.active
                loops: Animation.Infinite
                NumberAnimation { from: 0; to: 360; duration: 1100; easing.type: Easing.Linear }
            }
        }

        TapHandler {
            id: _press
            enabled: root._hasInput && !root.pam.active
            onTapped: root.pam.passwd.start()
        }
    }
}