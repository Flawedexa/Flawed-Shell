pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "../../config"
import "../../services"

// APPEARANCE · Theme
// Split out of SettingsPage; `page` is the SettingsPage root and supplies
// _shownSection. Keeping each section in its own file stops the settings
// page from growing into one 2k-line component.
Column {
    id: root
    property var page
    width: parent.width
    spacing: 0
    visible: !!page && page._shownSection === "theme"
    function _hex2(v) {
        const s = Math.round(Math.max(0, Math.min(1, v)) * 255).toString(16)
        return s.length < 2 ? "0" + s : s
    }


    property bool _showNeutralContent: false
    property bool _showMatuContent:    false
    property bool _showThemeOptions:   false
    Component.onCompleted: {
        root._showNeutralContent = ShellSettings.neutralTheme
        root._showMatuContent    = !ShellSettings.neutralTheme
    }
    Connections {
        target: ShellSettings
        function onNeutralThemeChanged() {
            if (ShellSettings.reduceMotion) {
                root._showNeutralContent = ShellSettings.neutralTheme
                root._showMatuContent    = !ShellSettings.neutralTheme
                return
            }
            if (ShellSettings.neutralTheme) {
                _themeOpenMatuTimer.stop()
                root._showMatuContent    = false
                _themeOpenNeutralTimer.interval = Motion.fast + 20
                _themeOpenNeutralTimer.restart()
            } else {
                _themeOpenNeutralTimer.stop()
                root._showNeutralContent = false
                _themeOpenMatuTimer.interval = Motion.fast + 20
                _themeOpenMatuTimer.restart()
            }
        }
    }
    Timer { id: _themeOpenNeutralTimer; interval: Motion.fast + 20; onTriggered: root._showNeutralContent = true }
    Timer { id: _themeOpenMatuTimer;    interval: Motion.fast + 20; onTriggered: root._showMatuContent    = true }

    SettingsCard {
        ChoiceChipRow {
            glyph: "󰉦"; label: "Source"
            currentValue: ShellSettings.neutralTheme ? "neutral" : "wallpaper"
            model: [
                { value: "neutral",   label: "Neutral"   },
                { value: "wallpaper", label: "Wallpaper" }
            ]
            onChosen: (v) => {
                ShellSettings.neutralTheme = (v === "neutral")
                // Wallpaper mode reads the generated palette; make
                // sure it reflects the current wallpaper immediately.
                if (v === "wallpaper") WallpaperTheme.refresh()
            }
        }
    }

    CollapsibleSection {
        expanded: root._showNeutralContent

        SectionLabel { label: "ACCENT" }
        SettingsCard {

            Item {
                id: _accentPicker
                width: parent.width
                height: 110

                readonly property real _accentL: 0.70
                function _accentForHS(h, s) {
                    const c = Qt.hsla(h, s, _accentL, 1.0)
                    return "#" + root._hex2(c.r) + root._hex2(c.g) + root._hex2(c.b)
                }
                function _accentForHue(h) { return _accentForHS(h, 0.72) }
                readonly property color _curColor: ShellSettings.neutralAccentAuto ? MatugenColors.accent : ShellSettings.neutralAccent
                readonly property real  _curHue:   _curColor.hslHue < 0 ? 0 : _curColor.hslHue
                readonly property real  _curSat:   isNaN(_curColor.hslSaturation) ? 0.72 : _curColor.hslSaturation

                readonly property var _accents: [
                    { color: "#c0c8f0", name: "Lavender" },
                    { color: "#7aa2f7", name: "Blue"     },
                    { color: "#bb9af7", name: "Purple"   },
                    { color: "#73c7b5", name: "Teal"     },
                    { color: "#9ece6a", name: "Green"    },
                    { color: "#f7768e", name: "Rose"     },
                    { color: "#e0af68", name: "Amber"    }
                ]

                property string _hoverName: ""
                // exact applied accent (matugen's when auto), for a precise readout
                readonly property string _curHex: ShellSettings.neutralAccentAuto
                    ? ("#" + root._hex2(MatugenColors.accent.r) + root._hex2(MatugenColors.accent.g) + root._hex2(MatugenColors.accent.b)).toUpperCase()
                    : ShellSettings.neutralAccent.toUpperCase()
                readonly property string _activeName: {
                    if (ShellSettings.neutralAccentAuto) return "Auto  ·  " + _curHex
                    for (let i = 0; i < _accents.length; i++)
                        if (_accents[i].color === ShellSettings.neutralAccent) return _accents[i].name + "  ·  " + _curHex
                    return _curHex
                }
                readonly property string _shownName: _hoverName.length > 0 ? _hoverName : _activeName

                property real topRadius: 0
                property real bottomRadius: 0
                property real cardInset: 1

                Text {
                    anchors.top:            parent.top; anchors.topMargin: 13
                    anchors.left:           parent.left; anchors.leftMargin: 12
                    anchors.right:          parent.right; anchors.rightMargin: 12
                    horizontalAlignment: Text.AlignRight
                    text:           _accentPicker._shownName
                    color:          Theme.withAlpha(Theme.subtext, 0.7)
                    font.family:    Settings.font
                    font.pixelSize: Settings.fontSize - 2
                    renderType:     Text.NativeRendering
                    elide:          Text.ElideRight
                }

                Row {
                    id: _swatchRow
                    anchors.top:        parent.top
                    anchors.topMargin:  36
                    anchors.left:       parent.left;  anchors.leftMargin:  12
                    anchors.right:      parent.right; anchors.rightMargin: 12
                    height: 32
                    spacing: Math.max(4, (width - 8 * 26) / 7)

                    AccentSwatch {
                        chipColor: MatugenColors.accent
                        name:      "Auto"
                        active:    ShellSettings.neutralAccentAuto
                        onPicked:  ShellSettings.neutralAccentAuto = true
                        onHoverChanged: (n, h) => _accentPicker._hoverName =
                            h ? n : (_accentPicker._hoverName === n ? "" : _accentPicker._hoverName)

                        Grid {
                            anchors.centerIn: parent
                            columns: 2; spacing: 2
                            Repeater {
                                model: 4
                                Rectangle { width: 4; height: 4; radius: 2; color: Qt.rgba(0,0,0,0.35) }
                            }
                        }
                    }

                    Repeater {
                        model: _accentPicker._accents
                        delegate: AccentSwatch {
                            id: _sw
                            required property var modelData
                            chipColor: modelData.color
                            name:      modelData.name
                            active:    !ShellSettings.neutralAccentAuto && ShellSettings.neutralAccent === modelData.color
                            onPicked:  { ShellSettings.neutralAccentAuto = false; ShellSettings.neutralAccent = modelData.color }
                            onHoverChanged: (n, h) => _accentPicker._hoverName =
                                h ? n : (_accentPicker._hoverName === n ? "" : _accentPicker._hoverName)

                            Rectangle {
                                anchors.centerIn: parent
                                width: 8; height: 8; radius: 4
                                antialiasing: true
                                color: Qt.rgba(0, 0, 0, 0.55)
                                opacity: _sw.active ? 1 : 0
                                scale:   _sw.active ? 1 : 0.3
                                Behavior on opacity { NumberAnimation { duration: Motion.fast } }
                                Behavior on scale   { enabled: !ShellSettings.reduceMotion; NumberAnimation { duration: Motion.ms(125); easing.type: Easing.OutCubic } }
                            }
                        }
                    }
                }

                Item {
                    id: _hueStrip
                    anchors.top:       _swatchRow.bottom; anchors.topMargin: 14
                    anchors.left:      parent.left;  anchors.leftMargin:  12
                    anchors.right:     parent.right; anchors.rightMargin: 12
                    height: 14
                    opacity: ShellSettings.neutralAccentAuto ? 0.4 : 1.0
                    Behavior on opacity { NumberAnimation { duration: Motion.fast } }

                    activeFocusOnTab: true
                    Accessible.role: Accessible.Slider
                    Accessible.name: "Accent hue"
                    Accessible.description: _accentPicker._shownName
                    function _nudgeHue(dir: int, mult: int): void {
                        const h = (_accentPicker._curHue + dir * 0.02 * mult + 1) % 1
                        ShellSettings.neutralAccentAuto = false
                        ShellSettings.neutralAccent = _accentPicker._accentForHS(h, _accentPicker._curSat)
                    }
                    Keys.onLeftPressed:  e => { _hueStrip._nudgeHue(-1, (e.modifiers & Qt.ShiftModifier) ? 5 : 1); e.accepted = true }
                    Keys.onRightPressed: e => { _hueStrip._nudgeHue(1,  (e.modifiers & Qt.ShiftModifier) ? 5 : 1); e.accepted = true }

                    Rectangle {
                        anchors.fill: parent; radius: height / 2; antialiasing: true
                        border.width: 1
                        border.color: _hueStrip.activeFocus ? Theme.withAlpha(Theme.accent, 0.55) : Theme.menuControlLineHot
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.000; color: _accentPicker._accentForHue(0.000) }
                            GradientStop { position: 0.167; color: _accentPicker._accentForHue(0.167) }
                            GradientStop { position: 0.333; color: _accentPicker._accentForHue(0.333) }
                            GradientStop { position: 0.500; color: _accentPicker._accentForHue(0.500) }
                            GradientStop { position: 0.667; color: _accentPicker._accentForHue(0.667) }
                            GradientStop { position: 0.833; color: _accentPicker._accentForHue(0.833) }
                            GradientStop { position: 1.000; color: _accentPicker._accentForHue(1.000) }
                        }
                    }
                    Rectangle {
                        id: _hueThumb
                        width: 16; height: 16; radius: 8; antialiasing: true
                        y: (parent.height - height) / 2
                        x: Math.round(_accentPicker._curHue * (_hueStrip.width - width))
                        color: _accentPicker._curColor
                        border.width: 2; border.color: Theme.text
                        scale: _hueMa.pressed ? 1.18 : (_hueMa.containsMouse || _hueStrip.activeFocus ? 1.08 : 1.0); transformOrigin: Item.Center
                        Behavior on x     { enabled: !_hueMa.pressed && !ShellSettings.reduceMotion; NumberAnimation { duration: Motion.fast; easing.type: Easing.OutCubic } }
                        Behavior on scale { enabled: !ShellSettings.reduceMotion; NumberAnimation { duration: Motion.ms(120); easing.type: Easing.OutCubic } }
                    }
                    MouseArea {
                        id: _hueMa
                        anchors.fill: parent; anchors.topMargin: -8; anchors.bottomMargin: -8
                        cursorShape: Qt.PointingHandCursor; preventStealing: true; hoverEnabled: true
                        function _set(mx) {
                            const t = _hueThumb.width
                            const h = Math.max(0, Math.min(1, (mx - t / 2) / Math.max(1, width - t)))
                            ShellSettings.neutralAccentAuto = false
                            ShellSettings.neutralAccent = _accentPicker._accentForHS(h, _accentPicker._curSat)
                        }
                        onPressed:         (m) => _set(m.x)
                        onPositionChanged: (m) => { if (pressed) _set(m.x) }
                    }
                }
            }
        }

        SectionLabel { label: "BASE" }
        SettingsCard {
            ChoiceChipRow {
                glyph: "◐"; label: "Base tone"
                currentValue: ShellSettings.baseTone
                model: [
                    { value: "black",    label: "Black",    color: "#030303" },
                    { value: "auto",     label: "Auto",     color: MatugenColors.background },
                    { value: "white",    label: "White",    color: "#f2f3f5" },
                    { value: "custom",   label: "Custom"   }
                ]
                liveSwatches: ({ custom: _baseHueRow.previewTone })
                onChosen: (v) => ShellSettings.baseTone = v
            }

            Item {
                id: _baseHueRow
                width: parent.width
                visible: ShellSettings.baseTone === "custom"
                height: visible ? 44 : 0

                property real topRadius: 0
                property real bottomRadius: 0
                property real cardInset: 1

                readonly property color _cur: ShellSettings.customBase
                readonly property real  _curHue: _cur.hslHue < 0 ? 0 : _cur.hslHue
                readonly property color previewTone: _stripForHue(_curHue)
                // applied base stays near-black; the strip previews hues brighter so they're tellable apart
                function _baseForHue(h) {
                    const c = Qt.hsla(h, 0.22, 0.048, 1.0)
                    return "#" + root._hex2(c.r) + root._hex2(c.g) + root._hex2(c.b)
                }
                function _stripForHue(h) { return Qt.hsla(h, 0.30, 0.30, 1.0) }

                Item {
                    id: _baseStrip
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left:  parent.left;  anchors.leftMargin:  12
                    anchors.right: parent.right; anchors.rightMargin: 12
                    height: 14

                    activeFocusOnTab: true
                    Accessible.role: Accessible.Slider
                    Accessible.name: "Base hue"
                    Accessible.description: ShellSettings.customBase
                    function _nudgeHue(dir: int, mult: int): void {
                        const h = (_baseHueRow._curHue + dir * 0.02 * mult + 1) % 1
                        ShellSettings.customBase = _baseHueRow._baseForHue(h)
                    }
                    Keys.onLeftPressed:  e => { _baseStrip._nudgeHue(-1, (e.modifiers & Qt.ShiftModifier) ? 5 : 1); e.accepted = true }
                    Keys.onRightPressed: e => { _baseStrip._nudgeHue(1,  (e.modifiers & Qt.ShiftModifier) ? 5 : 1); e.accepted = true }

                    Rectangle {
                        anchors.fill: parent; radius: height / 2; antialiasing: true
                        border.width: 1
                        border.color: _baseStrip.activeFocus ? Theme.withAlpha(Theme.accent, 0.55) : Theme.menuControlLineHot
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.000; color: _baseHueRow._stripForHue(0.000) }
                            GradientStop { position: 0.167; color: _baseHueRow._stripForHue(0.167) }
                            GradientStop { position: 0.333; color: _baseHueRow._stripForHue(0.333) }
                            GradientStop { position: 0.500; color: _baseHueRow._stripForHue(0.500) }
                            GradientStop { position: 0.667; color: _baseHueRow._stripForHue(0.667) }
                            GradientStop { position: 0.833; color: _baseHueRow._stripForHue(0.833) }
                            GradientStop { position: 1.000; color: _baseHueRow._stripForHue(1.000) }
                        }
                    }
                    Rectangle {
                        id: _baseThumb
                        width: 16; height: 16; radius: 8; antialiasing: true
                        y: (parent.height - height) / 2
                        x: Math.round(_baseHueRow._curHue * (_baseStrip.width - width))
                        color: _baseHueRow._cur
                        border.width: 2; border.color: Theme.text
                        scale: _baseMa.pressed ? 1.18 : (_baseMa.containsMouse || _baseStrip.activeFocus ? 1.08 : 1.0); transformOrigin: Item.Center
                        Behavior on x     { enabled: !_baseMa.pressed && !ShellSettings.reduceMotion; NumberAnimation { duration: Motion.fast; easing.type: Easing.OutCubic } }
                        Behavior on scale { enabled: !ShellSettings.reduceMotion; NumberAnimation { duration: Motion.ms(120); easing.type: Easing.OutCubic } }
                    }
                    MouseArea {
                        id: _baseMa
                        anchors.fill: parent; anchors.topMargin: -8; anchors.bottomMargin: -8
                        cursorShape: Qt.PointingHandCursor; preventStealing: true; hoverEnabled: true
                        function _set(mx) {
                            const t = _baseThumb.width
                            const h = Math.max(0, Math.min(1, (mx - t / 2) / Math.max(1, width - t)))
                            ShellSettings.customBase = _baseHueRow._baseForHue(h)
                        }
                        onPressed:         (m) => _set(m.x)
                        onPositionChanged: (m) => { if (pressed) _set(m.x) }
                    }
                }
            }
        }
    }

    SectionLabel { label: "BAR COLOUR" }
    SettingsCard {
        ToggleRow {
            glyph: "󰗌"; label: "Match menu"
            description: "Use menu colour and opacity for bar background"
            checked: ShellSettings.barMatchMenuOpacity
            onToggled: ShellSettings.barMatchMenuOpacity = !ShellSettings.barMatchMenuOpacity
        }
    }

    SectionLabel { label: "MENU COLOUR" }
    SettingsCard {
        SliderRow {
            glyph: "󰗌"; label: "Opacity"
            value: ShellSettings.menuOpacity
            min: 0.4; max: 1.0; step: 0.02
            displayValue: Math.round(ShellSettings.menuOpacity * 100) + "%"
            onChanged: (v) => ShellSettings.menuOpacity = v
        }
    }

    WallpaperSection {}

    SettingsCard {
        visible: SystemTools.ready && SystemTools.hasMatugen

        // The three palette-applying switches are a set, so collapse them under
        // one row: the Theme page stays short and the header still says which
        // ones are on.
        ControlRow {
            glyph: "󰔎"
            title: "Theme options"
            status: {
                const on = []
                if (ShellSettings.matugenAuto) on.push("Palette")
                if (ShellSettings.hyprBorderSync) on.push("Borders")
                if (ShellSettings.themeSystemApps) on.push("Apps")
                return on.length > 0 ? on.join(" · ") : "All off"
            }
            active: ShellSettings.matugenAuto || ShellSettings.hyprBorderSync || ShellSettings.themeSystemApps
            expandable: true
            expanded: root._showThemeOptions
            onActivated: root._showThemeOptions = !root._showThemeOptions
            onExpandToggled: root._showThemeOptions = !root._showThemeOptions
        }

        CollapsibleSection {
            expanded: root._showThemeOptions

            ToggleRow {
                glyph: "󰔎"; label: "Generate theme"
                description: "Rebuild the palette automatically when the wallpaper changes"
                checked: ShellSettings.matugenAuto
                onToggled: ShellSettings.matugenAuto = !ShellSettings.matugenAuto
            }
            ToggleRow {
                glyph: "󰖯"; label: "Tint window borders"
                description: "Hyprland's active window border follows the generated accent"
                enabled: SystemTools.hasHyprctl
                checked: ShellSettings.hyprBorderSync
                onToggled: ShellSettings.hyprBorderSync = !ShellSettings.hyprBorderSync
                dependsNote: SystemTools.hasHyprctl ? "" : "Hyprland only"
            }
            ToggleRow {
                glyph: "󰏘"; label: "Theme apps"
                description: "Write Hyprland, foot, GTK and Qt colours from the same palette"
                checked: ShellSettings.themeSystemApps
                onToggled: ShellSettings.themeSystemApps = !ShellSettings.themeSystemApps
            }
        }
    }

    // neutral off: shell themes from matugen; show the live palette as proof (bundled fallback tones if matugen's absent, called out as not)
    CollapsibleSection {
        expanded: root._showMatuContent

        Loader {
            width: parent.width
            active: root._showMatuContent || parent.height > 0.5
            height: item ? item.implicitHeight : 0
            sourceComponent: Component {
                Column {
                    width: parent.width

                    SectionLabel { label: "PALETTE" }
                    SettingsCard {
                        ChoiceChipRow {
                            glyph: "󰏘"; label: "Mood"
                            currentValue: ShellSettings.matugenPalette
                            model: [
                                { value: "balanced", label: "Balanced" },
                                { value: "vivid",    label: "Vivid"    },
                                { value: "muted",    label: "Muted"    }
                            ]
                            onChosen: (v) => ShellSettings.matugenPalette = v
                        }
                        ControlRow {
                            glyph: "󰑐"
                            title: "Regenerate now"
                            status: WallpaperTheme.busy
                                ? "Reading the wallpaper…"
                                : (WallpaperTheme.lastError.length > 0
                                    ? WallpaperTheme.lastError
                                    : "Rebuild the palette from " + (ShellSettings.wallpaperCurrent.split("/").pop() || "the wallpaper"))
                            onActivated: WallpaperTheme.refresh()
                        }
                    }

                    SectionLabel { label: "ACCENT" }
                    SettingsCard {
                        Item {
                            id: _matuAccentRow
                            width: parent.width
                            height: 105

                            readonly property var _roles: [
                                { key: "primary",   n: "Primary"   },
                                { key: "secondary", n: "Secondary" },
                                { key: "tertiary",  n: "Tertiary"  }
                            ]
                            function _colorForRole(key: string): color {
                                return key === "secondary" ? MatugenColors.success
                                     : key === "tertiary"  ? MatugenColors.warning
                                     :                       MatugenColors.accent
                            }
                            property string _hoverName: ""
                            function _hex(c) { return ("#" + root._hex2(c.r) + root._hex2(c.g) + root._hex2(c.b)).toUpperCase() }
                            function _labelFor(name) {
                                for (let i = 0; i < _roles.length; i++)
                                    if (_roles[i].n === name) return _roles[i].n + "  ·  " + _hex(_colorForRole(_roles[i].key))
                                return name
                            }
                            readonly property string _activeName: {
                                for (let i = 0; i < _roles.length; i++)
                                    if (_roles[i].key === ShellSettings.matugenAccentRole) return _labelFor(_roles[i].n)
                                return ""
                            }
                            readonly property string _title: _hoverName.length > 0 ? _labelFor(_hoverName) : _activeName

                            property real topRadius: 0
                            property real bottomRadius: 0
                            property real cardInset: 1

                            Row {
                                anchors.top:   parent.top;  anchors.topMargin:  13
                                anchors.left:  parent.left; anchors.leftMargin: 12
                                anchors.right: parent.right; anchors.rightMargin: 12
                                height: 34
                                spacing: 10

                                Rectangle {
                                    width: 34; height: 34; radius: 10
                                    antialiasing: true
                                    color: Theme.mix(Theme.menuControl, Theme.accent, 0.32)
                                    border.width: 1
                                    border.color: Theme.withAlpha(Theme.accent, 0.56)
                                    Behavior on color        { ColorAnimation { duration: Motion.fast } }
                                    Behavior on border.color { ColorAnimation { duration: Motion.fast } }
                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰔎"
                                        color: Theme.accent
                                        font.family: Settings.font
                                        font.pixelSize: Settings.fontSize + 2
                                        renderType: Text.NativeRendering
                                        Behavior on color { ColorAnimation { duration: Motion.fast } }
                                    }
                                }

                                Column {
                                    width: parent.width - 44
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 2

                                    Text {
                                        width: parent.width
                                        text: _matuAccentRow._title
                                        color: Theme.text
                                        font.family: Settings.font
                                        font.pixelSize: Settings.fontSize
                                        font.weight: Font.DemiBold
                                        renderType: Text.NativeRendering
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        width: parent.width
                                        text: SystemTools.hasMatugen ? "Generated from wallpaper" : "Using bundled fallback colors"
                                        color: Theme.withAlpha(Theme.subtext, 0.62)
                                        font.family: Settings.font
                                        font.pixelSize: Settings.fontSize - 2
                                        renderType: Text.NativeRendering
                                        elide: Text.ElideRight
                                    }
                                }
                            }

                            Row {
                                anchors.top:  parent.top;  anchors.topMargin:  59
                                anchors.left: parent.left; anchors.leftMargin: 12
                                height: 32
                                spacing: 10

                                Repeater {
                                    model: _matuAccentRow._roles
                                    delegate: AccentSwatch {
                                        id: _mrSw
                                        required property var modelData
                                        chipColor: _matuAccentRow._colorForRole(modelData.key)
                                        name:      modelData.n
                                        active:    ShellSettings.matugenAccentRole === modelData.key
                                        onPicked:  ShellSettings.matugenAccentRole = modelData.key
                                        onHoverChanged: (n, h) => _matuAccentRow._hoverName =
                                            h ? n : (_matuAccentRow._hoverName === n ? "" : _matuAccentRow._hoverName)

                                        Rectangle {
                                            anchors.centerIn: parent
                                            width: 8; height: 8; radius: 4
                                            antialiasing: true
                                            color: Qt.rgba(0, 0, 0, 0.55)
                                            opacity: _mrSw.active ? 1 : 0
                                            scale:   _mrSw.active ? 1 : 0.3
                                            Behavior on opacity { NumberAnimation { duration: Motion.fast } }
                                            Behavior on scale   { enabled: !ShellSettings.reduceMotion; NumberAnimation { duration: Motion.ms(125); easing.type: Easing.OutCubic } }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
