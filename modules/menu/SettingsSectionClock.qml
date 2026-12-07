pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "../../config"
import "../../services"

// WIDGETS · Clock
// Split out of SettingsPage; `page` is the SettingsPage root and supplies
// _shownSection. Keeping each section in its own file stops the settings
// page from growing into one 2k-line component.
Column {
    id: root
    property var page
    width: parent.width
    spacing: 0
    visible: !!page && page._shownSection === "clock"

    SettingsCard {
        ChoiceChipRow {
            glyph: "󰃭"; label: "Date"
            currentValue: !ShellSettings.clockShowDate ? "off"
                          : ShellSettings.compactDate ? "compact" : "normal"
            model: [
                { value: "off",     label: "Off"     },
                { value: "normal",  label: "Normal"  },
                { value: "compact", label: "Compact" }
            ]
            onChosen: (v) => {
                ShellSettings.clockShowDate = v !== "off"
                ShellSettings.compactDate   = v === "compact"
            }
        }
        ChoiceChipRow {
            glyph: "󰔟"; label: "Time"
            currentValue: ShellSettings.clock12h ? "12h" : "24h"
            model: [
                { value: "24h", label: "24h" },
                { value: "12h", label: "12h" }
            ]
            onChosen: (v) => ShellSettings.clock12h = v === "12h"
        }
        ToggleRow {
            glyph: "󱑂"; label: "Seconds"
            checked: ShellSettings.showSeconds
            onToggled: ShellSettings.showSeconds = !ShellSettings.showSeconds
        }
    }
}
