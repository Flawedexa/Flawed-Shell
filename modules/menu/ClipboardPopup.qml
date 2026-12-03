pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland._WlrLayerShell
import Quickshell.Hyprland
import "../../config"
import "../../services"
import "../common"

// Clipboard history popup backed by cliphist. Lists text and image entries,
// filters as you type, and copies the chosen entry back through wl-copy.
// Super+V toggles it (see the Hyprland keybind + the clipboard IPC handler).
PanelWindow {
    id: win

    required property ShellScreen targetScreen

    readonly property HyprlandMonitor _monitor: Hyprland.monitorFor(win.screen)
    readonly property int _pad: 12
    readonly property int _rowH: 42
    property string _error: ""

    // Decoded image thumbnails, keyed by cliphist id. Files are cached on disk
    // so reopening the popup only regenerates entries that aren't loaded yet.
    property var _thumbs: ({})
    property var _thumbQueue: []
    property bool _thumbBusy: false
    readonly property string _thumbDir: {
        const base = Quickshell.env("XDG_CACHE_HOME")
            || ((Quickshell.env("HOME") || "") + "/.cache")
        return base + "/flawed-shell/clipthumbs"
    }
    readonly property bool _missingCliphist: SystemTools.ready && !SystemTools.hasCliphist
    readonly property bool _missingWlCopy:   SystemTools.ready && !SystemTools.hasWlCopy

    Connections {
        target: win._monitor
        function onActiveWorkspaceChanged() { if (ClipboardState.open) ClipboardState.close() }
    }

    screen:        targetScreen
    color:         "transparent"
    exclusiveZone: -1
    WlrLayershell.namespace: "flawed-clipboard"
    WlrLayershell.keyboardFocus: ClipboardState.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    visible: ClipboardState.open || card.opacity > 0.001

    anchors { top: true; left: true; right: true; bottom: true }

    Shortcut { sequence: "Escape"; context: Qt.ApplicationShortcut; enabled: ClipboardState.open; onActivated: ClipboardState.close() }

    Connections {
        target: MenuState
        function onOpenChanged() { if (MenuState.open && ClipboardState.open) ClipboardState.close() }
    }
    Connections {
        target: LauncherState
        function onOpenChanged() { if (LauncherState.open && ClipboardState.open) ClipboardState.close() }
    }

    Item { id: _fillArea; anchors.fill: parent }
    mask: Region { item: ClipboardState.open ? _fillArea : null }

    OutsideTapDismiss {
        state: ClipboardState
        card: card
    }

    Loader {
        active: ClipboardState.open && ShellSettings.barFloating && ShellSettings.barShadow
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
        open: ClipboardState.open
        anchorX: ClipboardState.anchorX
        barBottom: ShellSettings.barPosition === "bottom"

        width: 380
        height: win._pad * 2 + _searchField.height + 8
            + Math.min(Math.max(_grid._filtered.length, 1), 8) * win._rowH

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

                onTextChanged: _grid.filter(text)

                Keys.onEscapePressed: {
                    event.accepted = true
                    if (_searchField.text.length > 0) {
                        _searchField.text = ""
                        _grid.filter("")
                    } else {
                        ClipboardState.close()
                    }
                }
                Keys.onReturnPressed: {
                    event.accepted = true
                    const list = _grid._filtered
                    if (list.length > 0) win._copy(list[0])
                }
                Keys.onEnterPressed: {
                    event.accepted = true
                    const list = _grid._filtered
                    if (list.length > 0) win._copy(list[0])
                }
                Keys.onDownPressed: {
                    event.accepted = true
                    _listView.currentIndex = 0
                    _listView.forceActiveFocus()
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
                    text: "󰅍"
                    color: Theme.withAlpha(Theme.subtext, 0.55)
                    font.family: Settings.font
                    font.pixelSize: Settings.fontSize + 1
                    renderType: Text.NativeRendering
                }

                Text {
                    anchors.left: parent.left; anchors.leftMargin: 32
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Search clipboard…"
                    color: Theme.withAlpha(Theme.subtext, 0.35)
                    font.family: Settings.font
                    font.pixelSize: Settings.fontSize
                    renderType: Text.NativeRendering
                    visible: _searchField.text.length === 0
                }
            }

            Item {
                width: parent.width
                height: Math.min(Math.max(_grid._filtered.length, 1), 8) * win._rowH

                ListView {
                    id: _listView
                    anchors.fill: parent
                    clip: true
                    model: _grid._filtered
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
                    Keys.onReturnPressed: {
                        event.accepted = true
                        const list = _grid._filtered
                        const idx = _listView.currentIndex
                        if (idx >= 0 && idx < list.length) win._copy(list[idx])
                    }
                    Keys.onEnterPressed: {
                        event.accepted = true
                        const list = _grid._filtered
                        const idx = _listView.currentIndex
                        if (idx >= 0 && idx < list.length) win._copy(list[idx])
                    }
                    Keys.onEscapePressed: {
                        event.accepted = true
                        _searchField.forceActiveFocus()
                        _searchField.selectAll()
                    }
                    Keys.onDeletePressed: {
                        const list = _grid._filtered
                        const idx = _listView.currentIndex
                        if (idx >= 0 && idx < list.length) {
                            win._delete(list[idx])
                            event.accepted = true
                        }
                    }

                    delegate: Item {
                        required property int index
                        required property var modelData

                        width: _listView.width
                        height: win._rowH

                        Rectangle {
                            anchors.fill: parent
                            anchors.leftMargin: 2; anchors.rightMargin: 2
                            radius: 8
                            color: _hov.hovered || ListView.isCurrentItem
                                ? Theme.withAlpha(Theme.accent, 0.12)
                                : "transparent"
                            Behavior on color { ColorAnimation { duration: Motion.fast } }

                            HoverHandler { id: _hov; cursorShape: Qt.PointingHandCursor }

                            TapHandler { onTapped: win._copy(modelData) }

                            Item {
                                id: _icon
                                anchors.left: parent.left; anchors.leftMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                width: 24; height: 24

                                Rectangle {
                                    anchors.fill: parent
                                    visible: modelData.isImage
                                    radius: 4
                                    color: Theme.withAlpha(Theme.subtext, 0.08)
                                    clip: true

                                    Image {
                                        anchors.fill: parent
                                        source: modelData.isImage
                                            ? (win._thumbs[modelData.id] ?? "")
                                            : ""
                                        sourceSize.width: 48
                                        sourceSize.height: 48
                                        asynchronous: true
                                        fillMode: Image.PreserveAspectCrop
                                    }
                                }

                                Text {
                                    visible: !modelData.isImage
                                    anchors.centerIn: parent
                                    text: "󰅍"
                                    color: Theme.withAlpha(Theme.subtext, 0.6)
                                    font.family: Settings.font
                                    font.pixelSize: Settings.fontSize + 2
                                    renderType: Text.NativeRendering
                                }
                            }

                            Text {
                                anchors.left: _icon.right; anchors.leftMargin: 8
                                anchors.right: _actions.left; anchors.rightMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                text: modelData.preview
                                textFormat: Text.PlainText
                                color: Theme.text
                                font.family: Settings.font
                                font.pixelSize: Settings.fontSize
                                elide: Text.ElideRight
                                maximumLineCount: 1
                                renderType: Text.NativeRendering
                            }

                            Row {
                                id: _actions
                                anchors.right: parent.right; anchors.rightMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 8

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: modelData.isImage
                                    text: "image"
                                    color: Theme.withAlpha(Theme.accent, 0.75)
                                    font.family: Settings.font
                                    font.pixelSize: Settings.fontSize - 3
                                    font.weight: Font.DemiBold
                                    renderType: Text.NativeRendering
                                }

                                Item {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 20; height: 20
                                    visible: _hov.hovered || ListView.isCurrentItem

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: 5
                                        color: _delHover.hovered
                                            ? Theme.withAlpha(Theme.error, 0.18)
                                            : "transparent"

                                        Text {
                                            anchors.centerIn: parent
                                            text: "󰆴"
                                            color: _delHover.hovered
                                                ? Theme.error
                                                : Theme.withAlpha(Theme.subtext, 0.55)
                                            font.family: Settings.font
                                            font.pixelSize: Settings.fontSize - 3
                                            renderType: Text.NativeRendering
                                        }
                                    }

                                    HoverHandler { id: _delHover; cursorShape: Qt.PointingHandCursor }
                                    TapHandler { onTapped: win._delete(modelData) }
                                }
                            }
                        }

                        Keys.onReturnPressed: {
                            win._copy(modelData)
                            event.accepted = true
                        }

                        Component.onCompleted: {
                            if (modelData.isImage) win._requestThumb(modelData.id)
                        }
                    }

                    Item {
                        id: _grid
                        property var _all: []
                        property var _filtered: []
                        property int count: _filtered.length

                        function filter(text: string): void {
                            const q = text.trim().toLowerCase()
                            _filtered = q.length === 0
                                ? _all.slice()
                                : _all.filter(e => (e.preview || "").toLowerCase().includes(q))
                        }

                        function setAll(list: var): void {
                            _all = list
                            filter(_searchField.text)
                        }
                    }
                }

                Text {
                    anchors.centerIn: parent
                    visible: _grid._filtered.length === 0
                    text: _error.length > 0
                        ? _error
                        : _grid._all.length === 0 ? "Clipboard history is empty" : "No matches"
                    color: Theme.withAlpha(Theme.subtext, 0.5)
                    font.family: Settings.font
                    font.pixelSize: Settings.fontSize
                    renderType: Text.NativeRendering
                }
            }
        }
    }

    Process {
        id: _listProc
        stdout: StdioCollector { id: _listOut }
        onExited: (code) => {
            if (code === 0) {
                _grid.setAll(win._parse(_listOut.text || ""))
            } else {
                _grid.setAll([])
                win._error = "Could not read clipboard history"
            }
        }
    }

    Process {
        id: _deleteProc
        onExited: (code) => { if (code === 0) win._reload() }
    }

    Process {
        id: _thumbProc
        property string _id: ""
        onExited: (code) => {
            const id = _thumbProc._id
            win._thumbBusy = false
            if (code === 0 && id.length > 0) {
                const m = Object.assign({}, win._thumbs)
                m[id] = "file://" + win._thumbDir + "/" + id + ".png"
                win._thumbs = m
            }
            win._pumpThumbs()
        }
    }

    Process { id: _pruneProc }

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
        _grid.filter("")
        _focusTimer.restart()
        if (_missingCliphist) {
            _grid.setAll([])
            _error = "Install cliphist to use clipboard history"
            return
        }
        if (_missingWlCopy) {
            _grid.setAll([])
            _error = "Install wl-clipboard to copy from history"
            return
        }
        _reload()
    }

    function _reload(): void {
        _listProc.exec(["cliphist", "list"])
    }

    function _delete(entry): void {
        if (!entry) return
        _deleteProc.exec(["bash", "-c",
            'printf "%s\\n" "$1" | cliphist delete', "bash", String(entry.id)])
    }

    function _requestThumb(id): void {
        if (!id || _thumbs[id] !== undefined) return
        if (_thumbQueue.indexOf(id) >= 0) return
        _thumbQueue.push(id)
        _pumpThumbs()
    }

    function _pumpThumbs(): void {
        if (_thumbBusy || _thumbQueue.length === 0) return
        const id = _thumbQueue.shift()
        if (_thumbs[id] !== undefined) { _pumpThumbs(); return }
        _thumbBusy = true
        _thumbProc._id = id
        _thumbProc.exec(["bash", "-c",
            'mkdir -p "$1" && cliphist decode "$2" > "$1/$2.png"',
            "bash", _thumbDir, id])
    }

    onVisibleChanged: {
        if (visible && ClipboardState.open) _activate()
    }
    Component.onCompleted: {
        if (ClipboardState.open) _activate()
        // Thumbnails duplicate image entries; drop ones no longer in recent use.
        _pruneProc.exec(["bash", "-c",
            'find "$1" -type f -mtime +14 -delete 2>/dev/null || true',
            "bash", _thumbDir])
    }

    function _mimeFor(ext): string {
        switch (ext) {
        case "png":  return "image/png"
        case "jpg":
        case "jpeg": return "image/jpeg"
        case "gif":  return "image/gif"
        case "webp": return "image/webp"
        case "bmp":  return "image/bmp"
        case "svg":  return "image/svg+xml"
        case "tif":
        case "tiff": return "image/tiff"
        default:     return ""
        }
    }

    function _parse(text: string): var {
        const out = []
        const lines = text.split("\n")
        for (let i = 0; i < lines.length; i++) {
            const line = lines[i]
            if (line.length === 0) continue
            const tab = line.indexOf("\t")
            if (tab < 1) continue
            const id = line.slice(0, tab)
            if (!/^\d+$/.test(id)) continue
            const raw = line.slice(tab + 1)
            let preview = raw
            let mime = ""
            const m = raw.match(/^\[\[ binary data .*? ([A-Za-z0-9]+)(?: (\d+)x(\d+))? \]\]$/)
            if (m) {
                mime = _mimeFor(m[1].toLowerCase())
                const dims = (m[2] && m[3]) ? " · " + m[2] + "×" + m[3] : ""
                preview = (mime.length > 0 ? "Image" : "Binary data") + dims
            }
            out.push({ id: id, preview: preview, mime: mime, isImage: mime.length > 0 })
        }
        return out
    }

    function _copy(entry): void {
        if (!entry) return
        if (_missingWlCopy) {
            _grid.setAll([])
            _error = "Install wl-clipboard to copy from history"
            return
        }
        const script = entry.mime.length > 0
            ? 'cliphist decode "$1" | wl-copy --type "$2"'
            : 'cliphist decode "$1" | wl-copy'
        Quickshell.execDetached(["bash", "-c", script, "bash", String(entry.id), entry.mime || ""])
        ClipboardState.close()
    }
}
