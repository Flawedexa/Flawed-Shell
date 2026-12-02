pragma ComponentBehavior: Bound

import QtQuick
import "../../config"
import "../../services"

// Auth state message below the password field. Shows error/lock messages with
// a soft shake+flash; auto-hides when cleared by LockPam.
Item {
    id: root

    required property LockPam pam

    readonly property string msg: root.pam.lockMessage.length > 0
        ? root.pam.lockMessage
        : root.pam.message

    implicitHeight: _label.implicitHeight + (root.msg.length > 0 ? Math.round(14 * root._scale) : 0)

    readonly property real _scale: Math.min(1, (parent ? parent.height : 1080) / 1080)

    Text {
        id: _label
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(root.parent ? root.parent.width : 400, 420)
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        lineHeight: 1.25
        text: root.msg
        color: root.pam.state === LockPam.AuthState.Error
            ? Theme.error
            : (root.pam.state === LockPam.AuthState.MaxTries
                ? Theme.error
                : Theme.withAlpha(Theme.subtext, 0.9))
        font.family: Settings.font
        font.pixelSize: Math.round(14 * root._scale)
        font.weight: Font.Medium
        renderType: Text.NativeRendering

        opacity: root.msg.length > 0 ? 1 : 0
        scale: root.msg.length > 0 ? 1 : 0.85

        Behavior on opacity { NumberAnimation { duration: Motion.fast } }
        Behavior on scale { NumberAnimation { duration: Motion.fast } }

        // Shake on new error
        SequentialAnimation {
            id: _shake
            running: false
            loops: 2
            NumberAnimation { target: _label; property: "x"; to: -6; duration: Motion.fast; easing.type: Easing.InOutQuad }
            NumberAnimation { target: _label; property: "x"; to: 6;  duration: Motion.fast; easing.type: Easing.InOutQuad }
            NumberAnimation { target: _label; property: "x"; to: 0;  duration: Motion.fast; easing.type: Easing.InOutQuad }
        }
    }

    Connections {
        target: root.pam
        function onFlashMsg() { _shake.restart() }
    }
}