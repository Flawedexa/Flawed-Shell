pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

// Central session state that several services react to: whether a fullscreen
// window is focused, whether the menu is open, and which media player is
// currently active. Keeping the fullscreen watcher here means it runs once and
// every consumer (bar, OSD, notifications, cava) agrees on the same answer
// instead of each service probing Hyprland separately.
Singleton {
    id: root

    // ── Fullscreen ──────────────────────────────────────────────────────────
    property bool _fullscreenActive: false
    readonly property bool fullscreenActive: _fullscreenActive

    // Only watch Hyprland while something actually reacts to fullscreen.
    readonly property bool fullscreenWatchWanted:
        ShellSettings.notifFullscreenSilence
        || (ShellSettings.mediaVisualizerPauseFullscreen && ShellSettings.mediaProgress)
        || ShellSettings.osdEnabled
        || ShellSettings.barAutoHideFullscreen

    Connections {
        target: Hyprland
        enabled: root.fullscreenWatchWanted
        function onRawEvent(event) {
            const n = event.name
            if (n === "fullscreen" || n === "activewindow" || n === "workspace"
                || n === "focusedmon" || n === "closewindow")
                _fsRefresh.restart()
        }
    }
    Timer {
        id: _fsRefresh
        interval: 100
        onTriggered: {
            // refreshToplevels() is asynchronous, so reading lastIpcObject in
            // the same tick sees the previous window and leaves this one event
            // behind. Ask hyprctl directly when it is available.
            if (SystemTools.ready && SystemTools.hasHyprctl) {
                if (!_fsProc.running)
                    _fsProc.exec(["hyprctl", "activewindow", "-j"])
            } else {
                Hyprland.refreshToplevels()
                const o = Hyprland.activeToplevel ? Hyprland.activeToplevel.lastIpcObject : null
                root._fullscreenActive = !!(o && o.fullscreen)
            }
        }
    }
    Process {
        id: _fsProc
        stdout: StdioCollector { id: _fsOut }
        onExited: (code) => {
            if (code !== 0) return
            try {
                const o = JSON.parse(_fsOut.text || "{}")
                root._fullscreenActive = !!(o && o.fullscreen)
            } catch (e) {
                // keep the last known state
            }
        }
    }
    Connections {
        target: SystemTools
        function onReadyChanged() {
            // The startup probe may have run before hyprctl was detected.
            if (SystemTools.ready && root.fullscreenWatchWanted)
                _fsRefresh.restart()
        }
    }
    onFullscreenWatchWantedChanged: {
        if (fullscreenWatchWanted) {
            _fsRefresh.restart()
        } else {
            _fsRefresh.stop()
            _fullscreenActive = false
        }
    }

    // ── Menu ────────────────────────────────────────────────────────────────
    // The menu's own state lives in MenuState; expose it here so services that
    // already depend on session state don't need a second singleton import.
    readonly property bool menuOpen: MenuState.open

    // ── Media ───────────────────────────────────────────────────────────────
    // Media is the single selector for the active MPRIS player; it publishes
    // that choice here so consumers can ask whether media is active without
    // creating a Media <-> SessionState dependency cycle.
    property var activePlayer: null
    readonly property bool mediaActive: activePlayer !== null
    readonly property bool mediaPlaying: activePlayer ? activePlayer.isPlaying : false
}
