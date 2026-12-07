pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

// Wallpaper-driven palette.
//
// Runs matugen whenever the wallpaper changes, caches the resulting JSON so the
// shell boots with the right colours before matugen runs again, and feeds
// MatugenColors (which Theme.qml reads in Wallpaper mode). ShellSettings owns
// the user-facing choices: matugenAuto, matugenPalette, matugenAccentRole.
Singleton {
    id: root

    property bool busy: false
    property string lastError: ""
    property string lastPath: ""
    property int generation: 0

    // matugen presets. "balanced" keeps the wallpaper's dominant hue,
    // "vivid" pushes the roles apart for stronger status colours, and
    // "muted" keeps the old low-saturation Material look.
    readonly property var _presets: ({
        balanced: { type: "scheme-content",    prefer: "saturation" },
        vivid:    { type: "scheme-fidelity",   prefer: "saturation" },
        muted:    { type: "scheme-tonal-spot", prefer: "darkness"   }
    })

    readonly property string _configDir: {
        const env = Quickshell.env("XDG_CONFIG_HOME")
        const base = (env && String(env).length > 0)
            ? String(env)
            : String(Quickshell.env("HOME")) + "/.config"
        return base + "/Flawed-Shell"
    }
    readonly property string _cacheFile: _configDir + "/last-theme.json"

    property string _wantPath: ""
    property bool _wantForce: false
    property bool _want: false

    function _preset(): var {
        return _presets[ShellSettings.matugenPalette] ?? _presets.balanced
    }

    // Coalesce rapid requests (carousel clicks) into one matugen run. `force`
    // generates even when matugenAuto is off — Wallpaper mode always needs a
    // current palette, and the settings UI can rebuild on demand.
    function request(path: string, force: bool): void {
        const p = (path && path.length > 0) ? path : ShellSettings.wallpaperCurrent
        if (!p || p.length === 0) return
        root._wantPath = p
        root._wantForce = force === true
        root._want = true
        _debounce.restart()
    }

    function refresh(): void {
        root.request(ShellSettings.wallpaperCurrent, true)
    }

    // Reuse the palette we just generated for the non-shell surfaces instead of
    // running matugen a second time. The applier receives the JSON through its
    // environment and is allowed to reload Hyprland so the scheme cache takes
    // effect immediately; a fullscreen game is left alone and picks it up on
    // the next change.
    property string _appsPending: ""
    property bool   _clearPending: false
    function _applyApps(json: string): void {
        if (!ShellSettings.themeSystemApps) return
        if (_apps.running) { root._appsPending = json; return }
        const args = ["python3", root._configDir + "/scripts/apply-theme.py", "--json", "env"]
        if (!Notifications.fullscreenActive) args.push("--reload")
        _apps.environment = { "FLAWED_THEME_JSON": json }
        _apps.exec(args)
    }

    // Turning "Theme apps" off removes the generated Hyprland scheme cache and
    // restores the GTK/foot/Qt files from the applier's backups, so the static
    // scheme/current.lua wins again at the next login (and now, when no
    // fullscreen window is in the way).
    function _clearApps(): void {
        if (_apps.running) { root._clearPending = true; return }
        root._appsPending = ""
        const args = ["python3", root._configDir + "/scripts/apply-theme.py", "--clear"]
        if (!Notifications.fullscreenActive) args.push("--reload")
        _apps.exec(args)
    }

    function _flush(): void {
        if (!root._want) return
        if (_proc.running) return
        if (!root._wantForce && !ShellSettings.matugenAuto) {
            root._want = false
            return
        }
        if (SystemTools.ready && !SystemTools.hasMatugen) {
            root._want = false
            root.lastError = "matugen is not installed"
            return
        }
        const path = root._wantPath
        if (!path || path.length === 0) {
            root._want = false
            return
        }
        root._want = false
        root.busy = true
        root.lastError = ""
        _proc._path = path
        const p = root._preset()
        _proc.exec(["matugen", "image", path,
            "--json", "hex", "--type", p.type, "--prefer", p.prefer])
    }

    Timer {
        id: _debounce
        interval: 120
        repeat: false
        onTriggered: root._flush()
    }

    Process {
        id: _proc
        property string _path: ""
        stdout: StdioCollector { id: _out }
        onExited: (code) => {
            root.busy = false
            if (code !== 0) {
                root.lastError = "matugen exited " + code
                root._flush()
                return
            }
            const raw = (_out.text ?? "").trim()
            const brace = raw.indexOf("{")
            if (brace < 0) {
                root.lastError = "matugen returned no JSON"
                root._flush()
                return
            }
            const json = raw.substring(brace)
            MatugenColors.updateFromJson(json)
            root.lastPath = _proc._path
            root.generation++
            _cache.setText(json + "\n")
            root._applyApps(json)
            root._flush()
        }
    }

    Process {
        id: _apps
        stderr: StdioCollector { id: _appsErr }
        onExited: (code) => {
            if (code !== 0)
                root.lastError = (_appsErr.text || "theme applier failed").trim()
            if (root._clearPending) {
                root._clearPending = false
                root._clearApps()
                return
            }
            if (root._appsPending.length > 0) {
                const next = root._appsPending
                root._appsPending = ""
                root._applyApps(next)
            }
        }
    }

    // Cache the last palette so a restart paints correctly before matugen runs.
    FileView {
        id: _cache
        path: root._cacheFile
        atomicWrites: true
        blockWrites: true
        printErrors: false
        onLoaded: {
            const text = _cache.text()
            if (text && text.length > 0) MatugenColors.updateFromJson(text)
        }
    }

    Connections {
        target: ShellSettings
        function onWallpaperCurrentChanged() {
            root.request(ShellSettings.wallpaperCurrent, !ShellSettings.neutralTheme)
        }
        function onMatugenPaletteChanged() { root.refresh() }
        function onMatugenAutoChanged() { if (ShellSettings.matugenAuto) root.refresh() }
        function onNeutralThemeChanged() { if (!ShellSettings.neutralTheme) root.refresh() }
        function onThemeSystemAppsChanged() {
            if (ShellSettings.themeSystemApps) root.refresh()
            else root._clearApps()
        }
        function onReadyChanged() {
            if (ShellSettings.ready) {
                root.request(ShellSettings.wallpaperCurrent, !ShellSettings.neutralTheme)
                if (!ShellSettings.themeSystemApps) root._clearApps()
            }
        }
    }

    Connections {
        target: SystemTools
        function onReadyChanged() { if (SystemTools.ready && root._want) root._flush() }
    }

    // If settings already finished loading before the Connections above were
    // live, the ready signal is gone; kick the first generation here instead.
    Component.onCompleted: {
        if (ShellSettings.ready) {
            root.request(ShellSettings.wallpaperCurrent, !ShellSettings.neutralTheme)
            if (!ShellSettings.themeSystemApps) root._clearApps()
        }
    }

    // Referenced from shell.qml so the watcher arms at startup.
    readonly property bool armed: true

    // Scriptable palette control, matching the shell's other IPC targets.
    //   qs ipc -p ... call theme refresh
    //   qs ipc -p ... call theme palette vivid
    //   qs ipc -p ... call theme status
    IpcHandler {
        target: "theme"

        function refresh(): void { root.refresh() }

        function palette(name: string): void {
            if (["balanced", "vivid", "muted"].indexOf(name) >= 0)
                ShellSettings.matugenPalette = name
        }

        function status(): string {
            return JSON.stringify({
                busy: root.busy,
                palette: ShellSettings.matugenPalette,
                path: root.lastPath,
                error: root.lastError,
                generation: root.generation,
                colors: {
                    background: String(MatugenColors.background),
                    surface:    String(MatugenColors.surface),
                    accent:     String(MatugenColors.accent),
                    success:    String(MatugenColors.success),
                    warning:    String(MatugenColors.warning)
                }
            })
        }
    }
}
