import QtQuick
import QtQuick.Layouts
import "../../config"
import "../../services"

// Live CPU / mem / disk / battery gauges, modeled on the menu's VitalsStrip.
Item {
    id: root

    required property real screenHeight

    readonly property real _pad: 16
    readonly property real _scale: Math.max(0.78, Math.min(1.15, root.screenHeight / 1440))
    readonly property real _gaugeH: Math.round(58 * root._scale)
    readonly property real _gaugeGap: Math.round(10 * root._scale)

    readonly property real _visibleCount: Battery.available ? 4 : 3
    readonly property real _rows: Math.ceil(_visibleCount / 2)
    readonly property real _gridH: Math.round(_rows * _gaugeH + (_rows - 1) * _gaugeGap)

    implicitHeight: Math.round(_gridH + 2 * root._pad)

    Rectangle {
        id: _card
        anchors.fill: parent
        radius: 16
        color: Theme.mix(Theme.background, Theme.accent, 0.10)
        border.width: 1
        border.color: Theme.menuCardBorder
        antialiasing: true

        component Gauge: Item {
            property string glyph: ""
            property string label: ""
            property string value: ""
            property real progress: 0
            property color tint: Theme.menuTextMuted

            readonly property real _p: Math.max(0, Math.min(1, progress))

            Layout.fillHeight: true

            // glyph chip
            Rectangle {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: -6
                width: Math.round(34 * root._scale)
                height: Math.round(34 * root._scale)
                radius: Math.round(10 * root._scale)
                color: Theme.withAlpha(Theme.menuControl, 0.75)

                Text {
                    anchors.centerIn: parent
                    text: glyph
                    color: Theme.withAlpha(Theme.menuTextMuted, 0.85)
                    font.family: Settings.font
                    font.pixelSize: Math.round(16 * root._scale)
                    renderType: Text.NativeRendering
                }
            }

            Text {
                id: _value
                anchors.right: parent.right
                anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: -7
                text: value
                color: Theme.withAlpha(Theme.text, 0.9)
                font.family: Settings.font
                font.pixelSize: Math.round((Settings.fontSize + 1) * root._scale)
                font.weight: Font.DemiBold
                font.hintingPreference: Font.PreferFullHinting
                renderType: Text.NativeRendering
            }

            Text {
                anchors.left: parent.left
                anchors.leftMargin: Math.round(46 * root._scale)
                anchors.right: _value.left
                anchors.rightMargin: 6
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: -7
                text: label
                color: Theme.withAlpha(Theme.menuTextMuted, 0.85)
                font.family: Settings.font
                font.pixelSize: Math.max(10, Math.round(Settings.fontSize * root._scale))
                font.weight: Font.Medium
                elide: Text.ElideRight
                renderType: Text.NativeRendering
            }

            Rectangle {
                anchors.left: parent.left;   anchors.leftMargin: 10
                anchors.right: parent.right; anchors.rightMargin: 10
                anchors.bottom: parent.bottom; anchors.bottomMargin: 4
                height: 3
                radius: 1.5
                color: Theme.menuTrack

                Rectangle {
                    width: _p <= 0 ? 0 : Math.max(parent.height, Math.round(parent.width * _p))
                    height: parent.height
                    radius: parent.radius
                    color: tint
                }
            }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: root._pad
            spacing: root._gaugeGap

            RowLayout {
                Layout.preferredHeight: root._gaugeH
                Layout.fillHeight: true
                spacing: root._gaugeGap

                Gauge {
                    Layout.fillWidth: true
                    glyph: "󰔏"
                    label: "CPU"
                    value: Math.round(SysInfo.cpuPct * 100) + "%" + (CpuTemp.available ? "  " + Math.round(CpuTemp.temp) + "°" : "")
                    progress: SysInfo.cpuPct
                    tint: CpuTemp.critical ? Theme.error : (CpuTemp.hot ? Theme.warning : Theme.menuTextMuted)
                }

                Gauge {
                    Layout.fillWidth: true
                    glyph: "󰘚"
                    label: "Mem"
                    value: SysInfo.memTotalKb > 0 ? Math.round(SysInfo.memPct * 100) + "%" : "—"
                    progress: SysInfo.memPct
                    tint: Theme.menuTextMuted
                }
            }

            RowLayout {
                Layout.preferredHeight: root._gaugeH
                Layout.fillHeight: true
                spacing: root._gaugeGap

                Gauge {
                    Layout.fillWidth: true
                    glyph: "󰋊"
                    label: "Disk"
                    value: SysInfo.diskPct > 0 ? Math.round(SysInfo.diskPct * 100) + "%" : "—"
                    progress: SysInfo.diskPct
                    tint: SysInfo.diskPct > 0.9 ? Theme.error : (SysInfo.diskPct > 0.75 ? Theme.warning : Theme.menuTextMuted)
                }

                Gauge {
                    Layout.fillWidth: true
                    visible: Battery.available
                    glyph: Battery.icon
                    label: "Batt"
                    value: Battery.available ? Battery.label : "—"
                    progress: Battery.available ? Math.min(Battery.pct / 100, 1.0) : 0
                    tint: Battery.critical ? Theme.error : (Battery.low ? Theme.warning : Theme.menuTextMuted)
                }
            }
        }
    }
}