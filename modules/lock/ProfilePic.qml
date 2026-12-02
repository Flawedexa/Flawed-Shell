import QtQuick
import Quickshell
import "../../config"
import "../../services"

// User avatar for the lock screen: a rounded-square photo that fills the whole
// shape edge-to-edge (like caelestia's ClamShell + masked CachingImage). The
// user's name sits beneath on a soft accent-tinted chip so the pair reads as
// one unit rather than a floating photo.
Item {
    id: root

    property int centerWidth: 520

    readonly property real _scale: Math.min(1, (centerWidth / 520) * 1.0)

    readonly property string _avatarPath: ShellSettings.avatarPath && ShellSettings.avatarPath.length > 0
        ? "file://" + ShellSettings.avatarPath
        : ((Quickshell.env("HOME") ?? "").length > 0 ? "file://" + (Quickshell.env("HOME") ?? "") + "/.face" : "")

    readonly property string _userName: ShellSettings.userName.length > 0 ? ShellSettings.userName : Quickshell.env("USER") ?? "user"

    readonly property real _size: Math.round(150 * root._scale)
    readonly property real _radius: Math.round(30 * root._scale)

    implicitWidth: Math.max(_size, _nameChip.implicitWidth)
    implicitHeight: Math.round(_size + 46 * root._scale)

    Rectangle {
        id: _card
        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        width: root._size
        height: root._size
        radius: root._radius
        color: Theme.menuControl
        border.width: 2
        border.color: Theme.withAlpha(Theme.accent, 0.35)
        antialiasing: true
        clip: true

        Image {
            id: _avatarImg
            anchors.fill: parent
            source: root._avatarPath
            sourceSize.width: 300; sourceSize.height: 300
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: true
            visible: status === Image.Ready
        }

        Text {
            visible: _avatarImg.status !== Image.Ready
            anchors.centerIn: parent
            text: "󰡕"
            color: Theme.withAlpha(Theme.subtext, 0.75)
            font.family: Settings.font
            font.pixelSize: Math.round(64 * root._scale)
            renderType: Text.NativeRendering
        }
    }

    // name chip — soft accent pill anchored to the photo
    Rectangle {
        id: _nameChip
        anchors.top: _card.bottom
        anchors.topMargin: Math.round(12 * root._scale)
        anchors.horizontalCenter: parent.horizontalCenter
        implicitWidth: _name.implicitWidth + Math.round(24 * root._scale)
        implicitHeight: _name.implicitHeight + Math.round(12 * root._scale)
        radius: Math.round((_name.implicitHeight + 12 * root._scale) / 2)
        color: Theme.withAlpha(Theme.accent, 0.10)
        border.width: 1
        border.color: Theme.withAlpha(Theme.accent, 0.18)
        antialiasing: true

        Text {
            id: _name
            anchors.centerIn: parent
            text: root._userName
            color: Theme.withAlpha(Theme.text, 0.95)
            font.family: Settings.font
            font.pixelSize: Math.round(16 * root._scale)
            font.weight: Font.DemiBold
            renderType: Text.NativeRendering
        }
    }
}