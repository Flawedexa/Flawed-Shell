pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "../../config"
import "../../services"

// APPEARANCE · Night Light
// Split out of SettingsPage; `page` is the SettingsPage root and supplies
// _shownSection. Keeping each section in its own file stops the settings
// page from growing into one 2k-line component.
Column {
    id: root
    property var page
    width: parent.width
    spacing: 0
    visible: !!page && page._shownSection === "nightlight"

    SettingsCard {
        visible: NightLight.toolAvailable
        ToggleRow {
            glyph: "󰖙"; label: "Follow sun position"
            checked: ShellSettings.nightLightAuto
            onToggled: ShellSettings.nightLightAuto = !ShellSettings.nightLightAuto
        }
        SliderRow {
            glyph: "󰖚"; label: "Color temperature"
            enabled: !ShellSettings.nightLightAuto
            value: ShellSettings.nightLightTemp
            min: 1000; max: 6500; step: 100
            displayValue: ShellSettings.nightLightTemp + "K"
                        + (ShellSettings.nightLightAuto ? "  ·  auto " + NightLight.locationLabel : "")
            onChanged: (v) => { if (!ShellSettings.nightLightAuto) ShellSettings.nightLightTemp = v }
        }
    }
    HintText {
        visible: !NightLight.toolAvailable
        text: "hyprsunset is not installed."
    }
}
