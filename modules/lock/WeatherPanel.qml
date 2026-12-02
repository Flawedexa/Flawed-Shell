import QtQuick
import QtQuick.Layouts
import "../../config"
import "../../services"

// Current conditions + hourly forecast, mirroring caelestia's WeatherInfo:
// brief info centered on top (description, big temp + glyph, feels-like,
// high/low), then an "Hourly forecast" sub-card with the next hours.
Item {
    id: root

    required property real screenHeight

    readonly property bool showForecast: root.screenHeight >= 975
    readonly property bool showDetails: root.screenHeight >= 550

    readonly property real _pad: 14
    readonly property real _scale: Math.max(0.78, Math.min(1.15, root.screenHeight / 1440))

    readonly property int _forecastItemW: 51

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

    function hourTemp(hour): string {
        const c = parseFloat(hour && hour.tempC)
        return isNaN(c) ? "–" : Math.round(c) + "°"
    }

    implicitHeight: Math.round(_col.implicitHeight + 2 * root._pad)

    Rectangle {
        id: _card
        anchors.fill: parent
        radius: 16
        color: Theme.mix(Theme.background, Theme.accent, 0.10)
        border.width: 1
        border.color: Theme.menuCardBorder
        antialiasing: true
        clip: true

        Column {
            id: _col
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.topMargin: root._pad
            spacing: Math.round(10 * root._scale)

            // ---- location ----
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Weather.city.length > 0 ? Weather.city.toUpperCase() : "WEATHER"
                color: Theme.withAlpha(Theme.menuTextFaint, 0.9)
                font.family: Settings.font
                font.pixelSize: Math.round(11 * root._scale)
                font.weight: Font.Medium
                font.letterSpacing: 1.5
                elide: Text.ElideRight
                renderType: Text.NativeRendering
            }

            // ---- big temp + glyph ----
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Math.round(10 * root._scale)

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Weather.ready ? Weather.formatTemp(Weather.tempC) : "--°"
                    color: Theme.text
                    font.family: Settings.font
                    font.pixelSize: Math.round(34 * root._scale)
                    font.weight: Font.DemiBold
                    font.hintingPreference: Font.PreferFullHinting
                    renderType: Text.NativeRendering
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Weather.ready && Weather.weatherCode >= 0 ? Weather.glyphFor(Weather.weatherCode) : "󰖐"
                    color: Theme.accent
                    font.family: Settings.font
                    font.pixelSize: Math.round(28 * root._scale)
                    renderType: Text.NativeRendering
                }
            }

            // ---- description ----
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Weather.ready && Weather.description.length > 0 ? Weather.description : "—"
                color: Theme.withAlpha(Theme.subtext, 0.8)
                font.family: Settings.font
                font.pixelSize: Math.round(12.5 * root._scale)
                elide: Text.ElideRight
                renderType: Text.NativeRendering
            }

            // ---- feels like / high·low ----
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: root.showDetails
                text: "Feels like " + (Weather.ready ? Weather.formatTemp(Weather.feelsC) : "--")
                color: Theme.withAlpha(Theme.menuTextMuted, 0.9)
                font.family: Settings.font
                font.pixelSize: Math.round(11.5 * root._scale)
                renderType: Text.NativeRendering
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: root.showDetails
                text: {
                    if (!Weather.ready) return ""
                    const f = Weather.forecast && Weather.forecast[0]
                    if (!f) return ""
                    return "H " + Weather.formatTemp(f.maxC) + "  •  L " + Weather.formatTemp(f.minC)
                }
                color: Theme.withAlpha(Theme.menuTextMuted, 0.9)
                font.family: Settings.font
                font.pixelSize: Math.round(11.5 * root._scale)
                renderType: Text.NativeRendering
            }

            // ---- hourly forecast sub-card ----
            Rectangle {
                id: _forecastCard
                width: parent.width
                radius: 12
                color: Theme.mix(Theme.background, Theme.accent, 0.16)
                border.width: 1
                border.color: Theme.menuControlLine
                visible: root.showForecast

                implicitHeight: _forecastCol.implicitHeight + Math.round(20 * root._scale)

                Column {
                    id: _forecastCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.topMargin: Math.round(10 * root._scale)
                    spacing: Math.round(8 * root._scale)

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "HOURLY FORECAST"
                        color: Theme.withAlpha(Theme.menuTextFaint, 0.85)
                        font.family: Settings.font
                        font.pixelSize: Math.round(10 * root._scale)
                        font.weight: Font.Medium
                        font.letterSpacing: 1.4
                        renderType: Text.NativeRendering
                    }

                    Row {
                        id: _hours
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: Math.round(8 * root._scale)

                        Repeater {
                            model: {
                                if (!Weather.ready) return 0
                                const avail = _hours.width > 0 ? _hours.width : (root.width - 2 * root._pad)
                                const per = root._forecastItemW + _hours.spacing
                                const n = Math.max(1, Math.floor((avail + _hours.spacing) / per))
                                return Math.min(n, Weather.hourlyForecast.length)
                            }

                            Column {
                                required property int index
                                readonly property var cond: Weather.hourlyForecast[index] ?? null

                                width: root._forecastItemW
                                spacing: Math.round(3 * root._scale)

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: root.hourTemp(cond)
                                    color: index === 0 ? Theme.accent : Theme.text
                                    font.family: Settings.font
                                    font.pixelSize: Math.round(12 * root._scale)
                                    font.weight: Font.DemiBold
                                    renderType: Text.NativeRendering
                                }

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: cond && cond.code >= 0 ? Weather.glyphFor(cond.code) : "󰖐"
                                    color: index === 0 ? Theme.accent : Theme.withAlpha(Theme.subtext, 0.8)
                                    font.family: Settings.font
                                    font.pixelSize: Math.round(16 * root._scale)
                                    renderType: Text.NativeRendering
                                }

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: index === 0 ? "Now" : root.hourLabel(cond ? cond.time : "")
                                    color: Theme.withAlpha(Theme.menuTextMuted, 0.85)
                                    font.family: Settings.font
                                    font.pixelSize: Math.round(9.5 * root._scale)
                                    renderType: Text.NativeRendering
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}