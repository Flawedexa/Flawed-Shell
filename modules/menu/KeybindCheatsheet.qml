pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland._WlrLayerShell
import Quickshell.Hyprland
import "../../config"
import "../../services"
import "../common"

// Searchable keybind cheatsheet. The live Hyprland config is Lua, but
// `hyprctl binds -j` reports exec arguments only as internal indices, so the
// sectioned `.conf` mirror supplies keys and labels. The popup still reads the
// live bind count to flag a stale mirror.
PanelWindow {
    id: win

    required property ShellScreen targetScreen

    readonly property HyprlandMonitor _monitor: Hyprland.monitorFor(win.screen)
    readonly property int _pad: 12
    readonly property int _rowH: 30
    property string _error: ""
    property bool _loading: false
    property var _vars: ({})
    property var _binds: []
    // Hyprland's own bind count, used to flag a stale keybinds.conf mirror.
    property int _liveCount: -1

    readonly property string _configDir: {
        const base = Quickshell.env("XDG_CONFIG_HOME")
            || ((Quickshell.env("HOME") || "") + "/.config")
        return base + "/hypr"
    }

    Connections {
        target: win._monitor
        function onActiveWorkspaceChanged() { if (CheatsheetState.open) CheatsheetState.close() }
    }

    screen:        targetScreen
    color:         "transparent"
    exclusiveZone: -1
    WlrLayershell.namespace: "flawed-cheatsheet"
    WlrLayershell.keyboardFocus: CheatsheetState.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    visible: CheatsheetState.open || card.opacity > 0.001

    anchors { top: true; left: true; right: true; bottom: true }

    Shortcut { sequence: "Escape"; context: Qt.ApplicationShortcut; enabled: CheatsheetState.open; onActivated: CheatsheetState.close() }

    Connections {
        target: MenuState
        function onOpenChanged() { if (MenuState.open && CheatsheetState.open) CheatsheetState.close() }
    }
    Connections {
        target: LauncherState
        function onOpenChanged() { if (LauncherState.open && CheatsheetState.open) CheatsheetState.close() }
    }
    Connections {
        target: ClipboardState
        function onOpenChanged() { if (ClipboardState.open && CheatsheetState.open) CheatsheetState.close() }
    }

    Item { id: _fillArea; anchors.fill: parent }
    mask: Region { item: CheatsheetState.open ? _fillArea : null }

    OutsideTapDismiss {
        state: CheatsheetState
        card: card
    }

    Loader {
        active: CheatsheetState.open && ShellSettings.barFloating && ShellSettings.barShadow
        anchors.fill: card
        opacity: card.opacity
        z: -1
        sourceComponent: FloatingShadow {
            radius: card.radius
            atBottom: card.barBottom
        }
    }

    FloatingPopupCard {
        id: card
        win: win
        open: CheatsheetState.open
        anchorX: CheatsheetState.anchorX
        barBottom: ShellSettings.barPosition === "bottom"

        width: 560
        height: win._pad * 2 + _searchField.height + 8
            + Math.min(Math.max(_grid._display.length, 1), 15) * win._rowH
            + 8 + _footer.height

        Column {
            x: win._pad; y: win._pad
            width: parent.width - win._pad * 2
            spacing: 8

            TextInput {
                id: _searchField
                width: parent.width
                height: 34
                text: ""
                color: Theme.text
                selectionColor: Theme.withAlpha(Theme.accent, 0.35)
                selectedTextColor: Theme.text
                font.family: Settings.font
                font.pixelSize: Settings.fontSize
                verticalAlignment: TextInput.AlignVCenter
                leftPadding: 32
                rightPadding: 8
                activeFocusOnTab: true

                onTextChanged: {
                    _listView.currentIndex = -1
                    _grid.rebuild(text)
                }

                Keys.onEscapePressed: {
                    event.accepted = true
                    if (_searchField.text.length > 0) {
                        _searchField.text = ""
                        _grid.rebuild("")
                    } else {
                        CheatsheetState.close()
                    }
                }
                Keys.onDownPressed: {
                    event.accepted = true
                    if (_grid._display.length > 0) {
                        _listView.currentIndex = 0
                        _listView.forceActiveFocus()
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    radius: 8
                    color: Theme.withAlpha(Theme.subtext, 0.08)
                    border.width: 1
                    border.color: _searchField.activeFocus
                        ? Theme.withAlpha(Theme.accent, 0.4)
                        : "transparent"
                    z: -1
                }

                Text {
                    anchors.left: parent.left; anchors.leftMargin: 9
                    anchors.verticalCenter: parent.verticalCenter
                    text: "󰌌"
                    color: Theme.withAlpha(Theme.subtext, 0.55)
                    font.family: Settings.font
                    font.pixelSize: Settings.fontSize + 1
                    renderType: Text.NativeRendering
                }

                Text {
                    anchors.left: parent.left; anchors.leftMargin: 32
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Search keybinds…"
                    color: Theme.withAlpha(Theme.subtext, 0.35)
                    font.family: Settings.font
                    font.pixelSize: Settings.fontSize
                    renderType: Text.NativeRendering
                    visible: _searchField.text.length === 0
                }
            }

            Item {
                width: parent.width
                height: Math.min(Math.max(_grid._display.length, 1), 15) * win._rowH

                ListView {
                    id: _listView
                    anchors.fill: parent
                    clip: true
                    model: _grid._display
                    currentIndex: -1
                    boundsBehavior: Flickable.StopAtBounds
                    keyNavigationWraps: true
                    highlightRangeMode: ListView.StrictlyEnforceRange
                    highlightMoveDuration: 0
                    activeFocusOnTab: true

                    Keys.onUpPressed: {
                        if (_listView.currentIndex <= 0) {
                            event.accepted = true
                            _searchField.forceActiveFocus()
                            _searchField.selectAll()
                        }
                    }
                    Keys.onDownPressed: {
                        if (_listView.currentIndex >= _listView.count - 1)
                            event.accepted = true
                    }
                    Keys.onEscapePressed: {
                        event.accepted = true
                        _searchField.forceActiveFocus()
                        _searchField.selectAll()
                    }

                    delegate: Item {
                        required property var modelData

                        width: _listView.width
                        height: win._rowH

                        Rectangle {
                            anchors.fill: parent
                            visible: modelData.type !== "header"
                            anchors.leftMargin: 2; anchors.rightMargin: 2
                            radius: 6
                            color: _hov.hovered || ListView.isCurrentItem
                                ? Theme.withAlpha(Theme.accent, 0.10)
                                : "transparent"
                            Behavior on color { ColorAnimation { duration: Motion.fast } }

                            HoverHandler { id: _hov; cursorShape: Qt.ArrowCursor }

                            Rectangle {
                                id: _chip
                                x: 8
                                anchors.verticalCenter: parent.verticalCenter
                                width: 206
                                height: 20
                                radius: 5
                                color: Theme.withAlpha(Theme.subtext, 0.08)
                                border.width: 1
                                border.color: Theme.menuControlLine

                                Text {
                                    anchors.left: parent.left; anchors.leftMargin: 7
                                    anchors.right: parent.right; anchors.rightMargin: 7
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData.keys
                                    color: Theme.withAlpha(Theme.text, 0.88)
                                    font.family: Settings.font
                                    font.pixelSize: Settings.fontSize - 2
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                    renderType: Text.NativeRendering
                                }
                            }

                            Text {
                                anchors.left: _chip.right; anchors.leftMargin: 10
                                anchors.right: parent.right; anchors.rightMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                text: modelData.action
                                textFormat: Text.PlainText
                                color: Theme.withAlpha(Theme.text, 0.82)
                                font.family: Settings.font
                                font.pixelSize: Settings.fontSize - 1
                                elide: Text.ElideRight
                                maximumLineCount: 1
                                renderType: Text.NativeRendering
                            }
                        }

                        Row {
                            visible: modelData.type === "header"
                            anchors.left: parent.left; anchors.leftMargin: 8
                            anchors.right: parent.right; anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 8

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: modelData.label.toUpperCase()
                                color: Theme.withAlpha(Theme.accent, 0.78)
                                font.family: Settings.font
                                font.pixelSize: Settings.fontSize - 3
                                font.weight: Font.DemiBold
                                font.letterSpacing: 0.8
                                renderType: Text.NativeRendering
                            }

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.max(0, parent.width - parent.children[0].implicitWidth - parent.spacing)
                                height: 1
                                color: Theme.withAlpha(Theme.subtext, 0.10)
                            }
                        }
                    }

                    Item {
                        id: _grid
                        property var _display: []
                        property int count: _display.length

                        function rebuild(query: string): void {
                            const q = (query || "").trim().toLowerCase()
                            const out = []
                            let last = ""
                            for (let i = 0; i < win._binds.length; i++) {
                                const b = win._binds[i]
                                if (q.length > 0) {
                                    const hay = (b.keys + " " + b.action + " " + b.section).toLowerCase()
                                    if (!hay.includes(q)) continue
                                }
                                if (b.section !== last) {
                                    out.push({ type: "header", label: b.section })
                                    last = b.section
                                }
                                out.push({ type: "bind", keys: b.keys, action: b.action })
                            }
                            _display = out
                            if (typeof _listView !== "undefined" && _listView !== null
                                    && _listView.currentIndex >= out.length)
                                _listView.currentIndex = -1
                        }
                    }
                }

                Text {
                    anchors.centerIn: parent
                    visible: _grid._display.length === 0
                    text: win._loading
                        ? "Loading…"
                        : win._error.length > 0 ? win._error : "No keys match"
                    color: Theme.withAlpha(Theme.subtext, 0.5)
                    font.family: Settings.font
                    font.pixelSize: Settings.fontSize
                    renderType: Text.NativeRendering
                }
            }

            Row {
                id: _footer
                width: parent.width
                height: 18

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: {
                        const n = win._binds.length
                        if (win._liveCount < 0 || win._liveCount === n)
                            return n + " binds"
                        return n + " binds · " + win._liveCount + " live (config mirror may be stale)"
                    }
                    color: win._liveCount >= 0 && win._liveCount !== win._binds.length
                        ? Theme.withAlpha(Theme.accent, 0.8)
                        : Theme.withAlpha(Theme.subtext, 0.45)
                    font.family: Settings.font
                    font.pixelSize: Settings.fontSize - 3
                    renderType: Text.NativeRendering
                }
            }
        }
    }

    Process {
        id: _loadProc
        stdout: StdioCollector { id: _loadOut }
        onExited: (code) => {
            win._loading = false
            if (code !== 0) {
                win._error = "Could not read Hyprland keybinds"
                win._binds = []
                _grid.rebuild("")
                return
            }
            win._load(_loadOut.text || "")
        }
    }

    Process {
        id: _liveProc
        stdout: StdioCollector { id: _liveOut }
        onExited: (code) => {
            if (code !== 0) { win._liveCount = -1; return }
            try {
                const arr = JSON.parse(_liveOut.text || "[]")
                win._liveCount = Array.isArray(arr) ? arr.length : -1
            } catch (e) {
                win._liveCount = -1
            }
        }
    }

    Timer {
        id: _focusTimer
        interval: 40
        onTriggered: {
            _searchField.forceActiveFocus()
            _searchField.selectAll()
        }
    }

    function _activate(): void {
        _searchField.text = ""
        _error = ""
        _loading = true
        _liveCount = -1
        _grid.rebuild("")
        _focusTimer.restart()
        if (!_liveProc.running) _liveProc.exec(["hyprctl", "binds", "-j"])
        if (_loadProc.running) return
        _loadProc.exec(["bash", "-c",
            'printf "@@VARS@@\\n"; cat "$1" 2>/dev/null || true; ' +
            'printf "@@BINDS@@\\n"; cat "$2" 2>/dev/null || true',
            "bash", _configDir + "/variables.conf", _configDir + "/hyprland/keybinds.conf"])
    }

    onVisibleChanged: {
        if (visible && CheatsheetState.open) _activate()
    }
    Component.onCompleted: if (CheatsheetState.open) _activate()

    function _subst(s: string): string {
        let out = s
        for (let pass = 0; pass < 4; pass++) {
            let changed = false
            out = out.replace(/\$(\w+)/g, (m, name) => {
                if (win._vars[name] !== undefined) {
                    changed = true
                    return win._vars[name]
                }
                return m
            })
            if (!changed) break
        }
        return out
    }

    function _load(text: string): void {
        const vi = text.indexOf("@@VARS@@")
        const bi = text.indexOf("@@BINDS@@")
        if (vi < 0 || bi < 0) {
            _error = "Could not read Hyprland keybinds"
            _binds = []
            _grid.rebuild("")
            return
        }

        const vars = ({})
        const readVars = (block) => {
            const lines = block.split("\n")
            for (let i = 0; i < lines.length; i++) {
                const m = lines[i].match(/^\s*\$(\w+)\s*=\s*(.*)$/)
                if (m) vars[m[1]] = m[2].replace(/\s+#.*$/, "").trim()
            }
        }
        readVars(text.slice(vi + 8, bi))
        readVars(text.slice(bi + 9))
        _vars = vars

        const binds = []
        const lines = text.slice(bi + 9).split("\n")
        let section = "Other"
        for (let i = 0; i < lines.length; i++) {
            const line = lines[i].trim()
            if (line.length === 0) continue
            if (line.startsWith("#")) {
                const label = line.replace(/^#+\s*/, "").trim()
                if (label.length > 0) section = label
                continue
            }
            const m = line.match(/^bind[a-z]*\s*=\s*(.+)$/)
            if (!m) continue
            const fields = _subst(m[1]).split(",")
            if (fields.length < 3) continue
            const mods = fields[0].trim()
            const key = fields[1].trim()
            const dispatcher = fields[2].trim()
            const arg = fields.slice(3).join(",").trim()
            if (key.length === 0 && dispatcher.length === 0) continue
            binds.push({
                section: section,
                keys: _keys(mods, key),
                action: _action(dispatcher, arg)
            })
        }
        _binds = binds
        _error = binds.length === 0 ? "No keybinds found" : ""
        _grid.rebuild(_searchField.text)
    }

    function _keys(mods: string, key: string): string {
        const m = mods.toLowerCase()
        const out = []
        if (m.indexOf("super") >= 0 || m.indexOf("mod4") >= 0) out.push("Super")
        if (m.indexOf("ctrl") >= 0 || m.indexOf("control") >= 0) out.push("Ctrl")
        if (m.indexOf("alt") >= 0 || m.indexOf("mod1") >= 0) out.push("Alt")
        if (m.indexOf("shift") >= 0) out.push("Shift")
        out.push(_keyLabel(key))
        return out.join(" + ")
    }

    function _keyLabel(key: string): string {
        const k = key.trim()
        const low = k.toLowerCase()
        const named = {
            "space": "Space", "escape": "Esc", "esc": "Esc", "return": "Enter",
            "enter": "Enter", "delete": "Del", "backspace": "Backspace",
            "tab": "Tab", "print": "PrtSc", "page_up": "PgUp", "page_down": "PgDn",
            "period": ".", "comma": ",", "equal": "=", "minus": "−",
            "backslash": "\\", "slash": "/", "semicolon": ";", "apostrophe": "'",
            "grave": "`", "left": "←", "right": "→", "up": "↑", "down": "↓",
            "mouse_down": "Wheel ↓", "mouse_up": "Wheel ↑",
            "mouse:272": "Left click", "mouse:273": "Right click",
            "xf86audioraisevolume": "Vol +", "xf86audiolowervolume": "Vol −",
            "xf86audiomute": "Mute", "xf86audiomicmute": "Mic mute",
            "xf86audioplay": "Play", "xf86audiopause": "Pause",
            "xf86audionext": "Next", "xf86audioprev": "Prev",
            "xf86audiostop": "Stop", "xf86monbrightnessup": "Bright +",
            "xf86monbrightnessdown": "Bright −"
        }
        if (named[low] !== undefined) return named[low]
        if (k.length === 1) return k.toUpperCase()
        return k
    }

    function _workspace(arg: string): string {
        const a = String(arg || "").trim()
        if (a === "+1") return "next"
        if (a === "-1") return "previous"
        if (a === "+10") return "next group"
        if (a === "-10") return "previous group"
        if (a.indexOf("special:") === 0) return "special " + a.slice(8)
        if (a.indexOf("e+") === 0) return "empty " + a.slice(2)
        return a
    }

    function _action(dispatcher: string, arg: string): string {
        const d = dispatcher.trim().toLowerCase()
        if (d === "exec") return _execLabel(arg)
        if (d === "workspace") return "Workspace " + _workspace(arg)
        if (d === "movetoworkspace") return "Move window to workspace " + _workspace(arg)
        if (d === "togglespecialworkspace") return "Toggle special workspace " + arg
        if (d === "killactive") return "Close window"
        if (d === "togglefloating") return "Toggle floating"
        if (d === "fullscreen") return "Toggle fullscreen"
        if (d === "pin") return "Pin window"
        if (d === "movefocus") return "Focus " + arg
        if (d === "movewindow") return "Move window " + arg
        if (d === "resizeactive") return "Resize " + arg
        if (d === "togglegroup") return "Toggle window group"
        if (d === "changegroupactive") return "Cycle group window"
        return dispatcher + (arg.length > 0 ? " " + arg : "")
    }

    function _execLabel(arg: string): string {
        let s = String(arg || "").trim().replace(/^["']|["']$/g, "")

        const ipc = s.match(/^qs ipc -p "\$HOME\/\.config\/Flawed-Shell" call (.+)$/)
        if (ipc) {
            const call = ipc[1].replace(/\s*\|\|\s*wofi --show drun$/, "")
            const map = {
                "clipboard toggle": "Clipboard history",
                "clipboard show": "Clipboard history",
                "launcher toggle": "App launcher",
                "cheatsheet toggle": "Keybind cheatsheet",
                "screenshot flash": "Screenshot feedback"
            }
            return map[call] || call
        }

        s = s.replace(/^~\/\.config\/hypr\/scripts\//, "")
             .replace(/^\/home\/flawed\/dotfiles\/hypr\/scripts\//, "")
             .replace(/^\/home\/flawed\/\.config\/hypr\//, "")

        const exact = {
            "wofi --show emoji": "Emoji picker",
            "wofi --show drun": "App launcher",
            "hyprshot -m output": "Screenshot · full screen",
            "hyprshot -m region": "Screenshot · region",
            "hyprshot -m region --freeze": "Screenshot · frozen region",
            "playerctl play-pause": "Play / pause",
            "playerctl pause": "Pause",
            "playerctl next": "Next track",
            "playerctl previous": "Previous track",
            "playerctl stop": "Stop playback",
            "systemctl suspend-then-hibernate": "Suspend, then hibernate",
            "loginctl lock-session": "Lock session",
            "brightnessctl set +10%": "Brightness up",
            "brightnessctl set 10%-": "Brightness down",
            "lock.sh": "Lock screen",
            "pavucontrol": "Audio mixer",
            "qps": "Process viewer",
            "nemo": "File manager",
            "github-desktop": "GitHub Desktop"
        }
        if (exact[s] !== undefined) return exact[s]

        if (s.indexOf("toggle-") === 0 && s.endsWith(".fish")) {
            const name = s.slice(7, -5)
            return "Toggle " + name.charAt(0).toUpperCase() + name.slice(1) + " workspace"
        }

        const ws = s.match(/^wsaction( -g)? (moveto)?workspace (\d+)$/)
        if (ws) {
            const group = ws[1] ? " group" : ""
            return (ws[2] ? "Move window to workspace " : "Go to workspace ") + ws[3] + group
        }

        const special = s.match(/^wsaction togglespecialworkspace (\S+)$/)
        if (special) return "Toggle " + special[1] + " workspace"

        if (s.startsWith("notify-send")) return "Send test notification"

        if (s.startsWith("wpctl set-mute @DEFAULT_AUDIO_SOURCE@")) return "Mute microphone"
        if (s.startsWith("wpctl set-mute @DEFAULT_AUDIO_SINK@")) return "Mute output"
        if (s.indexOf("set-volume") >= 0 && s.indexOf("%+") >= 0) return "Volume up"
        if (s.indexOf("set-volume") >= 0 && s.indexOf("%-") >= 0) return "Volume down"
        if (s.startsWith("wf-recorder")) {
            return s.indexOf(" -a") >= 0 ? "Record screen + audio" : "Record screen"
        }
        if (s.indexOf("ydotool type") >= 0) return "Paste latest clipboard"

        return s
    }
}
