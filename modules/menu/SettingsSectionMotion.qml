pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "../../config"
import "../../services"

// APPEARANCE · Motion
// Split out of SettingsPage; `page` is the SettingsPage root and supplies
// _shownSection. Keeping each section in its own file stops the settings
// page from growing into one 2k-line component.
Column {
    id: root
    property var page
    width: parent.width
    spacing: 0
    visible: !!page && page._shownSection === "motion"

    SettingsCard {
        ToggleRow {
            glyph: "󱖳"; label: "Reduce motion"
            checked: ShellSettings.reduceMotion
            onToggled: ShellSettings.reduceMotion = !ShellSettings.reduceMotion
        }
    }
}
