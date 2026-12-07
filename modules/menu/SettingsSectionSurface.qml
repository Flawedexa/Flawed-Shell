pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "../../config"
import "../../services"

// BAR · Surface
// Split out of SettingsPage; `page` is the SettingsPage root and supplies
// _shownSection. Keeping each section in its own file stops the settings
// page from growing into one 2k-line component.
Column {
    id: root
    property var page
    width: parent.width
    spacing: 0
    visible: !!page && page._shownSection === "surface"

    SettingsCard {
        ChoiceChipRow {
            glyph: "󰍹"; label: "Position"
            currentValue: ShellSettings.barPosition
            model: [
                { value: "top",    label: "Top"    },
                { value: "bottom", label: "Bottom" }
            ]
            onChosen: (v) => ShellSettings.barPosition = v
        }
        ChoiceChipRow {
            glyph: "󰲏"; label: "Height"
            currentValue: ShellSettings.barHeight
            model: [
                { value: 28, label: "Compact" },
                { value: 36, label: "Normal"  },
                { value: 44, label: "Tall"    }
            ]
            onChosen: (v) => ShellSettings.barHeight = v
        }
        SliderRow {
            glyph: "󰗌"; label: "Opacity"
            value: ShellSettings.barOpacity
            min: 0.4; max: 1.0; step: 0.02
            displayValue: Math.round(ShellSettings.barOpacity * 100) + "%"
            onChanged: (v) => ShellSettings.barOpacity = v
        }
        ToggleRow {
            glyph: "󰖌"; label: "Blur behind"
            description: "Makes bar more transparent — compositor blur shows through if enabled"
            checked: ShellSettings.panelBlur
            onToggled: ShellSettings.panelBlur = !ShellSettings.panelBlur
        }
        CollapsibleSection {
            expanded: ShellSettings.panelBlur
            SliderRow {
                glyph: "󰖌"; label: "Blur strength"
                value: ShellSettings.panelBlurStrength
                min: 0.1; max: 1.0; step: 0.05
                displayValue: Math.round(ShellSettings.panelBlurStrength * 100) + "%"
                onChanged: (v) => ShellSettings.panelBlurStrength = v
            }
        }
        ToggleRow {
            glyph: "󰊓"; label: "Hide in fullscreen"
            description: "Releases the bar and its reserved space while a fullscreen window is active"
            checked: ShellSettings.barAutoHideFullscreen
            onToggled: ShellSettings.barAutoHideFullscreen = !ShellSettings.barAutoHideFullscreen
        }
    }

    SectionLabel { label: "FLOATING" }
    SettingsCard {
        ToggleRow {
            glyph: "󰖲"; label: "Floating bar"
            description: "Detached surface with reserved input only over the visible bar"
            checked: ShellSettings.barFloating
            onToggled: ShellSettings.barFloating = !ShellSettings.barFloating
        }
        CollapsibleSection {
            expanded: ShellSettings.barFloating
            SliderRow {
                glyph: "󰁌"; label: "Width"
                value: ShellSettings.barWidth
                min: 0.5; max: 1.0; step: 0.02
                displayValue: Math.round(ShellSettings.barWidth * 100) + "%"
                onChanged: (v) => ShellSettings.barWidth = v
            }
            ChoiceChipRow {
                glyph: "󰀁"; label: "Shape"
                currentValue: ShellSettings.barCornerStyle
                model: [
                    { value: "flat",  label: "Flat"  },
                    { value: "round", label: "Round" }
                ]
                onChosen: (v) => ShellSettings.barCornerStyle = v
            }
            CollapsibleSection {
                expanded: ShellSettings.barCornerStyle === "round"
                SliderRow {
                    glyph: "󱓻"; label: "Roundness"
                    value: ShellSettings.barRadius
                    min: 2; max: 28; step: 1
                    displayValue: ShellSettings.barRadius + "px"
                    onChanged: (v) => ShellSettings.barRadius = Math.round(v)
                }
            }
            ToggleRow {
                glyph: "󰘷"; label: "Shell shadows"
                checked: ShellSettings.barShadow
                onToggled: ShellSettings.barShadow = !ShellSettings.barShadow
            }
            CollapsibleSection {
                expanded: ShellSettings.barShadow
                SliderRow {
                    glyph: "󰔏"; label: "Shadow depth"
                    value: ShellSettings.barShadowStrength
                    min: 0.3; max: 2.0; step: 0.1
                    displayValue: Math.round(ShellSettings.barShadowStrength * 100) + "%"
                    onChanged: (v) => ShellSettings.barShadowStrength = v
                }
            }
        }
    }
}
