pragma Singleton

import QtQuick
import Quickshell

Singleton {
    id: root
    property bool open:    false
    property real anchorX: 10    // screen X of the trigger point; set before calling toggle()
    property var  triggerScreen: null  // ShellScreen the menu was opened from; null → focused
    property int  activeTab: 0

    // Settings detail-pane selection. Lives here (not in the page) so the rail's
    // SettingsNav drives it and SettingsPage reads it — they're separate items now.
    property string settingsSection: "theme"

    readonly property var settingsTree: [
        { glyph: "󰉦", label: "Appearance", children: [
            { glyph: "󰉦", label: "Theme",       section: "theme",      keywords: "accent colour color wallpaper matugen base tone neutral source" },
            { glyph: "󱖲", label: "Motion",      section: "motion",     keywords: "animation animations reduce motion speed transitions" },
            { glyph: "󰖙", label: "Night Light", section: "nightlight", keywords: "night light temperature kelvin hyprsunset blue warm auto" }
        ]},
        { glyph: "󰕮", label: "Bar", children: [
            { glyph: "󰍹", label: "Surface",    section: "surface",    keywords: "bar height width opacity radius corner floating shadow blur panel position" },
            { glyph: "󰻂", label: "Separators", section: "separators", keywords: "bar spacing dots dot style compact dividers gaps" },
            { glyph: "󰍴", label: "Underline",  section: "underline",  keywords: "glow border line strength highlight screenshot notifications battery network temperature" }
        ]},
        { glyph: "󰀻", label: "Widgets", children: [
            { glyph: "󰅐", label: "Clock",      section: "clock",      keywords: "clock date seconds 12 hour time" },
            { glyph: "󰕰", label: "Workspaces", section: "workspaces", keywords: "workspace workspaces numbers roman icons scroll pulse marker opacity" },
            { glyph: "󰝚", label: "Media",      section: "media",      keywords: "media player visualizer progress widget format cava" },
            { glyph: "󰈈", label: "Indicators", section: "indicators", keywords: "indicators battery network volume brightness tray updates status" }
        ]},
        { glyph: "󰂚", label: "Notifications", children: [
            { glyph: "󰂚", label: "Popups",   section: "popups",   keywords: "notifications popup popups position timeout fullscreen visible" },
            { glyph: "󱀅", label: "OSD",      section: "osd",      keywords: "osd overlay volume brightness timeout tint charged bar integrated" },
            { glyph: "󰀦", label: "Warnings", section: "warnings", keywords: "battery temperature alerts warnings thresholds low critical" }
        ]},
        { glyph: "󰒓", label: "System", children: [
            { glyph: "󰢻", label: "General", section: "system",  keywords: "scale font family username user monitors bar export import backup reset" },
            { glyph: "󰚰", label: "Updates", section: "updates", keywords: "updates update package shell version check" }
        ]}
    ]

    readonly property var _flatSections: {
        const out = []
        for (let i = 0; i < settingsTree.length; i++) {
            const it = settingsTree[i]
            if (it.children) for (let j = 0; j < it.children.length; j++) out.push(it.children[j].section)
            else out.push(it.section)
        }
        return out
    }

    function setSettingsSection(s: string): void {
        if (s !== settingsSection) settingsSection = s
    }
    function stepSettingsSection(delta: int): void {
        const idx = _flatSections.indexOf(settingsSection)
        if (idx < 0) return
        const next = Math.max(0, Math.min(_flatSections.length - 1, idx + delta))
        if (next !== idx) settingsSection = _flatSections[next]
    }

    // Lets pages ask the menu to switch tabs (0 Home, 1 Settings, 2 Recent)
    // without holding a reference to the panel.
    signal tabRequested(int index)
    // Held when the request arrives before MenuWindow exists (menu was closed),
    // then consumed on construction.
    property int pendingTab: -1

    function toggleAt(x: real, screen): void {
        anchorX = x
        triggerScreen = screen ?? null
        open = !open
        if (!open) triggerScreen = null
    }
    function close():               void { triggerScreen = null; if (open) open = false }
    function showTab(index: int):   void {
        pendingTab = index
        if (!open) open = true
        tabRequested(index)
    }
}
