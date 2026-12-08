pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "../../config"
import "../../services"

// WIDGETS · Media
// Split out of SettingsPage; `page` is the SettingsPage root and supplies
// _shownSection. Keeping each section in its own file stops the settings
// page from growing into one 2k-line component.
Column {
    id: root
    property var page
    width: parent.width
    spacing: 0
    visible: !!page && page._shownSection === "media"

    SettingsCard {
        ToggleRow {
            glyph: "󰎇"; label: "Show artist + title"
            checked: ShellSettings.mediaWidgetFormat === "artist-title"
            onToggled: ShellSettings.mediaWidgetFormat = (ShellSettings.mediaWidgetFormat === "artist-title" ? "title" : "artist-title")
        }
        ToggleRow {
            glyph: "󰐊"; label: "Playback helper"
            description: "Adds a play state glyph and track progress to the bar media widget"
            checked: ShellSettings.mediaWidgetHelper
            onToggled: ShellSettings.mediaWidgetHelper = !ShellSettings.mediaWidgetHelper
        }
        ToggleRow {
            glyph: "󰝚"; label: "Album art"
            description: "Show the track cover before the media title"
            checked: ShellSettings.mediaWidgetArt
            onToggled: ShellSettings.mediaWidgetArt = !ShellSettings.mediaWidgetArt
        }
        ToggleRow {
            glyph: "󰎆"; label: "Synced lyrics"
            description: "Fetch lyrics from LRCLIB and follow the current line in the media popup"
            checked: ShellSettings.mediaLyrics
            onToggled: ShellSettings.mediaLyrics = !ShellSettings.mediaLyrics
        }
    }

    SectionLabel { label: "VISUALIZER" }
    SettingsCard {
        ToggleRow {
            glyph: "󰱐"; label: "Audio visualizer"; badge: "cava"
            description: "Starts cava only while media is playing and the visualizer is visible"
            checked: ShellSettings.mediaProgress
            onToggled: ShellSettings.mediaProgress = !ShellSettings.mediaProgress
            available: !SystemTools.ready || SystemTools.hasCava
            dependsNote: SystemTools.ready ? "cava missing" : "Checking"
        }
        CollapsibleSection {
            expanded: ShellSettings.mediaProgress && SystemTools.hasCava
            ChoiceChipRow {
                glyph: "󰓅"; label: "Preset"
                currentValue: ShellSettings.mediaVisualizerPreset
                model: [
                    { value: "eco",      label: "Eco" },
                    { value: "balanced", label: "Bal" },
                    { value: "smooth",   label: "Smooth" }
                ]
                onChosen: (v) => ShellSettings.mediaVisualizerPreset = v
            }
            ChoiceChipRow {
                glyph: "󰝚"; label: "Shape"
                currentValue: ShellSettings.mediaVisualizerStyle
                model: [
                    { value: "wave",  label: "Wave" },
                    { value: "bars",  label: "Bars" },
                    { value: "pulse", label: "Pulse" }
                ]
                onChosen: (v) => ShellSettings.mediaVisualizerStyle = v
            }
            SliderRow {
                glyph: "󰓃"; label: "Intensity"
                value: ShellSettings.mediaVisualizerIntensity
                min: 0.55; max: 1.65; step: 0.05
                displayValue: Math.round(ShellSettings.mediaVisualizerIntensity * 100) + "%"
                onChanged: (v) => ShellSettings.mediaVisualizerIntensity = v
            }
            ToggleRow {
                glyph: "󰊓"; label: "Pause in fullscreen"
                description: "Stops cava while a fullscreen window is active"
                checked: ShellSettings.mediaVisualizerPauseFullscreen
                onToggled: ShellSettings.mediaVisualizerPauseFullscreen = !ShellSettings.mediaVisualizerPauseFullscreen
            }
        }
    }
}
