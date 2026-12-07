pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "../../config"
import "../../services"

// NOTIFICATIONS · Warnings
// Split out of SettingsPage; `page` is the SettingsPage root and supplies
// _shownSection. Keeping each section in its own file stops the settings
// page from growing into one 2k-line component.
Column {
    id: root
    property var page
    width: parent.width
    spacing: 0
    visible: !!page && page._shownSection === "warnings"
    readonly property string _battAlertMode: {
        const o = ShellSettings.osdBatteryWarn
        const g = ShellSettings.underlineBattGlow && ShellSettings.underlineGlow
        return o && g ? "both" : o ? "osd" : g ? "glow" : "off"
    }
    function _setBattAlert(v) {
        ShellSettings.osdBatteryWarn = (v === "osd" || v === "both")
        ShellSettings.underlineBattGlow = (v === "glow" || v === "both")
    }

    readonly property string _tempAlertMode: {
        const o = ShellSettings.osdTempWarn
        const g = ShellSettings.underlineTempGlow && ShellSettings.underlineGlow
        return o && g ? "both" : o ? "osd" : g ? "glow" : "off"
    }
    function _setTempAlert(v) {
        ShellSettings.osdTempWarn = (v === "osd" || v === "both")
        ShellSettings.underlineTempGlow = (v === "glow" || v === "both")
    }

    readonly property var _alertChipModel: ShellSettings.underlineGlow
        ? [
            { value: "off",  label: "Off"  },
            { value: "osd",  label: "OSD"  },
            { value: "glow", label: "Glow" },
            { value: "both", label: "Both" }
        ]
        : [
            { value: "off", label: "Off" },
            { value: "osd", label: "OSD" }
          ]


    SectionLabel { label: "BATTERY"; first: true }
    SettingsCard {
        ChoiceChipRow {
            glyph: "󱟢"; label: "Low battery alert"
            currentValue: root._battAlertMode
            model: root._alertChipModel
            onChosen: (v) => root._setBattAlert(v)
        }
        CollapsibleSection {
            expanded: root._battAlertMode !== "off"
            SliderRow {
                glyph: "󱟢"; label: "Alert below"
                value: ShellSettings.batteryLowThreshold
                min: 5; max: 50; step: 5
                displayValue: ShellSettings.batteryLowThreshold + "%"
                onChanged: (v) => ShellSettings.batteryLowThreshold = v
                glyphColor: Battery.critical ? Theme.error : (Battery.low ? Theme.warning : Theme.withAlpha(Theme.subtext, 0.85))
            }
            HintText { text: "Escalates to critical at " + Math.max(5, Math.round(ShellSettings.batteryLowThreshold / 2)) + "%." }
        }
        ToggleRow {
            glyph: "󰂄"; label: "Fully-charged alert"
            enabled: ShellSettings.osdEnabled && Battery.available
            available: Battery.available
            checked: ShellSettings.osdChargedNotify
            onToggled: ShellSettings.osdChargedNotify = !ShellSettings.osdChargedNotify
            dependsNote: !Battery.available ? "No battery" : "OSD off"
        }
    }

    SectionLabel { label: "CPU TEMPERATURE" }
    SettingsCard {
        ChoiceChipRow {
            glyph: "󰔏"; label: "High temp alert"
            currentValue: root._tempAlertMode
            model: root._alertChipModel
            onChosen: (v) => root._setTempAlert(v)
        }
        CollapsibleSection {
            expanded: root._tempAlertMode !== "off"
            SliderRow {
                glyph: "󰔏"; label: "Alert above"
                value: ShellSettings.tempHotThreshold
                min: 70; max: 105; step: 5
                displayValue: ShellSettings.tempHotThreshold + "°"
                onChanged: (v) => ShellSettings.tempHotThreshold = v
                glyphColor: CpuTemp.critical ? Theme.error : (CpuTemp.hot ? Theme.warning : Theme.withAlpha(Theme.subtext, 0.85))
            }
            HintText { text: "Escalates to critical at " + (ShellSettings.tempHotThreshold + 8) + "°." }
        }
    }

    CollapsibleSection {
        expanded: ShellSettings.osdBatteryWarn || ShellSettings.osdTempWarn
        Loader {
            width: parent.width
            active: ShellSettings.osdBatteryWarn || ShellSettings.osdTempWarn || parent.height > 0.5
            height: item ? item.implicitHeight : 0
            sourceComponent: Component {
                Column {
                    width: parent.width
                    SectionLabel { label: "ALERTS" }
                    SettingsCard {
                        ChoiceChipRow {
                            glyph: "󰀦"; label: "Auto-dismiss"
                            currentValue: ShellSettings.sysAlertTimeout
                            model: [
                                { value: 5000,  label: "5s"   },
                                { value: 10000, label: "10s"  },
                                { value: 20000, label: "20s"  },
                                { value: 0,     label: "Stay" }
                            ]
                            onChosen: (v) => ShellSettings.sysAlertTimeout = v
                        }
                    }
                }
            }
        }
    }
}
