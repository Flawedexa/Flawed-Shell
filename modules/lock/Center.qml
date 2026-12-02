import QtQuick
import QtQuick.Layouts
import Quickshell.Wayland
import "../../config"
import "../../services"

// Hero column: clock, date, profile, password, state message.
// Mirrors caelestia's Center.qml: fixed centerWidth (600), spacing
// largeIncreased(20), generous vertical margins around the profile pic.
ColumnLayout {
    id: root

    required property WlSessionLock lock
    required property LockPam pam
    required property real screenHeight

    readonly property real centerScale: Math.min(1, root.screenHeight / 1440) * 0.92
    readonly property int centerWidth: Math.round(600 * centerScale)

    Layout.preferredWidth: centerWidth
    Layout.fillWidth: false
    Layout.fillHeight: false

    spacing: 20

    CenterClock {
        Layout.alignment: Qt.AlignHCenter
        Layout.topMargin: 16
        centerScale: root.centerScale
    }

    Text {
        Layout.alignment: Qt.AlignHCenter
        text: DateTime.cachedLongDate.toUpperCase()
        color: Theme.withAlpha(Theme.subtext, 0.9)
        font.family: Settings.font
        font.pixelSize: Math.round(21 * centerScale)
        font.weight: Font.DemiBold
        font.letterSpacing: 3
        renderType: Text.NativeRendering
    }

    ProfilePic {
        Layout.alignment: Qt.AlignHCenter
        Layout.topMargin: Math.round(32 * centerScale)
        Layout.bottomMargin: Math.round(20 * centerScale)
        centerWidth: root.centerWidth
    }

    PasswordPanel {
        Layout.alignment: Qt.AlignHCenter
        Layout.fillWidth: false
        centerScale: Math.max(0.8, root.centerScale)
        centerWidth: root.centerWidth
        lock: root.lock
        pam: root.pam
    }

    StateMessage {
        Layout.fillWidth: true
        pam: root.pam
    }
}