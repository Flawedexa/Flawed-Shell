pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "../../config"
import "../../services"

// SYSTEM
// Split out of SettingsPage; `page` is the SettingsPage root and supplies
// _shownSection. Keeping each section in its own file stops the settings
// page from growing into one 2k-line component.
Column {
    id: root
    property var page
    width: parent.width
    spacing: 0
    visible: !!page && page._shownSection === "system"
    // Dynamically populated from fc-list; fallback list until process completes.
    property var _fontModel: [
        { value: "DejaVu Sans Mono",        label: "DejaVu Sans Mono" },
        { value: "JetBrainsMono Nerd Font", label: "JetBrains Mono" },
        { value: "Liberation Mono",         label: "Liberation Mono" },
        { value: "Noto Sans Mono",          label: "Noto Sans Mono" },
        { value: "Adwaita Mono",            label: "Adwaita Mono" },
        { value: "monospace",               label: "monospace" }
    ]

    Process {
        id: _fontListProc
        onExited: (exitCode) => {
            if (exitCode !== 0 || !_fontListProc.stdOut) return
            const lines = _fontListProc.stdOut.trim().split("\n")
            const model = []
            const seen = {}
            for (let i = 0; i < lines.length; i++) {
                const name = lines[i].trim()
                if (name.length > 0 && !seen[name]) {
                    seen[name] = true
                    model.push({ value: name, label: name })
                }
            }
            if (model.length > 0)
                root._fontModel = model
        }
    }

    Component.onCompleted: _fontListProc.exec(["fc-list", "--format=%{family[0]}\n"])

    // ── Backup / restore ───────────────────────────────────────────────────
    property string _transferStatus: ""
    property bool _transferOk: true
    // Set when a file has been picked but not yet applied. Importing replaces
    // the whole settings object, so it gets an explicit confirmation step.
    property string _pendingImportPath: ""
    readonly property string _pendingImportName:
        _pendingImportPath.length === 0 ? "" : _pendingImportPath.split("/").pop()
    readonly property bool _hasZenity: SystemTools.ready && SystemTools.hasZenity

    function _exportSettings(): void {
        if (!_hasZenity) return
        const home = Quickshell.env("HOME") || ""
        _exportPick.exec([
            "zenity", "--file-selection", "--save", "--confirm-overwrite",
            "--title=Export Flawed Shell settings",
            "--filename=" + home + "/Flawed-Shell-settings-" + new Date().toISOString().slice(0, 10) + ".json",
            "--file-filter=JSON files | *.json"
        ])
    }

    function _importSettings(): void {
        if (!_hasZenity) return
        _importPick.exec([
            "zenity", "--file-selection",
            "--title=Import Flawed Shell settings",
            "--file-filter=JSON files | *.json"
        ])
    }

    function _confirmImport(): void {
        const path = _pendingImportPath
        _pendingImportPath = ""
        if (path.length > 0) ShellSettings.importFrom(path)
    }

    function _cancelImport(): void { _pendingImportPath = "" }

    Process {
        id: _exportPick
        // SplitParser rather than a collector: each run starts a fresh line
        // buffer, so a second export can't inherit the first file's path.
        stdout: SplitParser {
            onRead: line => {
                const path = line.trim()
                if (path.length > 0) ShellSettings.exportTo(path)
            }
        }
    }

    Process {
        id: _importPick
        stdout: SplitParser {
            onRead: line => {
                const path = line.trim()
                if (path.length > 0) root._pendingImportPath = path
            }
        }
    }

    Timer {
        id: _transferClear
        interval: 4000
        onTriggered: root._transferStatus = ""
    }

    Connections {
        target: ShellSettings
        function onTransferFinished(ok, message) {
            root._transferOk = ok
            root._transferStatus = message
            _transferClear.restart()
        }
    }


    SettingsCard {
        SelectRow {
            glyph: "󰍉"; label: "UI scale"
            currentValue: ShellSettings.uiScale
            model: [
                { value: 0.8,  label: "80%"   },
                { value: 0.85, label: "85%"   },
                { value: 0.9,  label: "90%"   },
                { value: 0.95, label: "95%"   },
                { value: 1.0,  label: "100%"  },
                { value: 1.05, label: "105%"  },
                { value: 1.1,  label: "110%"  },
                { value: 1.15, label: "115%"  },
                { value: 1.2,  label: "120%"  },
                { value: 1.25, label: "125%"  }
            ]
            onChosen: (v) => ShellSettings.uiScale = v
        }
        ChoiceChipRow {
            glyph: "󰑐"; label: "Font size"
            currentValue: ShellSettings.fontSize
            model: [
                { value: 9,  label: "9"  },
                { value: 10, label: "10" },
                { value: 11, label: "11" },
                { value: 12, label: "12" },
                { value: 13, label: "13" },
                { value: 14, label: "14" },
                { value: 15, label: "15" },
                { value: 16, label: "16" }
            ]
            onChosen: (v) => ShellSettings.fontSize = v
        }
        SelectRow {
            glyph: "󰑐"; label: "Font family"
            currentValue: ShellSettings.fontFamily
            model: root._fontModel
            onChosen: (v) => ShellSettings.fontFamily = v
        }
    }

    Loader {
        width: parent.width
        active: page._shownSection === "system" && Quickshell.screens.length > 1
        height: item ? item.implicitHeight : 0
        sourceComponent: Component {
            Column {
                width: parent.width
                SectionLabel { label: "MONITORS" }
                SettingsCard {
                    ChoiceChipRow {
                        glyph: "󰍹"; label: "Popups & OSD on"
                        currentValue: ShellSettings.overlayMonitor
                        model: {
                            const t = [{ value: "", label: "Focus" }]
                            const s = Quickshell.screens || []
                            for (let i = 0; i < s.length; i++) {
                                const name = s[i].name
                                t.push({ value: name, label: name.length > 12 ? name.slice(0, 9) + "..." : name })
                            }
                            return t
                        }
                        onChosen: (v) => ShellSettings.overlayMonitor = v
                    }
                    Repeater {
                        model: Quickshell.screens
                        delegate: ToggleRow {
                            required property var modelData
                            glyph: "󰍺"
                            label: "Bar on " + modelData.name
                            checked: Monitors.barEnabled(modelData)
                            onToggled: Monitors.setBarEnabled(modelData.name, !checked)
                        }
                    }
                }
            }
        }
    }

    SectionLabel { label: "BACKUP" }
    Column {
        width: parent.width
        spacing: 6

        SettingsCard {
            Item {
                width: parent.width
                height: root._pendingImportPath.length > 0 ? 80 : 52

                Column {
                    anchors.left: parent.left
                    anchors.leftMargin: 12
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    Text {
                        width: parent.width
                        visible: root._pendingImportPath.length > 0
                        text: "Replace settings from " + root._pendingImportName + "?"
                        color: Theme.withAlpha(Theme.text, 0.86)
                        font.family: Settings.font
                        font.pixelSize: Settings.fontSize - 1
                        elide: Text.ElideMiddle
                        renderType: Text.NativeRendering
                    }

                    Row {
                        spacing: 8

                        SettingsActionButton {
                            visible: root._pendingImportPath.length === 0
                            width: contentWidth
                            height: 30
                            label: "Export"
                            glyph: "󰁁"
                            emphasis: true
                            enabled: root._hasZenity
                            onTriggered: root._exportSettings()
                        }
                        SettingsActionButton {
                            visible: root._pendingImportPath.length === 0
                            width: contentWidth
                            height: 30
                            label: "Import"
                            glyph: "󰁅"
                            enabled: root._hasZenity
                            onTriggered: root._importSettings()
                        }
                        SettingsActionButton {
                            visible: root._pendingImportPath.length > 0
                            width: contentWidth
                            height: 30
                            label: "Confirm"
                            glyph: "󰄬"
                            emphasis: true
                            onTriggered: root._confirmImport()
                        }
                        SettingsActionButton {
                            visible: root._pendingImportPath.length > 0
                            width: contentWidth
                            height: 30
                            label: "Cancel"
                            glyph: "󰅖"
                            onTriggered: root._cancelImport()
                        }
                    }
                }
            }
        }

        Text {
            width: parent.width
            leftPadding: 6
            visible: SystemTools.ready && !SystemTools.hasZenity
            text: "Install zenity to export or import settings"
            color: Theme.withAlpha(Theme.subtext, 0.52)
            font.family: Settings.font
            font.pixelSize: Settings.fontSize - 2
            elide: Text.ElideRight
            renderType: Text.NativeRendering
        }

        Text {
            width: parent.width
            leftPadding: 6
            visible: root._transferStatus.length > 0
            text: root._transferStatus
            color: root._transferOk
                ? Theme.withAlpha(Theme.accent, 0.9)
                : Theme.withAlpha(Theme.error, 0.9)
            font.family: Settings.font
            font.pixelSize: Settings.fontSize - 2
            elide: Text.ElideRight
            renderType: Text.NativeRendering
        }
    }

    Item { width: 1; height: 16 }
    SettingsCard {
        Item {
            id: _resetRow
            width: parent.width; height: 44
            property bool armed: false
            property real topRadius:    0
            property real bottomRadius: 0

            function _activate(): void {
                if (armed) { armed = false; ShellSettings.resetToDefaults() }
                else armed = true
            }

            activeFocusOnTab: true
            Accessible.role: Accessible.Button
            Accessible.name: "Reset all settings"
            Accessible.description: armed ? "Activate again to confirm" : ""
            onActiveFocusChanged: if (!activeFocus) armed = false
            Keys.onSpacePressed:  e => { if (!e.isAutoRepeat) _resetRow._activate(); e.accepted = true }
            Keys.onReturnPressed: e => { if (!e.isAutoRepeat) _resetRow._activate(); e.accepted = true }
            Keys.onEnterPressed:  e => { if (!e.isAutoRepeat) _resetRow._activate(); e.accepted = true }

            HoverHandler {
                id: _resetHover
                cursorShape: Qt.PointingHandCursor
                onHoveredChanged: if (!hovered) _resetRow.armed = false
            }
            TapHandler { onTapped: _resetRow._activate() }
            RowHoverBg {
                anchors.fill: parent
                topRadius:    _resetRow.topRadius
                bottomRadius: _resetRow.bottomRadius
                active: _resetHover.hovered || _resetRow.armed || _resetRow.activeFocus
                fillColor: _resetRow.armed ? Theme.error : Theme.subtext
                fillOpacity: _resetRow.armed ? 0.10 : _resetRow.activeFocus ? 0.13 : 0.08
            }
            Row {
                anchors.left: parent.left; anchors.leftMargin: 14
                anchors.verticalCenter: parent.verticalCenter
                spacing: 10
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 18
                    horizontalAlignment: Text.AlignHCenter
                    text: "󰦛"
                    color: _resetRow.armed ? Theme.error : Theme.withAlpha(Theme.subtext, 0.85)
                    font.family: Settings.font; font.pixelSize: Settings.fontSize + 2
                    renderType: Text.NativeRendering
                    Behavior on color { ColorAnimation { duration: Motion.fast } }
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Reset all settings"
                    color: _resetRow.armed ? Theme.error : Theme.withAlpha(Theme.text, 0.85)
                    font.family: Settings.font; font.pixelSize: Settings.fontSize
                    renderType: Text.NativeRendering
                    Behavior on color { ColorAnimation { duration: Motion.fast } }
                }
            }
            Text {
                anchors.right: parent.right; anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                text: _resetRow.armed ? "activate to confirm" : ""
                color: Theme.withAlpha(Theme.error, 0.7)
                font.family: Settings.font; font.pixelSize: Settings.fontSize - 2
                renderType: Text.NativeRendering
            }
        }
    }
}
