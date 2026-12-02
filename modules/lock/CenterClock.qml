import QtQuick
import "../../config"
import "../../services"

// Hero clock: large two-tone time (hour in text, minute in accent) with an
// AM/PM chip. Mirrors caelestia's Clock.qml: hours in primary, minutes in
// secondary, AM/PM in a pill.
Item {
    id: root

    property real centerScale: 1

    readonly property real _fs: Math.round(190 * root.centerScale)

    implicitWidth: _hourM.width + _minM.width + Math.round(8 * root.centerScale)
    implicitHeight: Math.max(_hourM.height, _minM.height)

    TextMetrics {
        id: _hourM
        font.family: Settings.font
        font.pixelSize: root._fs
        font.weight: Font.ExtraBold
        font.hintingPreference: Font.PreferFullHinting
        text: DateTime.cachedHour
    }

    TextMetrics {
        id: _minM
        font.family: Settings.font
        font.pixelSize: root._fs
        font.weight: Font.ExtraBold
        font.hintingPreference: Font.PreferFullHinting
        text: DateTime.cachedMinute
    }

    Text {
        text: DateTime.cachedHour
        color: Theme.text
        font: _hourM.font
        horizontalAlignment: Text.AlignRight
        renderType: Text.NativeRendering
    }

    Text {
        x: _hourM.width + Math.round(8 * root.centerScale)
        text: DateTime.cachedMinute
        color: Theme.withAlpha(Theme.accent, 0.9)
        font: _minM.font
        horizontalAlignment: Text.AlignRight
        renderType: Text.NativeRendering
    }

    // AM/PM chip
    Rectangle {
        visible: DateTime.cachedAmPm.length > 0
        anchors.left: parent.left
        anchors.leftMargin: _hourM.width + Math.round(8 * root.centerScale)
        anchors.top: parent.top
        anchors.topMargin: Math.round(18 * root.centerScale)
        width: _ampm.width + Math.round(18 * root.centerScale)
        height: _ampm.height + Math.round(10 * root.centerScale)
        radius: Math.round((_ampm.height + 10 * root.centerScale) / 2)
        color: Theme.withAlpha(Theme.accent, 0.16)
        border.width: 1
        border.color: Theme.withAlpha(Theme.accent, 0.3)
        antialiasing: true

        Text {
            id: _ampm
            anchors.centerIn: parent
            text: DateTime.cachedAmPm
            color: Theme.withAlpha(Theme.accent, 0.95)
            font.family: Settings.font
            font.pixelSize: Math.round(26 * root.centerScale)
            font.weight: Font.DemiBold
            font.letterSpacing: 2
            renderType: Text.NativeRendering
        }
    }
}