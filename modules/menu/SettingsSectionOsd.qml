pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "../../config"
import "../../services"

// NOTIFICATIONS · OSD
// Split out of SettingsPage; `page` is the SettingsPage root and supplies
// _shownSection. Keeping each section in its own file stops the settings
// page from growing into one 2k-line component.
Column {
    id: root
    property var page
    width: parent.width
    spacing: 0
    visible: !!page && page._shownSection === "osd"

    SettingsCard {
        ToggleRow {
            glyph: "󱀅"; label: "Show OSD"
            checked: ShellSettings.osdEnabled
            onToggled: ShellSettings.osdEnabled = !ShellSettings.osdEnabled
        }
        // Mode: bar-inline vs floating. When floating, the island
        // layout is the default surface; the pill stack is the
        // alternative.
        ToggleRow {
            glyph: "󰀱"; label: "Show in bar"
            description: "Uses the overlay monitor's bar center instead of a floating OSD"
            enabled: ShellSettings.osdEnabled
            checked: ShellSettings.osdBarIntegrated
            onToggled: ShellSettings.osdBarIntegrated = !ShellSettings.osdBarIntegrated
        }
        ToggleRow {
            glyph: "󰍜"; label: "Island layout"
            description: "One morphing top-center capsule that grows as OSD entries arrive"
            enabled: ShellSettings.osdEnabled && !ShellSettings.osdBarIntegrated
            checked: ShellSettings.osdIsland
            onToggled: ShellSettings.osdIsland = !ShellSettings.osdIsland
            dependsNote: ShellSettings.osdBarIntegrated ? "Floating mode only" : ""
        }
        ToggleRow {
            glyph: "󰝚"; label: "Track changes"
            description: "Show the island when the playing track changes"
            enabled: ShellSettings.osdEnabled && ShellSettings.osdIsland && !ShellSettings.osdBarIntegrated
            checked: ShellSettings.osdMediaTrack
            onToggled: ShellSettings.osdMediaTrack = !ShellSettings.osdMediaTrack
        }
        ToggleRow {
            glyph: "󰋩"; label: "Compact track card"
            description: "Cover and title only; hide the artist and progress line"
            enabled: ShellSettings.osdEnabled && ShellSettings.osdIsland && !ShellSettings.osdBarIntegrated
            checked: ShellSettings.osdMediaCompact
            onToggled: ShellSettings.osdMediaCompact = !ShellSettings.osdMediaCompact
        }
        ToggleRow {
            glyph: "󰖲"; label: "Match bar shape"
            enabled: ShellSettings.osdEnabled && !ShellSettings.osdBarIntegrated
                && !ShellSettings.osdIsland
            checked: ShellSettings.osdMatchBar
            onToggled: ShellSettings.osdMatchBar = !ShellSettings.osdMatchBar
            description: "Pill takes the bar's height and corner radius"
            dependsNote: ShellSettings.osdEnabled
                ? ((ShellSettings.osdIsland && !ShellSettings.osdBarIntegrated)
                    ? "Island has its own shape" : "Pill only")
                : ""
        }
        ChoiceChipRow {
            glyph: "󰔛"; label: "Dismiss after"
            enabled: ShellSettings.osdEnabled
            currentValue: ShellSettings.osdTimeout
            model: [
                { value: 1000, label: "1s" },
                { value: 2000, label: "2s" },
                { value: 3000, label: "3s" },
                { value: 5000, label: "5s" }
            ]
            onChosen: (v) => ShellSettings.osdTimeout = v
        }
        ChoiceChipRow {
            glyph: "󰒓"; label: "Show for"
            enabled: ShellSettings.osdEnabled
            currentValue: ShellSettings.osdKindFilter
            model: [
                { value: "both",       glyph: "󰓎", label: "Both" },
                { value: "volume",     glyph: "󰕾", label: "Vol"  },
                { value: "brightness", glyph: "󰃟", label: "Brt"  }
            ]
            onChosen: (v) => ShellSettings.osdKindFilter = v
        }
    }

    SectionLabel { label: "VOLUME" }
    SettingsCard {
        ToggleRow {
            glyph: "󰓎"; label: "Volume emphasis"
            description: "Warm tint and a soft shimmer as volume nears maximum"
            enabled: ShellSettings.osdEnabled
            checked: ShellSettings.osdVolumeTint
            onToggled: ShellSettings.osdVolumeTint = !ShellSettings.osdVolumeTint
        }
    }
}
