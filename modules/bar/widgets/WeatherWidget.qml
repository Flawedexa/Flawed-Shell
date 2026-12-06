import QtQuick
import "../../../config"
import "../../../services"
import "../../common"

Pill {
    id: root

    property var screen: null   // ShellScreen this bar sits on, for popup placement

    readonly property bool show: ShellSettings.barShowWeather
        && Weather.ready && !Weather.failed && Weather.tempC.length > 0

    visible: show

    glyph:      Weather.weatherCode >= 0 ? Weather.glyphFor(Weather.weatherCode) : "󰖐"
    glyphColor: Theme.mix(Theme.text, Theme.accent, ShellSettings.neutralTheme ? 0.10 : 0.32)
    textColor:  Theme.subtext
    text:       Weather.formatTemp(Weather.tempC)
    // Pin the width to a two-digit reading so hourly updates don't jiggle the bar.
    reserveText: "00°"
    interactive: true
    accessibleName: "Weather, " + Weather.formatTemp(Weather.tempC)
        + (Weather.description.length > 0 ? ", " + Weather.description : "")
    accessibleDescription: "Activate to open the forecast."

    function _open(): void {
        WeatherState.toggleAt(root.mapToItem(null, root.width / 2, 0).x, root.screen)
    }

    onActivated: root._open()

    HoverHandler { cursorShape: Qt.PointingHandCursor }

    TapHandler {
        acceptedButtons: Qt.LeftButton
        onTapped: root._open()
    }
}
