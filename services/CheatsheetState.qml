pragma Singleton

import QtQuick
import Quickshell

// Open/anchor state for the keybind cheatsheet popup. Mirrors ClipboardState.
Singleton {
    id: root

    property bool open: false
    property real anchorX: 0
    property var  triggerScreen: null

    function toggleAt(x: real, screen): void {
        if (open) { close(); return }
        anchorX = x
        triggerScreen = screen ?? null
        open = true
    }
    function close(): void { if (open) open = false; triggerScreen = null }
}
