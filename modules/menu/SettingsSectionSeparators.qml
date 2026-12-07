pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "../../config"
import "../../services"

// BAR · Separators
// Split out of SettingsPage; `page` is the SettingsPage root and supplies
// _shownSection. Keeping each section in its own file stops the settings
// page from growing into one 2k-line component.
Column {
    id: root
    property var page
    width: parent.width
    spacing: 0
    visible: !!page && page._shownSection === "separators"

    SettingsCard {
        ToggleRow {
            glyph: "󰡍"; label: "Compact spacing"
            description: "Tighter widget groups with separators only between groups"
            checked: ShellSettings.barCompact
            onToggled: ShellSettings.barCompact = !ShellSettings.barCompact
        }
        SelectRow {
            glyph: "󰻂"; label: "Separator"
            currentValue: ShellSettings.dotStyle
            model: [
                { value: "·",     label: "Dot ·"     },
                { value: "•",     label: "Bullet •"  },
                { value: "◦",     label: "Ring ◦"    },
                { value: "|",     label: "Pipe |"    },
                { value: "slash", label: "Slash /"   },
                { value: "line",  label: "Line │"    },
                { value: "none",  label: "None"      }
            ]
            onChosen: (v) => ShellSettings.dotStyle = v
        }
        ChoiceChipRow {
            glyph: "󰤼"; label: "Spacing"
            currentValue: ShellSettings.barSpacing
            model: [
                { value: 8,  label: "Tight"  },
                { value: 11, label: "Normal" },
                { value: 15, label: "Loose"  }
            ]
            onChosen: (v) => ShellSettings.barSpacing = v
        }
    }

    // No marks are drawn under "None", so the opacity control is moot.
    SectionLabel { label: "APPEARANCE"; visible: ShellSettings.dotStyle !== "none" }
    SettingsCard {
        visible: ShellSettings.dotStyle !== "none"
        SliderRow {
            glyph: ShellSettings.dotStyle === "line" ? "│"
                 : ShellSettings.dotStyle === "slash" ? "/"
                 : ShellSettings.dotStyle
            glyphColor: Theme.withAlpha(Theme.text, Math.max(0.35, ShellSettings.dotOpacity))
            label: "Separator opacity"
            value: ShellSettings.dotOpacity
            min: 0.10; max: 1.0; step: 0.05
            displayValue: Math.round(ShellSettings.dotOpacity * 100) + "%"
            onChanged: (v) => ShellSettings.dotOpacity = v
        }
    }
}
