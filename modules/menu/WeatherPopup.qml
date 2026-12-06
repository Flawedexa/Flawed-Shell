pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland._WlrLayerShell
import Quickshell.Hyprland
import "../../config"
import "../../services"
import "../common"

// Compact forecast card anchored under the bar weather pill. Shows current
// conditions plus the next few hours; render-only, built on demand by the
// shell's PopupLoader and dismissed by Escape or an outside tap.
PanelWindow {
    id: win

    required property ShellScreen targetScreen

    readonly property HyprlandMonitor _monitor: Hyprland.monitorFor(win.screen)

    Connections {
        target: win._monitor
        function onActiveWorkspaceChanged() { if (WeatherState.open) WeatherState.close() }
    }

    screen:        targetScreen
    color:         "transparent"
    exclusiveZone: -1
    WlrLayershell.namespace: "flawed-weatherpopup"
    WlrLayershell.keyboardFocus: WeatherState.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    visible: WeatherState.open || card.opacity > 0.001

    anchors { top: true; left: true; right: true; bottom: true }

    Shortcut { sequence: "Escape"; context: Qt.ApplicationShortcut; enabled: WeatherState.open; onActivated: WeatherState.close() }

    Connections {
        target: MenuState
        function onOpenChanged() { if (MenuState.open && WeatherState.open) WeatherState.close() }
    }

    Item { id: _fillArea; anchors.fill: parent }
    mask: Region { item: WeatherState.open ? _fillArea : null }

    TapHandler {
        id: _dismiss
        enabled: WeatherState.open && card.scaleAmt > 0.95
        onTapped: {
            const p = _dismiss.point.position
            if (p.x < card.x || p.x > card.x + card.width ||
                p.y < card.y || p.y > card.y + card.height)
                WeatherState.close()
        }
    }

    Loader {
        active: WeatherState.open && ShellSettings.barFloating && ShellSettings.barShadow
        anchors.fill: card
        opacity: card.opacity
        z: -1
        sourceComponent: FloatingShadow {
            radius: card.radius
            atBottom: card.barBottom
        }
    }

    FloatingPopupCard {
        id: card
        win: win
        open: WeatherState.open
        anchorX: WeatherState.anchorX
        barBottom: ShellSettings.barPosition === "bottom"

        readonly property int _pad:   14
        readonly property int _hourW: 44

        width:  300
        height: _col.implicitHeight + card._pad * 2
        activeFocusOnTab: true
        Accessible.role: Accessible.Pane
        Accessible.name: "Weather forecast"

        function hourLabel(hour): string {
            const s = String(hour)
            const pad = s.length === 3 ? "0" + s : s
            let h = parseInt(pad.slice(0, -2)) || 0
            if (ShellSettings.clock12h) {
                const suffix = h >= 12 ? "PM" : "AM"
                h = h % 12 || 12
                return h + " " + suffix
            }
            return (h < 10 ? "0" : "") + h + ":00"
        }

        // wttr.in returns the whole day starting at 00:00; show the next slots
        // instead of stale early-morning hours. Re-evaluated whenever the popup
        // opens so it follows the real time without a running timer.
        readonly property int _nowHour: {
            WeatherState.open
            return new Date().getHours()
        }
        function _hourStart(): int {
            const arr = Weather.hourlyForecast
            for (let i = 0; i < arr.length; i++) {
                const h = parseInt(String(arr[i].time).slice(0, -2)) || 0
                if (h >= card._nowHour) return i
            }
            return 0
        }
        readonly property int _hourCount: Math.max(0,
            Math.min(5, Weather.hourlyForecast.length - card._hourStart()))

        Column {
            id: _col
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.leftMargin: card._pad
            anchors.rightMargin: card._pad
            anchors.topMargin: card._pad
            spacing: 12

            // ── Location + description ──────────────────────────────
            Column {
                width: parent.width
                spacing: 2

                Text {
                    width: parent.width
                    text: Weather.city.length > 0
                        ? Weather.city + (Weather.region.length > 0 ? ", " + Weather.region : "")
                        : "Weather"
                    color: Theme.withAlpha(Theme.menuTextFaint, 0.9)
                    font.family: Settings.font
                    font.pixelSize: Settings.fontSize - 2
                    font.weight: Font.Medium
                    font.letterSpacing: 1.2
                    elide: Text.ElideRight
                    renderType: Text.NativeRendering
                }

                Text {
                    width: parent.width
                    text: Weather.description.length > 0 ? Weather.description.trim() : "—"
                    color: Theme.withAlpha(Theme.subtext, 0.85)
                    font.family: Settings.font
                    font.pixelSize: Settings.fontSize
                    elide: Text.ElideRight
                    renderType: Text.NativeRendering
                }
            }

            // ── Current conditions ──────────────────────────────────
            Item {
                width: parent.width
                height: 46

                Row {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 12

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Weather.weatherCode >= 0 ? Weather.glyphFor(Weather.weatherCode) : "󰖐"
                        color: Theme.mix(Theme.text, Theme.accent, 0.35)
                        font.family: Settings.font
                        font.pixelSize: 34
                        renderType: Text.NativeRendering
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 0

                        Text {
                            text: Weather.ready ? Weather.formatTemp(Weather.tempC) : "--°"
                            color: Theme.text
                            font.family: Settings.font
                            font.pixelSize: 30
                            font.weight: Font.Light
                            renderType: Text.NativeRendering
                        }

                        Text {
                            text: Weather.ready ? "Feels " + Weather.formatTemp(Weather.feelsC) : ""
                            color: Theme.withAlpha(Theme.subtext, 0.7)
                            font.family: Settings.font
                            font.pixelSize: Settings.fontSize - 2
                            renderType: Text.NativeRendering
                        }
                    }
                }

                Column {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2

                    Text {
                        anchors.right: parent.right
                        text: "H " + (Weather.forecast.length > 0 ? Weather.formatTemp(Weather.forecast[0].maxC) : "--")
                        color: Theme.withAlpha(Theme.text, 0.75)
                        font.family: Settings.font
                        font.pixelSize: Settings.fontSize - 1
                        renderType: Text.NativeRendering
                    }
                    Text {
                        anchors.right: parent.right
                        text: "L " + (Weather.forecast.length > 0 ? Weather.formatTemp(Weather.forecast[0].minC) : "--")
                        color: Theme.withAlpha(Theme.subtext, 0.7)
                        font.family: Settings.font
                        font.pixelSize: Settings.fontSize - 1
                        renderType: Text.NativeRendering
                    }
                }
            }

            // ── Details ─────────────────────────────────────────────
            Row {
                width: parent.width
                spacing: 16

                Text {
                    text: "󰖎 " + (Weather.humidity.length > 0 ? Weather.humidity + "%" : "—")
                    color: Theme.withAlpha(Theme.subtext, 0.8)
                    font.family: Settings.font
                    font.pixelSize: Settings.fontSize - 1
                    renderType: Text.NativeRendering
                }
                Text {
                    text: "󰖝 " + (Weather.windKmh.length > 0 ? Weather.windKmh + " km/h" : "—")
                    color: Theme.withAlpha(Theme.subtext, 0.8)
                    font.family: Settings.font
                    font.pixelSize: Settings.fontSize - 1
                    renderType: Text.NativeRendering
                }
            }

            // ── Hourly strip ────────────────────────────────────────
            Rectangle {
                width: parent.width
                height: Math.max(0, _hourRow.implicitHeight + 16)
                radius: Theme.radiusControl
                antialiasing: true
                color: Theme.menuCard
                border.width: 1
                border.color: Theme.menuCardBorder
                visible: card._hourCount > 0

                Row {
                    id: _hourRow
                    anchors.centerIn: parent
                    spacing: 6

                    Repeater {
                        model: card._hourCount

                        delegate: Column {
                            required property int index
                            readonly property var cond: Weather.hourlyForecast[card._hourStart() + index] ?? null
                            width: card._hourW
                            spacing: 2

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: cond ? card.hourLabel(cond.time) : ""
                                color: Theme.withAlpha(Theme.subtext, 0.6)
                                font.family: Settings.font
                                font.pixelSize: Settings.fontSize - 3
                                renderType: Text.NativeRendering
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: cond && cond.code >= 0 ? Weather.glyphFor(cond.code) : "󰖐"
                                color: Theme.mix(Theme.text, Theme.accent, 0.25)
                                font.family: Settings.font
                                font.pixelSize: Settings.fontSize + 3
                                renderType: Text.NativeRendering
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: cond ? Weather.formatTemp(cond.tempC) : "–"
                                color: Theme.text
                                font.family: Settings.font
                                font.pixelSize: Settings.fontSize - 1
                                renderType: Text.NativeRendering
                            }
                        }
                    }
                }
            }

            Text {
                width: parent.width
                visible: !Weather.ready || Weather.failed
                text: Weather.failed ? "Weather unavailable" : "Loading weather…"
                color: Theme.withAlpha(Theme.subtext, 0.6)
                font.family: Settings.font
                font.pixelSize: Settings.fontSize - 2
                horizontalAlignment: Text.AlignHCenter
                renderType: Text.NativeRendering
            }
        }
    }
}
