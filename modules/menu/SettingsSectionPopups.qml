pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "../../config"
import "../../services"

// NOTIFICATIONS · Popups
// Split out of SettingsPage; `page` is the SettingsPage root and supplies
// _shownSection. Keeping each section in its own file stops the settings
// page from growing into one 2k-line component.
Column {
    id: root
    property var page
    width: parent.width
    spacing: 0
    visible: !!page && page._shownSection === "popups"

    SettingsCard {
        ToggleRow {
            glyph: "󰂚"; label: "Popup notifications"
            checked: ShellSettings.notifPopupEnabled
            onToggled: ShellSettings.notifPopupEnabled = !ShellSettings.notifPopupEnabled
        }
        ToggleRow {
            glyph: "󰊓"; label: "Hide in fullscreen"
            enabled: ShellSettings.notifPopupEnabled
            checked: ShellSettings.notifFullscreenSilence
            onToggled: ShellSettings.notifFullscreenSilence = !ShellSettings.notifFullscreenSilence
        }
    }

    SectionLabel { label: "DISPLAY" }
    SettingsCard {
        ChoiceChipRow {
            glyph: "󰔛"; label: "Dismiss after"
            enabled: ShellSettings.notifPopupEnabled
            currentValue: ShellSettings.notifDefaultTimeout
            model: [
                { value: 3000,  label: "3s"  },
                { value: 5000,  label: "5s"  },
                { value: 10000, label: "10s" },
                { value: 15000, label: "15s" }
            ]
            onChosen: (v) => ShellSettings.notifDefaultTimeout = v
        }
        ChoiceChipRow {
            glyph: "󰍹"; label: "Position"
            enabled: ShellSettings.notifPopupEnabled
            currentValue: ShellSettings.notifPosition
            model: [
                { value: "top-left",   label: "Left"   },
                { value: "top-center", label: "Center" },
                { value: "top-right",  label: "Right"  }
            ]
            onChosen: (v) => ShellSettings.notifPosition = v
        }
        ChoiceChipRow {
            glyph: "󰽘"; label: "Max shown"
            enabled: ShellSettings.notifPopupEnabled
            currentValue: ShellSettings.notifMaxVisible
            model: [
                { value: 3, label: "3"   },
                { value: 5, label: "5"   },
                { value: 0, label: "All" }
            ]
            onChosen: (v) => ShellSettings.notifMaxVisible = v
        }
    }
}
