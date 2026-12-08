pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property bool   mediaProgress:       false
    property bool   mediaWidgetHelper:   false
    property bool   mediaWidgetArt:      true    // show the track cover before the media title
    property string mediaVisualizerPreset: "balanced" // "eco" | "balanced" | "smooth"
    property string mediaVisualizerStyle:  "wave"     // "wave" | "bars" | "pulse"
    property real   mediaVisualizerIntensity: 1.0
    property bool   mediaVisualizerPauseFullscreen: true
    property bool   workspaceShift:      true
    property bool   neutralTheme:        true
    property bool   neutralAccentAuto:   false
    property string neutralAccent:       "#bb9af7"   // soft violet; sits in a hue gap from the Tokyo Night status colors
    property string matugenAccentRole:   "primary"   // which material role drives the accent in wallpaper mode
    property string matugenPalette:      "balanced"  // "balanced" | "vivid" | "muted" — matugen scheme preset
    property string baseTone:            "charcoal"
    property string customBase:          "#0a0b10"
    property bool   matugenAuto:         false
    property bool   hyprBorderSync:      true    // tint Hyprland window borders with the generated accent
    property bool   themeSystemApps:     true    // write Hyprland/foot/GTK/Qt colours from the palette
    property bool   wallpaperRotate:     false
    property string wallpaperRotateInterval: "1h" // "30m" | "1h" | "6h" | "24h"
    property string wallpaperDir:        "~/Pictures/Wallpapers"
    property string wallpaperCurrent:    ""
    property bool   networkTrafficStats: false
    property bool   networkSpeedInline:  false   // pin the live up/down speed next to the icon, not just on hover
    property bool   netVpnShowLink:      false   // show "VPN / wifi|eth" so the underlying link stays visible
    property bool   showSeconds:         false
    property bool   compactDate:         false
    property bool   clock12h:            false
    property bool   showWindowTitle:     false
    property bool   showWindowTitleApp:  false
    property bool   updatesWidget:       false
    property bool   trayWidget:          false
    property bool   trayHoverLabels:     true
    property bool   valuesOnHover:       false
    property bool   batteryAutoHide:     false
    property bool   barShowBattery:      true
    property bool   barShowNetwork:      true
    property bool   barShowClock:        true
    property bool   barShowShellUpdate:  true
    property bool   barShowVolume:       true
    property bool   barShowBrightness:   true
    property bool   barShowMedia:        true
    property bool   barShowLauncher:     true
    property bool   barShowNotifications: true
    property bool   barShowWeather:      true
    property bool   barAutoHideFullscreen: true   // drop the bar out of the way for fullscreen windows
    property string userName:           ""

    property bool   osdEnabled:     true
    property int    osdTimeout:     2000
    property string osdKindFilter:  "both"   // "both" | "volume" | "brightness"
    property bool   osdBatteryWarn: false
    property bool   osdTempWarn:    false
    property bool   osdVolumeTint:  false    // volume emphasis: warm tint + slow shimmer as volume nears max
    property bool   osdChargedNotify: false  // one-shot OSD peek when the battery reaches full
    property bool   osdBarIntegrated: false  // β: show OSD inline in the bar center instead of a floating pill
    property bool   osdMatchBar:      true   // floating OSD pill adopts the bar's height + corner radius
    property bool   osdIsland:        true   // one morphing capsule instead of a stack of OSD pills
    property bool   osdMediaTrack:    true   // pop the island when the track changes
    property bool   osdMediaCompact:  false  // art + title only, no artist/progress line
    property bool   reduceMotion:        false
    property real   uiScale:             1.0     // shell font scale, 0.8–1.15
    property int    fontSize:            12
    property string fontFamily:          "JetBrainsMono Nerd Font"

    property bool   notifPopupEnabled:   true
    property bool   notifFullscreenSilence: false  // archive popups while a window is fullscreen
    property string notifPosition:       "top-right"  // "top-right" | "top-left" | "top-center"
    property int    notifMaxVisible:     5            // 0 = unlimited
    property string mediaWidgetFormat:   "title"  // "title" | "artist-title"
    property bool   mediaLyrics:         true     // synced lyrics in the media popup
    property int    tempHotThreshold:    90
    property int    batteryLowThreshold: 20
    property int    notifDefaultTimeout: 5000
    property int    sysAlertTimeout:     10000  // auto-close (ms) for Flawed's battery/temp alert notifications; 0 = stay until clicked
    property bool   clockShowDate:       false
    property bool   barBorderVisible:    false
    property real   barLineStrength:     1.0

    property bool   underlineGlow:       false
    property bool   underlineIdleGlow:   false
    property bool   underlineNotifGlow:  false
    property bool   underlineBattGlow:   false
    property bool   underlineNetGlow:        false
    property bool   underlineTempGlow:       false
    property bool   underlineScreenshotGlow: false
    property real   glowStrength:            1.0
    property real   activeGlowStrength:      1.0
    property bool   screenshotGlowSweep:     true

    property real   dotOpacity:          0.35
    property string dotStyle:            "·"       // "·" | "•" | "◦" | "|" | "slash" | "line" | "none"
    property int    barSpacing:          11        // gap between bar widgets / separators
    property bool   barCompact:          false     // β: fewer separators, tighter gaps
    property bool   barHoverHighlight:   false     // soft capsule behind a bar widget while pointed at
    property int    barHeight:           36
    property bool   barFloating:         false     // detached rounded surface, matches the menu/calendar/notif panels
    property real   barWidth:            0.90     // visual bar width, 0.5-1.0 of screen
    property string barCornerStyle:      "round"  // "flat" | "round"
    property int    barRadius:           14       // rounded-corner radius in px
    property bool   barShadow:           false    // drop shadow under the floating surface
    property real   barShadowStrength:   1.0      // scales the floating shadow's depth, 0.3-2.0
    property string barPosition:         "top"     // "top" | "bottom"
    property real   barOpacity:          0.82
    property bool   panelBlur:           false
    property real   panelBlurStrength:   0.6
    property real   menuOpacity:         0.92
    property bool   barCustomColor:      false    // use wallpaper accent instead of background
    property bool   barMatchMenuOpacity: false    // bar uses menuOpacity instead of barOpacity
    property string barDisabledMonitors: ""        // comma-joined connector names whose bar is hidden
    property string overlayMonitor:      ""        // "" = follow focus; else a monitor connector name for notifs/OSD

    property string weatherLocation:     ""        // "" = auto-detect; else city name or "lat,lon" for wttr.in
    property bool   lockShowWeather:     true      // lock screen: weather panel
    property bool   lockShowMedia:       true      // lock screen: media player panel
    property bool   lockShowResources:   true      // lock screen: system resource panel
    property bool   lockShowNotifications: true    // lock screen: notifications dock

    readonly property var _allBarWidgetKeys: ["workspaces", "shellUpdate", "tray", "updates", "network", "volume", "brightness", "battery", "media", "launcher", "notifications", "weather", "clock"]

    property string barWidgetOrderLeft:  "workspaces"
    property string barWidgetOrderRight: "launcher,notifications,shellUpdate,tray,updates,network,volume,brightness,battery,media,weather,clock"

    // self-healing: unknown/duplicate tokens dropped, and any key missing from both lists falls back to its default zone so a widget can't vanish
    readonly property var _zoneKeys: {
        const all = root._allBarWidgetKeys
        const parse = s => (s || "").split(",").map(x => x.trim()).filter(x => x.length > 0)
        const seen = {}
        const left = [], right = []
        const leftRaw = parse(root.barWidgetOrderLeft)
        for (let i = 0; i < leftRaw.length; i++) {
            const k = leftRaw[i]
            if (seen[k] || all.indexOf(k) < 0) continue
            seen[k] = true; left.push(k)
        }
        const rightRaw = parse(root.barWidgetOrderRight)
        for (let i = 0; i < rightRaw.length; i++) {
            const k = rightRaw[i]
            if (seen[k] || all.indexOf(k) < 0) continue
            seen[k] = true; right.push(k)
        }
        for (let i = 0; i < all.length; i++) {
            const k = all[i]
            if (seen[k]) continue
            if (k === "workspaces") left.push(k)
            // New widgets whose saved order predates them land in their
            // canonical spot: weather sits just before the clock, not past it.
            else if (k === "weather" && right.indexOf("clock") >= 0)
                right.splice(right.indexOf("clock"), 0, k)
            else right.push(k)
        }
        return { left: left, right: right }
    }
    readonly property var barWidgetOrderLeftKeys:  root._zoneKeys.left
    readonly property var barWidgetOrderRightKeys: root._zoneKeys.right

    // Single scan for both zone and in-zone position.
    function barWidgetLocate(key: string): var {
        const li = root.barWidgetOrderLeftKeys.indexOf(key)
        if (li >= 0) return { zone: "left", index: li }
        return { zone: "right", index: root.barWidgetOrderRightKeys.indexOf(key) }
    }

    // adjacent swap within the zone holding `key` — keyboard and the drag handle both funnel through this
    function moveBarWidget(key: string, delta: int): void {
        const loc = root.barWidgetLocate(key)
        const arr = (loc.zone === "left" ? root.barWidgetOrderLeftKeys : root.barWidgetOrderRightKeys).slice()
        const j = loc.index + delta
        if (j < 0 || j >= arr.length) return
        const t = arr[loc.index]; arr[loc.index] = arr[j]; arr[j] = t
        if (loc.zone === "left") root.barWidgetOrderLeft = arr.join(",")
        else                     root.barWidgetOrderRight = arr.join(",")
    }

    // move `key` into `zone` at `atIndex`, removing it from its current zone first
    function setBarWidgetZone(key: string, zone: string, atIndex: int): void {
        const left  = root.barWidgetOrderLeftKeys.filter(k => k !== key)
        const right = root.barWidgetOrderRightKeys.filter(k => k !== key)
        const target = (zone === "left") ? left : right
        const clamped = Math.max(0, Math.min(target.length, atIndex))
        target.splice(clamped, 0, key)
        root.barWidgetOrderLeft  = left.join(",")
        root.barWidgetOrderRight = right.join(",")
    }

    function resetBarWidgets(): void {
        root.barWidgetOrderLeft = _defaults.barWidgetOrderLeft
        root.barWidgetOrderRight = _defaults.barWidgetOrderRight
        for (const key in root.barWidgetMeta) {
            const setting = root.barWidgetMeta[key].setting
            if (setting.length > 0) root[setting] = _defaults[setting]
        }
    }

    // glyph/label/group/setting for the widgets settings list; group feeds BarContent's
    // compact-mode divider fusing; setting is the bool prop the row toggles (empty for workspaces = placement only)
    readonly property var barWidgetMeta: ({
        workspaces:  { glyph: "󰊗", label: "Workspaces",      group: "workspaces", setting: "" },
        shellUpdate: { glyph: "󰑐", label: "Shell update",    group: "shell",  setting: "barShowShellUpdate" },
        tray:        { glyph: "󰇘", label: "System tray",     group: "tray",   setting: "trayWidget" },
        updates:     { glyph: "󰚰", label: "Package updates", group: "status", setting: "updatesWidget" },
        network:     { glyph: "󰛳", label: "Network",         group: "status", setting: "barShowNetwork" },
        volume:      { glyph: "󰕾", label: "Volume",          group: "levels", setting: "barShowVolume" },
        brightness:  { glyph: "󰃟", label: "Brightness",      group: "levels", setting: "barShowBrightness" },
        battery:     { glyph: "󰂄", label: "Battery",         group: "levels", setting: "barShowBattery" },
        media:       { glyph: "󰝚", label: "Media",           group: "media",  setting: "barShowMedia" },
        launcher:    { glyph: "󰀻", label: "App launcher",    group: "shell",  setting: "barShowLauncher" },
        notifications: { glyph: "󰂜", label: "Notifications",  group: "shell",  setting: "barShowNotifications" },
        weather:     { glyph: "󰖐", label: "Weather",         group: "status", setting: "barShowWeather" },
        clock:       { glyph: "󰅐", label: "Clock",           group: "clock",  setting: "barShowClock" }
    })

    property int    nightLightTemp:      3500   // color temperature for hyprsunset, in Kelvin
    property bool   nightLightAuto:     false  // auto-follow solar position

    property int    wsMinVisible:        5
    property bool   wsShowNumbers:       false
    property bool   wsRomanNumerals:     false
    property bool   wsScrollSwitch:      true
    property bool   wsShowAppIcons:      false
    property bool   wsNotifPulse:        false
    property real   wsMarkerOpacity:     1.0
    property real   wsIconOpacity:       0.85
    property string wsActiveMarker:      "gem"  // "gem" | "dot"

    property bool _loaded: false
    property bool _configDirReady: false
    property bool _savePendingForDir: false
    // placement-dependent windows wait for this so a saved barPosition doesn't flash at the wrong edge first
    readonly property bool ready: _loaded
    readonly property int _settingsVersion: 1
    property var _defaults: ({})
    property string _lastSavedJson: ""

    // drives load/save/change-tracking. t: bool|int|real|enum|re — int/real use min/max, enum vals, re a pattern
    readonly property var _schema: [
        { k: "mediaProgress",       t: "bool" },
        { k: "mediaWidgetHelper",   t: "bool" },
        { k: "mediaWidgetArt",      t: "bool" },
        { k: "mediaVisualizerPreset", t: "enum", vals: ["eco", "balanced", "smooth"] },
        { k: "mediaVisualizerStyle",  t: "enum", vals: ["wave", "bars", "pulse"] },
        { k: "mediaVisualizerIntensity", t: "real", min: 0.55, max: 1.65 },
        { k: "mediaVisualizerPauseFullscreen", t: "bool" },
        { k: "workspaceShift",      t: "bool" },
        { k: "neutralTheme",        t: "bool" },
        { k: "neutralAccentAuto",   t: "bool" },
        { k: "neutralAccent",       t: "re",   re: /^#[0-9a-fA-F]{6}$/ },
        { k: "matugenAccentRole",   t: "enum", vals: ["primary", "secondary", "tertiary"] },
        { k: "matugenPalette",      t: "enum", vals: ["balanced", "vivid", "muted"] },
        { k: "baseTone",            t: "enum", vals: ["black", "auto", "white", "custom"] },
        { k: "customBase",          t: "re",   re: /^#[0-9a-fA-F]{6}$/ },
        { k: "matugenAuto",         t: "bool" },
        { k: "hyprBorderSync",      t: "bool" },
        { k: "themeSystemApps",     t: "bool" },
        { k: "wallpaperRotate",     t: "bool" },
        { k: "wallpaperRotateInterval", t: "enum", vals: ["30m", "1h", "6h", "24h"] },
        { k: "wallpaperDir",        t: "str" },
        { k: "wallpaperCurrent",    t: "str" },
        { k: "networkTrafficStats", t: "bool" },
        { k: "networkSpeedInline",  t: "bool" },
        { k: "netVpnShowLink",      t: "bool" },
        { k: "showSeconds",         t: "bool" },
        { k: "compactDate",         t: "bool" },
        { k: "clock12h",            t: "bool" },
        { k: "showWindowTitle",     t: "bool" },
        { k: "showWindowTitleApp",  t: "bool" },
        { k: "updatesWidget",       t: "bool" },
        { k: "trayWidget",          t: "bool" },
        { k: "trayHoverLabels",     t: "bool" },
        { k: "valuesOnHover",       t: "bool" },
        { k: "batteryAutoHide",     t: "bool" },
        { k: "barShowBattery",      t: "bool" },
        { k: "barShowNetwork",      t: "bool" },
        { k: "barShowClock",        t: "bool" },
        { k: "barShowShellUpdate",  t: "bool" },
        { k: "barShowVolume",       t: "bool" },
        { k: "barShowBrightness",   t: "bool" },
        { k: "barShowMedia",        t: "bool" },
        { k: "barShowLauncher",     t: "bool" },
        { k: "barShowNotifications", t: "bool" },
        { k: "barShowWeather",      t: "bool" },
        { k: "barAutoHideFullscreen", t: "bool" },
        { k: "osdEnabled",          t: "bool" },
        { k: "osdTimeout",          t: "int",  min: 500,  max: 10000 },
        { k: "osdKindFilter",       t: "enum", vals: ["both", "volume", "brightness"] },
        { k: "osdBatteryWarn",      t: "bool" },
        { k: "osdTempWarn",         t: "bool" },
        { k: "osdVolumeTint",       t: "bool" },
        { k: "osdChargedNotify",    t: "bool" },
        { k: "osdBarIntegrated",    t: "bool" },
        { k: "osdMatchBar",         t: "bool" },
        { k: "osdIsland",           t: "bool" },
        { k: "osdMediaTrack",       t: "bool" },
        { k: "osdMediaCompact",     t: "bool" },
        { k: "reduceMotion",        t: "bool" },
        { k: "uiScale",             t: "real", min: 0.8, max: 1.25 },
        { k: "fontSize",            t: "int",  min: 9,  max: 16 },
        { k: "fontFamily",          t: "str" },
        { k: "userName",            t: "str" },
        { k: "notifPopupEnabled",   t: "bool" },
        { k: "notifFullscreenSilence", t: "bool" },
        { k: "notifPosition",       t: "enum", vals: ["top-right", "top-left", "top-center"] },
        { k: "notifMaxVisible",     t: "int",  min: 0, max: 20 },
        { k: "mediaWidgetFormat",   t: "enum", vals: ["title", "artist-title"] },
        { k: "mediaLyrics",         t: "bool" },
        { k: "tempHotThreshold",    t: "int",  min: 50,   max: 105 },
        { k: "batteryLowThreshold", t: "int",  min: 5,    max: 50 },
        { k: "notifDefaultTimeout", t: "int",  min: 1000, max: 30000 },
        { k: "sysAlertTimeout",     t: "int",  min: 0,    max: 30000 },
        { k: "clockShowDate",       t: "bool" },
        { k: "barBorderVisible",    t: "bool" },
        { k: "barLineStrength",     t: "real", min: 0.5, max: 2.0 },
        { k: "underlineGlow",       t: "bool" },
        { k: "underlineIdleGlow",   t: "bool" },
        { k: "underlineNotifGlow",  t: "bool" },
        { k: "underlineBattGlow",   t: "bool" },
        { k: "underlineNetGlow",    t: "bool" },
        { k: "underlineTempGlow",   t: "bool" },
        { k: "underlineScreenshotGlow", t: "bool" },
        { k: "glowStrength",        t: "real", min: 0.5, max: 2.0 },
        { k: "activeGlowStrength",  t: "real", min: 0.1, max: 1.0 },
        { k: "screenshotGlowSweep", t: "bool" },
        { k: "dotOpacity",          t: "real", min: 0.05, max: 1.0 },
        { k: "dotStyle",            t: "enum", vals: ["·", "•", "◦", "|", "slash", "line", "none"] },
        { k: "barSpacing",          t: "int",  min: 4, max: 24 },
        { k: "barCompact",          t: "bool" },
        { k: "barHoverHighlight",   t: "bool" },
        { k: "barHeight",           t: "int",  min: 24,   max: 60 },
        { k: "barFloating",         t: "bool" },
        { k: "barWidth",            t: "real", min: 0.5,  max: 1.0 },
        { k: "barCornerStyle",      t: "enum", vals: ["flat", "round"] },
        { k: "barRadius",           t: "int",  min: 0,    max: 28 },
        { k: "barShadow",           t: "bool" },
        { k: "barShadowStrength",   t: "real", min: 0.3,  max: 2.0 },
        { k: "barPosition",         t: "enum", vals: ["top", "bottom"] },
        { k: "barOpacity",          t: "real", min: 0.4,  max: 1.0 },
        { k: "panelBlur",           t: "bool" },
        { k: "panelBlurStrength",   t: "real", min: 0.1,  max: 1.0 },
        { k: "menuOpacity",         t: "real", min: 0.4,  max: 1.0 },
        { k: "barCustomColor",      t: "bool" },
        { k: "barMatchMenuOpacity", t: "bool" },
        { k: "barDisabledMonitors", t: "re",   re: /^[A-Za-z0-9._,-]*$/ },
        { k: "overlayMonitor",      t: "re",   re: /^[A-Za-z0-9._-]*$/ },
        { k: "weatherLocation",     t: "str" },
        { k: "lockShowWeather",     t: "bool" },
        { k: "lockShowMedia",       t: "bool" },
        { k: "lockShowResources",   t: "bool" },
        { k: "lockShowNotifications", t: "bool" },
        { k: "barWidgetOrderLeft",  t: "re",   re: /^[a-zA-Z]*(,[a-zA-Z]+)*$/ },
        { k: "barWidgetOrderRight", t: "re",   re: /^[a-zA-Z]*(,[a-zA-Z]+)*$/ },

        { k: "nightLightTemp",      t: "int",  min: 1000, max: 6500 },
        { k: "nightLightAuto",     t: "bool" },
        { k: "wsMinVisible",        t: "int",  min: 1,    max: 10 },
        { k: "wsShowNumbers",       t: "bool" },
        { k: "wsRomanNumerals",     t: "bool" },
        { k: "wsScrollSwitch",      t: "bool" },
        { k: "wsShowAppIcons",      t: "bool" },
        { k: "wsNotifPulse",        t: "bool" },
        { k: "wsMarkerOpacity",     t: "real", min: 0.2, max: 1.0 },
        { k: "wsIconOpacity",       t: "real", min: 0.3, max: 1.0 },
        { k: "wsActiveMarker",      t: "enum", vals: ["gem", "dot"] }
    ]

    function _coerce(s, v): void {
        switch (s.t) {
        case "bool": root[s.k] = !!v; break
        case "int":  { const n = parseInt(v);   if (!isNaN(n)) root[s.k] = Math.max(s.min, Math.min(s.max, n)); break }
        case "real": { const n = parseFloat(v); if (!isNaN(n)) root[s.k] = Math.max(s.min, Math.min(s.max, n)); break }
        case "enum": if (s.vals.indexOf(v) >= 0) root[s.k] = v; break
        case "re":   if (typeof v === "string" && s.re.test(v)) root[s.k] = v; break
        case "str":  if (typeof v === "string") root[s.k] = v; break
        }
    }

    function _sameValue(a, b): bool {
        if (typeof a === "number" && typeof b === "number")
            return Math.abs(a - b) < 0.0001
        return a === b
    }

    function _captureDefaults(): var {
        const d = {}
        for (let i = 0; i < _schema.length; i++) d[_schema[i].k] = root[_schema[i].k]
        return d
    }

    function _migrate(j): var {
        // v0 wrote every key with no version marker; unknown/deprecated keys drop on the next _save()
        delete j.midnightNeutral
        delete j.warmNeutral
        delete j.screenshotGlowTint
        return j
    }

    function _onSettingChanged(): void { if (_loaded) _writeTimer.restart() }

    function resetToDefaults(): void {
        for (let i = 0; i < _schema.length; i++)
            root[_schema[i].k] = _defaults[_schema[i].k]
    }

    Component.onDestruction: {
        _writeTimer.stop()
        if (!_configDirReady)
            console.warn("Flawed-Shell: saving settings before config dir is ready:", _configDir)
        _save(true)   // blocking write, so the quit-time save actually lands
    }

    Component.onCompleted: {
        _defaults = _captureDefaults()
        // restart the debounced save on any change, one connection per schema property, so a new setting can't be forgotten
        for (let i = 0; i < _schema.length; i++)
            root[_schema[i].k + "Changed"].connect(root._onSettingChanged)
        root._ensureConfigDir()
    }

    readonly property string _configDir: {
        const env = Quickshell.env("XDG_CONFIG_HOME")
        const base = (env && String(env).length > 0)
            ? String(env)
            : String(Quickshell.env("HOME")) + "/.config"
        return base + "/Flawed-Shell"
    }

    function _ensureConfigDir(): void {
        if (_configDirReady || _mkdirProc.running) return
        _mkdirProc.running = true
    }

    Process {
        id: _mkdirProc
        command: ["mkdir", "-p", root._configDir]
        onExited: (code) => {
            root._configDirReady = true
            if (code !== 0)
                console.warn("Flawed-Shell: failed to create settings directory:", root._configDir)
            if (root._savePendingForDir) {
                root._savePendingForDir = false
                root._save()
            }
        }
    }

    // native file IO (no bash): atomic writes; watchChanges hot-applies external edits to settings.json
    FileView {
        id: _file
        path: root._configDir + "/settings.json"
        watchChanges: true
        atomicWrites: true
        blockWrites:  true
        printErrors:  false
        onLoaded:      root._applyText(_file.text())
        onLoadFailed:  root._loaded = true   // first run: defaults
        onFileChanged: reload()
    }

    function _applyText(t: string): void {
        const raw = (t || "").trim()
        // our own atomic write echoes back through the watcher; skip it
        if (raw === _lastSavedJson) { _loaded = true; return }
        try {
            const j = _migrate(JSON.parse(raw || "{}"))
            for (let i = 0; i < _schema.length; i++) {
                const s = _schema[i]
                if (j[s.k] !== undefined) _coerce(s, j[s.k])
            }
        } catch(e) { console.warn("Flawed-Shell: failed to parse settings.json, using defaults:", String(e)) }
        _loaded = true
    }

    Timer {
        id: _writeTimer
        interval: 400
        onTriggered: root._save()
    }

    function _save(force): void {
        if (!force && !_configDirReady) {
            _savePendingForDir = true
            _ensureConfigDir()
            return
        }
        const out = { __version: _settingsVersion }
        for (let i = 0; i < _schema.length; i++) {
            const key = _schema[i].k
            if (!root._sameValue(root[key], root._defaults[key]))
                out[key] = root[key]
        }
        const j = JSON.stringify(out)
        if (j === _lastSavedJson) return
        _lastSavedJson = j
        _file.setText(j + "\n")
    }

    // ── Backup / restore ────────────────────────────────────────────────────
    signal transferFinished(bool ok, string message)

    property string _pendingExport: ""

    function exportTo(path: string): void {
        if (!path || path.length === 0) return
        const out = { __version: _settingsVersion, __exported: new Date().toISOString() }
        for (let i = 0; i < _schema.length; i++) out[_schema[i].k] = root[_schema[i].k]
        _pendingExport = JSON.stringify(out, null, 2) + "\n"
        _exportProc.exec(["bash", "-c", 'cat > "$1"', "bash", path])
    }

    function importFrom(path: string): void {
        if (!path || path.length === 0) return
        _importProc.exec(["cat", path])
    }

    function _applyImportText(t: string): var {
        let j
        try {
            j = _migrate(JSON.parse(t || "{}"))
        } catch (e) {
            return { ok: false, message: "Invalid settings JSON" }
        }
        let n = 0
        for (let i = 0; i < _schema.length; i++) {
            const s = _schema[i]
            if (j[s.k] !== undefined) {
                _coerce(s, j[s.k])
                n++
            }
        }
        if (n === 0) return { ok: false, message: "No recognized settings in file" }
        _save(true)
        return { ok: true, message: "Imported " + n + " setting" + (n === 1 ? "" : "s") }
    }

    Process {
        id: _exportProc
        stdinEnabled: true
        onStarted: {
            if (root._pendingExport.length > 0) {
                write(root._pendingExport)
                root._pendingExport = ""
            }
        }
        onExited: (code) => {
            root.transferFinished(code === 0,
                code === 0 ? "Exported settings" : "Could not write file")
        }
    }

    Process {
        id: _importProc
        stdout: StdioCollector { id: _importOut }
        onExited: (code) => {
            if (code !== 0) {
                root.transferFinished(false, "Could not read file")
                return
            }
            const r = root._applyImportText(_importOut.text || "")
            root.transferFinished(r.ok, r.message)
        }
    }

    // Scriptable backup/restore; the Settings UI drives the same functions.
    IpcHandler {
        target: "settings"

        function exportTo(path: string): void { root.exportTo(path) }
        function importFrom(path: string): void { root.importFrom(path) }
    }
}
