import QtQuick
import QtQuick.Layouts
import Quickshell.Wayland
import "../../config"
import "../../services"

// Lock screen body: three columns (weather+media | hero | resources+notifs).
// Mirrors caelestia's Content.qml: RowLayout spacing = 2*large(20) = 40,
// column spacing = medium(12). Sizes to its natural height and is centered
// vertically in the card, so the columns never run past the hero column.
RowLayout {
    id: root

    required property WlSessionLock lock
    required property LockPam pam
    required property real screenHeight

    spacing: 40

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 12

        WeatherPanel {
            Layout.fillWidth: true
            screenHeight: root.screenHeight
        }

        MediaPanel {
            Layout.fillWidth: true
            screenHeight: root.screenHeight
        }
    }

    Center {
        lock: root.lock
        pam: root.pam
        screenHeight: root.screenHeight
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 12

        ResourcesPanel {
            Layout.fillWidth: true
            screenHeight: root.screenHeight
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: Math.round(320 * Math.max(0.78, Math.min(1.15, root.screenHeight / 1440)))
            radius: 16
            color: Theme.mix(Theme.background, Theme.accent, 0.10)
            border.width: 1
            border.color: Theme.menuCardBorder
            antialiasing: true

            NotifDock {
                anchors.fill: parent
                screenHeight: root.screenHeight
            }
        }
    }
}