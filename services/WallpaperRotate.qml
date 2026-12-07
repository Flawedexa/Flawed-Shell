pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Scheduled wallpaper rotation. Uses the same folder and application command as
// the wallpaper picker; changing wallpaperCurrent makes WallpaperTheme rebuild
// the palette, so the shell and system colours follow automatically.
Singleton {
    id: root

    readonly property bool armed: true
    property var    images: []
    property string lastError: ""

    readonly property int intervalMs: {
        switch (ShellSettings.wallpaperRotateInterval) {
        case "30m": return 30 * 60 * 1000
        case "6h":  return 6 * 60 * 60 * 1000
        case "24h": return 24 * 60 * 60 * 1000
        default:    return 60 * 60 * 1000
        }
    }

    function _scan(): void {
        if (_scanner.running) return
        const dir = ShellSettings.wallpaperDir
        if (!dir || dir.length === 0) { root.images = []; return }
        _scanner.exec(["bash", "-c",
            "d=\"" + dir + "\"; d=\"${d/#\\~/$HOME}\"; ls -1 \"$d\" 2>/dev/null | grep -iE '\\.(jpg|jpeg|png|gif|bmp|webp)$' | sort | while IFS= read -r f; do echo \"$d/$f\"; done"])
    }

    function _apply(path: string): void {
        ShellSettings.wallpaperCurrent = path
        const cmd = "awww img \"" + path + "\" 2>/dev/null || " +
            "swww img \"" + path + "\" 2>/dev/null || " +
            "(pkill -x swaybg 2>/dev/null; swaybg -i \"" + path + "\" -m fill &)"
        _setter.exec(["bash", "-c", cmd])
    }

    // Move to the next image in sorted order so a rotation cycles through the
    // folder instead of randomly repeating images.
    function advance(): void {
        if (root.images.length === 0) { root._scan(); return }
        const current = ShellSettings.wallpaperCurrent
        let index = root.images.indexOf(current)
        index = index < 0 ? 0 : (index + 1) % root.images.length
        root._apply(root.images[index])
    }

    Timer {
        id: _timer
        interval: root.intervalMs
        repeat: true
        running: ShellSettings.wallpaperRotate && ShellSettings.ready
        onTriggered: root.advance()
    }

    Process {
        id: _scanner
        stdout: StdioCollector { id: _scanOut }
        onExited: (code) => {
            if (code !== 0) {
                root.images = []
                root.lastError = "could not read " + ShellSettings.wallpaperDir
                return
            }
            root.lastError = ""
            root.images = (_scanOut.text || "")
                .split(/\r?\n/)
                .filter(line => line.trim().length > 0)
        }
    }

    Process {
        id: _setter
        stderr: StdioCollector { id: _setErr }
        onExited: (code) => {
            if (code !== 0)
                root.lastError = (_setErr.text || "could not set wallpaper").trim()
        }
    }

    Connections {
        target: ShellSettings
        function onWallpaperDirChanged() { root._scan() }
        function onWallpaperRotateChanged() {
            if (ShellSettings.wallpaperRotate) {
                root._scan()
                _timer.restart()
            }
        }
        function onReadyChanged() {
            if (ShellSettings.ready) root._scan()
        }
    }

    Component.onCompleted: root._scan()

    // Scriptable control for debugging and the occasional manual skip.
    //   qs ipc -p ... call wallpaper next
    //   qs ipc -p ... call wallpaper status
    IpcHandler {
        target: "wallpaper"

        function next(): void { root.advance() }

        function set(path: string): void {
            if (path.length > 0) root._apply(path)
        }

        function status(): string {
            return JSON.stringify({
                rotate: ShellSettings.wallpaperRotate,
                interval: ShellSettings.wallpaperRotateInterval,
                count: root.images.length,
                current: ShellSettings.wallpaperCurrent,
                error: root.lastError
            })
        }
    }
}
