pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import "../../config"
import "../../services"

// Notification source list for the lock screen. Privacy-first: shows only the
// apps that have unread notifications (icon + name + count), never the message
// body, since anyone glancing at a locked screen must not read your content.
// Background-free: the enclosing card in Content.qml draws the surface.
Item {
    id: root

    required property real screenHeight

    readonly property real _pad: 14
    readonly property real _scale: Math.max(0.78, Math.min(1.15, root.screenHeight / 1440))

    // Unique app names, preserving first-seen order.
    readonly property var apps: {
        const seen = []
        const out = []
        const list = Notifications.list || []
        for (let i = 0; i < list.length; i++) {
            const n = list[i] && list[i].notification
            if (!n) continue
            const name = n.appName || "Unknown"
            if (seen.indexOf(name) < 0) seen.push(name)
            if (out.indexOf(name) < 0) out.push(name)
        }
        return out
    }

    function appCount(name): int {
        let c = 0
        const list = Notifications.list || []
        for (let i = 0; i < list.length; i++) {
            const n = list[i] && list[i].notification
            if (n && (n.appName || "Unknown") === name) c++
        }
        return c
    }

    function appIcon(name): string {
        const list = Notifications.list || []
        for (let i = 0; i < list.length; i++) {
            const n = list[i] && list[i].notification
            if (!n || (n.appName || "Unknown") !== name) continue
            const ai = String(n.appIcon || "")
            if (ai.length > 0) {
                if (ai.startsWith("/") || ai.startsWith("file://")) return ai
                const p = Quickshell.iconPath(ai, true)
                if (p.length > 0) return p
            }
            return ""
        }
        return ""
    }

    function appCritical(name): bool {
        const list = Notifications.list || []
        for (let i = 0; i < list.length; i++) {
            const n = list[i] && list[i].notification
            if (n && (n.appName || "Unknown") === name && n.urgency === NotificationUrgency.Critical)
                return true
        }
        return false
    }

    // empty state — centered in the whole dock, header hidden
    Column {
        visible: root.apps.length === 0
        anchors.centerIn: parent
        spacing: Math.round(6 * root._scale)

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "󰂛"
            color: Theme.withAlpha(Theme.subtext, 0.30)
            font.family: Settings.font
            font.pixelSize: Math.round(28 * root._scale)
            renderType: Text.NativeRendering
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "No notifications"
            color: Theme.withAlpha(Theme.subtext, 0.45)
            font.family: Settings.font
            font.pixelSize: Math.round(12 * root._scale)
            font.weight: Font.Medium
            renderType: Text.NativeRendering
        }
    }

    Column {
        anchors.fill: parent
        anchors.margins: root._pad
        spacing: Math.round(8 * root._scale)

        Text {
            width: parent.width
            visible: root.apps.length > 0
            text: "Notifications (" + Notifications.activeCount + ")"
            color: Theme.withAlpha(Theme.menuTextFaint, 0.9)
            font.family: Settings.font
            font.pixelSize: Math.round(13 * root._scale)
            font.weight: Font.Medium
            font.capitalization: Font.AllUppercase
            font.letterSpacing: 1.2
            elide: Text.ElideRight
            renderType: Text.NativeRendering
        }

        ListView {
            id: _list
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.topMargin: root.apps.length > 0 ? 22 : 0
            height: root.apps.length > 0 ? parent.height - 22 : 0
            clip: true
            model: root.apps
            currentIndex: -1
            spacing: Math.round(6 * root._scale)
            boundsBehavior: Flickable.StopAtBounds

                delegate: Item {
                    required property int index
                    required property string modelData

                    readonly property string name: modelData
                    readonly property string icon: root.appIcon(name)
                    readonly property bool critical: root.appCritical(name)
                    readonly property int count: root.appCount(name)

                    width: _list.width
                    height: Math.round(44 * root._scale)

                    // App icon chip
                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.topMargin: Math.round(2 * root._scale)
                        width: Math.round(32 * root._scale)
                        height: Math.round(32 * root._scale)
                        radius: Math.round(8 * root._scale)
                        color: Theme.withAlpha(Theme.menuControl, 0.75)
                        clip: true

                        Image {
                            visible: icon.length > 0
                            anchors.fill: parent
                            anchors.margins: Math.round(5 * root._scale)
                            source: icon
                            sourceSize.width: 64; sourceSize.height: 64
                            asynchronous: true
                        }

                        Text {
                            visible: icon.length === 0
                            anchors.centerIn: parent
                            text: "󰀁"
                            color: critical ? Theme.error : Theme.withAlpha(Theme.menuTextMuted, 0.8)
                            font.family: Settings.font
                            font.pixelSize: Math.round(15 * root._scale)
                            renderType: Text.NativeRendering
                        }
                    }

                    // App name
                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: Math.round(42 * root._scale)
                        anchors.right: parent.right
                        anchors.rightMargin: Math.round(28 * root._scale)
                        anchors.verticalCenter: parent.verticalCenter
                        text: name
                        textFormat: Text.PlainText
                        color: critical ? Theme.error : Theme.text
                        font.family: Settings.font
                        font.pixelSize: Math.round(14 * root._scale)
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                        renderType: Text.NativeRendering
                    }

                    // Count badge
                    Rectangle {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.max(20 * root._scale, _count.implicitWidth + Math.round(10 * root._scale))
                        height: Math.round(18 * root._scale)
                        radius: Math.round(9 * root._scale)
                        color: Theme.withAlpha(Theme.accent, 0.16)
                        border.width: 1
                        border.color: Theme.withAlpha(Theme.accent, 0.28)

                        Text {
                            id: _count
                            anchors.centerIn: parent
                            text: count > 99 ? "99+" : count
                            color: Theme.withAlpha(Theme.accent, 0.95)
                            font.family: Settings.font
                            font.pixelSize: Math.round(11 * root._scale)
                            font.weight: Font.DemiBold
                            renderType: Text.NativeRendering
                        }
                    }
                }
            }
        }
}