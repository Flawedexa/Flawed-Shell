pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "../../config"
import "../../services"

// BAR · Underline
// Split out of SettingsPage; `page` is the SettingsPage root and supplies
// _shownSection. Keeping each section in its own file stops the settings
// page from growing into one 2k-line component.
Column {
    id: root
    property var page
    width: parent.width
    spacing: 0
    visible: !!page && page._shownSection === "underline"
    readonly property string _underlineScreenshotStyle:
        !ShellSettings.underlineScreenshotGlow ? "off"
        : ShellSettings.screenshotGlowSweep ? "sweep"
        : "flash"

    function _setUnderlineScreenshotStyle(style) {
        ShellSettings.underlineScreenshotGlow = style !== "off"
        ShellSettings.screenshotGlowSweep = style === "sweep"
    }

    readonly property bool _underlineEnabled:
        ShellSettings.barBorderVisible || ShellSettings.underlineGlow
    property string _lastUnderlineStyle:
        ShellSettings.underlineGlow ? "glow" : "static"
    readonly property string _underlineStyle:
        ShellSettings.underlineGlow ? "glow" : "static"

    function _setUnderlineEnabled(enabled) {
        if (!enabled) {
            root._lastUnderlineStyle = root._underlineStyle
            ShellSettings.barBorderVisible = false
            ShellSettings.underlineGlow = false
            return
        }
        root._setUnderlineStyle(root._lastUnderlineStyle)
    }

    function _setUnderlineStyle(style) {
        root._lastUnderlineStyle = style
        ShellSettings.barBorderVisible = style === "static"
        ShellSettings.underlineGlow = style === "glow"
        if (style === "glow" && !ShellSettings.underlineIdleGlow
                && !ShellSettings.underlineNotifGlow
                && !ShellSettings.underlineBattGlow
                && !ShellSettings.underlineNetGlow
                && !ShellSettings.underlineTempGlow
                && !ShellSettings.underlineScreenshotGlow) {
            ShellSettings.underlineNotifGlow = true
            ShellSettings.underlineNetGlow = true
        }
    }

    readonly property string _underlineBrightness: {
        const v = ShellSettings.underlineGlow
            ? ShellSettings.glowStrength : ShellSettings.barLineStrength
        return v < 0.9 ? "soft" : v > 1.2 ? "bright" : "normal"
    }

    function _setUnderlineBrightness(level) {
        const n = level === "soft" ? 0.7 : level === "bright" ? 1.4 : 1.0
        if (ShellSettings.underlineGlow) {
            ShellSettings.glowStrength = n
            ShellSettings.activeGlowStrength = level === "soft" ? 0.65 : level === "bright" ? 1.0 : 0.85
        } else {
            ShellSettings.barLineStrength = n
        }
    }


    SettingsCard {
        ToggleRow {
            glyph: "󰍴"; label: "Underline"
            checked: root._underlineEnabled
            onToggled: root._setUnderlineEnabled(!root._underlineEnabled)
        }
        CollapsibleSection {
            expanded: root._underlineEnabled
            ChoiceChipRow {
                glyph: "󰒓"; label: "Mode"
                currentValue: root._underlineStyle
                model: [
                    { value: "static", label: "Line" },
                    { value: "glow",   label: "Reactive" }
                ]
                onChosen: (v) => root._setUnderlineStyle(v)
            }
            ChoiceChipRow {
                glyph: "󰃠"
                label: ShellSettings.underlineGlow ? "Glow strength" : "Line strength"
                currentValue: root._underlineBrightness
                model: [
                    { value: "soft",   label: "Low" },
                    { value: "normal", label: "Med" },
                    { value: "bright", label: "High" }
                ]
                onChosen: (v) => root._setUnderlineBrightness(v)
            }
            CollapsibleSection {
                expanded: ShellSettings.underlineGlow
                ToggleRow {
                    glyph: "󰊠"; label: "Ambient glow"
                    checked: ShellSettings.underlineIdleGlow
                    onToggled: ShellSettings.underlineIdleGlow = !ShellSettings.underlineIdleGlow
                }
            }
        }
    }

    CollapsibleSection {
        expanded: ShellSettings.underlineGlow
        Loader {
            width: parent.width
            active: ShellSettings.underlineGlow || parent.height > 0.5
            height: item ? item.implicitHeight : 0
            sourceComponent: Component {
                Column {
                    width: parent.width
                    SectionLabel { label: "EVENTS" }
                    SettingsCard {
                        ToggleRow {
                            glyph: "󰂚"; label: "Notifications"
                            checked: ShellSettings.underlineNotifGlow
                            onToggled: ShellSettings.underlineNotifGlow = !ShellSettings.underlineNotifGlow
                        }
                        ToggleRow {
                            glyph: "󰤭"; label: "Network disconnect"
                            checked: ShellSettings.underlineNetGlow
                            onToggled: ShellSettings.underlineNetGlow = !ShellSettings.underlineNetGlow
                        }
                        ToggleRow {
                            glyph: "󱃍"; label: "Battery low"
                            checked: ShellSettings.underlineBattGlow
                            onToggled: ShellSettings.underlineBattGlow = !ShellSettings.underlineBattGlow
                        }
                        ToggleRow {
                            glyph: "󰔏"; label: "Temperature"
                            checked: ShellSettings.underlineTempGlow
                            onToggled: ShellSettings.underlineTempGlow = !ShellSettings.underlineTempGlow
                        }
                        ChoiceChipRow {
                            glyph: "󰄀"; label: "Screenshots"
                            enabled: SystemTools.hasInotifywait
                            currentValue: root._underlineScreenshotStyle
                            model: [
                                { value: "off",   label: "Off" },
                                { value: "flash", label: "Flash" },
                                { value: "sweep", label: "Sweep" }
                            ]
                            onChosen: (v) => root._setUnderlineScreenshotStyle(v)
                        }
                        HintText {
                            visible: !SystemTools.hasInotifywait
                            text: "Screenshot feedback needs inotify-tools."
                        }
                    }
                }
            }
        }
    }
}
