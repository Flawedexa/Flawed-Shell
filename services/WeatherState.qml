pragma Singleton

import QtQuick
import Quickshell

// Placement state for the bar weather forecast popup. Mirrors MediaState so
// the bar widget never reaches into the popup window directly.
Singleton {
    id: root

    property bool open: false
    property real anchorX: 0
    property var  triggerScreen: null

    function toggleAt(x: real, screen): void {
        if (open) { close(); return }
        anchorX = x
        if (screen) triggerScreen = screen
        open = true
    }
    function close(): void {
        if (open) open = false
        triggerScreen = null
    }
}
