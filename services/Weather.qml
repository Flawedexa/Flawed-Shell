pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Lightweight weather singleton: one wttr.in JSON fetch, parsed in QML.
// No API key required. Location comes from ShellSettings.weatherLocation
// (empty = auto-detect by IP).
Singleton {
    id: root

    property string location: ShellSettings.weatherLocation
    readonly property bool online: Network.connected

    property bool ready: false
    property bool failed: false
    property string errorMsg: ""

    // current conditions
    property string city: ""
    property string region: ""
    property string country: ""
    property string tempC: ""
    property string feelsC: ""
    property string humidity: ""
    property string windKmh: ""
    property string description: ""
    property int weatherCode: -1
    property int isDay: 1
    property string sunrise: ""
    property string sunset: ""

    // forecast: array of { date, maxC, minC, code }
    property var forecast: []
    // hourly: array of { time, tempC, code }
    property var hourlyForecast: []

    property int _lastFetchMs: 0
    readonly property int _intervalMs: 900000 // 15 min

    function _q(v): string { return v === undefined || v === null ? "" : String(v) }

    function formatTemp(c): string {
        const v = parseFloat(c)
        if (isNaN(v)) return "--"
        return Math.round(v) + "°"
    }

    function reload(): void {
        if (!root.online || _proc.running) return
        const loc = (root.location || "").trim()
        const arg = loc.length > 0 ? encodeURIComponent(loc) : ""
        _proc.exec(["bash", "-c",
            "curl -s --max-time 8 -H 'User-Agent: curl' 'https://wttr.in/" + arg + "?format=j1'"])
    }

    // WMO-style weather code -> Nerd Font weather glyph
    function glyphFor(code): string {
        const c = Math.round(code)
        if (c <= 1)  return "󰖙"   // clear
        if (c === 2) return "󰖚"   // partly cloudy
        if (c === 3) return "󰖐"   // overcast
        if (c >= 45 && c <= 48) return "󰖑"  // fog
        if (c >= 51 && c <= 67) return "󰖖"  // drizzle / rain
        if (c >= 71 && c <= 77) return "󰖘"  // snow
        if (c >= 80 && c <= 82) return "󰖗"  // showers
        if (c >= 85 && c <= 86) return "󰖘"  // snow showers
        if (c >= 95)            return "󰖒"  // thunderstorm
        return "󰖐"
    }

    Process {
        id: _proc
        stdout: StdioCollector { id: _out }
        onExited: (code) => {
            root._lastFetchMs = Date.now()
            if (code !== 0) {
                root.failed = true
                root.errorMsg = "fetch failed"
                root.ready = true
                _retry.restart()
                return
            }
            const t = (_out.text || "").trim()
            if (t.length === 0) {
                root.failed = true
                root.errorMsg = "empty response"
                root.ready = true
                _retry.restart()
                return
            }
            try {
                root._apply(JSON.parse(t))
                root.failed = false
                root.errorMsg = ""
            } catch (e) {
                root.failed = true
                root.errorMsg = String(e)
                _retry.restart()
            }
            root.ready = true
        }
    }

    function _apply(d): void {
        const cc = d.current_condition && d.current_condition[0]
        const area = d.nearest_area && d.nearest_area[0]
        if (area) {
            root.city   = _q(area.areaName && area.areaName[0]?.value)
            root.region = _q(area.region && area.region[0]?.value)
            root.country = _q(area.country && area.country[0]?.value)
        }
        if (cc) {
            root.tempC      = _q(cc.temp_C)
            root.feelsC     = _q(cc.FeelsLikeC)
            root.humidity   = _q(cc.humidity)
            root.windKmh    = _q(cc.windspeedKmph)
            root.description = _q(cc.weatherDesc && cc.weatherDesc[0]?.value)
            root.weatherCode = parseInt(cc.weatherCode)
            root.isDay      = parseInt(cc.isday)
            root.sunrise    = _q(cc.sunrise)
            root.sunset     = _q(cc.sunset)
        }
        root.forecast = []
        root.hourlyForecast = []
        const days = d.weather || []
        for (let i = 0; i < days.length; i++) {
            const day = days[i]
            root.forecast.push({
                date: _q(day.date),
                maxC: _q(day.maxtempC),
                minC: _q(day.mintempC),
                code: parseInt(day.hourly && day.hourly[4] ? day.hourly[4].weatherCode : -1)
            })
            const hours = day.hourly || []
            for (let h = 0; h < hours.length; h++) {
                if (i === 0)
                    root.hourlyForecast.push({
                        time: _q(hours[h].time),
                        tempC: _q(hours[h].tempC),
                        code: parseInt(hours[h].weatherCode)
                    })
            }
        }
    }

    Timer { id: _retry; interval: 120000; onTriggered: root.reload() }
    Timer { id: _poll; interval: root._intervalMs; repeat: true; onTriggered: root.reload() }
    Connections {
        target: Network
        function onConnectedChanged() {
            if (Network.connected && (root.failed || Date.now() - root._lastFetchMs > root._intervalMs))
                root.reload()
        }
    }
    Component.onCompleted: reload()
}