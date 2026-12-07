pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "../../config"
import "../../services"

// WIDGETS · Indicators
// Split out of SettingsPage; `page` is the SettingsPage root and supplies
// _shownSection. Keeping each section in its own file stops the settings
// page from growing into one 2k-line component.
Column {
    id: root
    property var page
    width: parent.width
    spacing: 0
    visible: !!page && page._shownSection === "indicators"

    SettingsCard {
        ToggleRow {
            glyph: "󰦩"; label: "Window title"
            checked: ShellSettings.showWindowTitle
            onToggled: ShellSettings.showWindowTitle = !ShellSettings.showWindowTitle
        }
        CollapsibleSection {
            expanded: ShellSettings.showWindowTitle
            ToggleRow {
                glyph: "󰀻"; label: "App name"
                checked: ShellSettings.showWindowTitleApp
                onToggled: ShellSettings.showWindowTitleApp = !ShellSettings.showWindowTitleApp
            }
        }
    }

    SectionLabel { label: "INTERACTION" }
    SettingsCard {
        ToggleRow {
            glyph: "󰍽"; label: "Hover highlight"
            checked: ShellSettings.barHoverHighlight
            onToggled: ShellSettings.barHoverHighlight = !ShellSettings.barHoverHighlight
        }
        ToggleRow {
            glyph: "󰈈"; label: "Show values on hover"
            checked: ShellSettings.valuesOnHover
            onToggled: ShellSettings.valuesOnHover = !ShellSettings.valuesOnHover
        }
        ToggleRow {
            glyph: "󰇘"; label: "Tray hover labels"
            checked: ShellSettings.trayHoverLabels
            onToggled: ShellSettings.trayHoverLabels = !ShellSettings.trayHoverLabels
        }
    }

    SectionLabel { label: "WIDGETS" }
    Loader {
        width: parent.width
        active: page._shownSection === "indicators"
        height: item ? item.implicitHeight : 0
        sourceComponent: Component {
            DraggableWidgetList { width: parent.width }
        }
    }
    Item { width: 1; height: 16 }
}
