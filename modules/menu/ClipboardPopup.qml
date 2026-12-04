pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland._WlrLayerShell
import Quickshell.Hyprland
import "../../config"
import "../../services"
import "../common"

// Clipboard history popup backed by cliphist. Lists pinned entries first, then
// history, filters as you type, and copies the chosen entry back through
// wl-copy. Super+V toggles it (see the Hyprland keybind + clipboard IPC).
PanelWindow {
    id: win

    required property ShellScreen targetScreen

    readonly property HyprlandMonitor _monitor: Hyprland.monitorFor(win.screen)
    readonly property int _pad: 12
    readonly property int _rowH: 42
    property string _error: ""

    // Transient footer message (pin result, missing tool, …).
    property string _status: ""
    property bool _statusOk: true

    // "Clear history" arms on first click, wipes on the second. Pins survive.
    property bool _clearArmed: false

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

    Connections {
        target: ClipboardPins
        function onChanged() { _grid.rebuild(_searchField.text) }
        function onPinFinished(ok, message) { win._showStatus(message, ok) }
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
            + 8 + 20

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
                    if (_grid._filtered.length > 0) {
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
                    Keys.onSpacePressed: {
                        const list = _grid._filtered
                        const idx = _listView.currentIndex
                        if (idx >= 0 && idx < list.length) {
                            win._togglePin(list[idx])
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
                                            ? (modelData.pinned
                                                ? ClipboardPins.fileUrl(modelData)
                                                : (win._thumbs[modelData.id] ?? ""))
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
                                    id: _pinBtn
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 20; height: 20
                                    visible: modelData.pinned || _hov.hovered || ListView.isCurrentItem

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: 5
                                        color: _pinHover.hovered
                                            ? Theme.withAlpha(Theme.accent, 0.18)
                                            : "transparent"

                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData.pinned ? "󰐃" : "󰐄"
                                            color: modelData.pinned
                                                ? Theme.accent
                                                : _pinHover.hovered
                                                    ? Theme.text
                                                    : Theme.withAlpha(Theme.subtext, 0.55)
                                            font.family: Settings.font
                                            font.pixelSize: Settings.fontSize - 2
                                            renderType: Text.NativeRendering
                                        }
                                    }

                                    HoverHandler { id: _pinHover; cursorShape: Qt.PointingHandCursor }
                                    TapHandler { onTapped: win._togglePin(modelData) }
                                }

                                Item {
                                    id: _deleteBtn
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 20; height: 20
                                    visible: !modelData.pinned && (_hov.hovered || ListView.isCurrentItem)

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
                            if (modelData.isImage && !modelData.pinned)
                                win._requestThumb(modelData.id)
                        }
                    }

                    Item {
                        id: _grid
                        property var _history: []
                        property var _filtered: []
                        property int count: _filtered.length

                        function rebuild(text: string): void {
                            const q = (text || "").trim().toLowerCase()
                            const pinnedSources = ({})
                            const out = []
                            const pins = ClipboardPins.pins

                            for (let i = 0; i < pins.length; i++) {
                                const p = pins[i]
                                pinnedSources[String(p.sourceId)] = true
                                if (q.length === 0 || (p.preview || "").toLowerCase().includes(q)) {
                                    out.push({
                                        key: "p:" + p.id,
                                        pinId: String(p.id),
                                        id: String(p.id),
                                        file: p.file,
                                        preview: p.preview,
                                        mime: p.mime,
                                        isImage: p.isImage,
                                        pinned: true
                                    })
                                }
                            }

                            for (let i = 0; i < _history.length; i++) {
                                const h = _history[i]
                                if (pinnedSources[String(h.id)]) continue
                                if (q.length === 0 || (h.preview || "").toLowerCase().includes(q))
                                    out.push(h)
                            }

                            _filtered = out
                            if (typeof _listView !== "undefined" && _listView !== null
                                    && _listView.currentIndex >= out.length)
                                _listView.currentIndex = -1
                        }

                        function setHistory(list: var): void {
                            _history = list
                            rebuild(_searchField.text)
                        }
                    }
                }

                Text {
                    anchors.centerIn: parent
                    visible: _grid._filtered.length === 0
                    text: _error.length > 0
                        ? _error
                        : (_grid._history.length === 0 && ClipboardPins.pins.length === 0)
                            ? "Clipboard history is empty"
                            : "No matches"
                    color: Theme.withAlpha(Theme.subtext, 0.5)
                    font.family: Settings.font
                    font.pixelSize: Settings.fontSize
                    renderType: Text.NativeRendering
                }
            }

            Row {
                id: _footer
                width: parent.width
                height: 20

                Text {
                    width: parent.width - _clearBtn.width - 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: win._status.length > 0
                        ? win._status
                        : "Space pins · Delete removes"
                    color: win._status.length > 0
                        ? Theme.withAlpha(win._statusOk ? Theme.accent : Theme.error, 0.85)
                        : Theme.withAlpha(Theme.subtext, 0.45)
                    font.family: Settings.font
                    font.pixelSize: Settings.fontSize - 3
                    elide: Text.ElideRight
                    renderType: Text.NativeRendering
                }

                Item {
                    id: _clearBtn
                    width: _clearText.implicitWidth + 10
                    height: parent.height

                    Text {
                        id: _clearText
                        anchors.centerIn: parent
                        text: win._clearArmed ? "Confirm clear?" : "Clear history"
                        color: win._clearArmed
                            ? Theme.error
                            : _clearHover.hovered
                                ? Theme.text
                                : Theme.withAlpha(Theme.subtext, 0.65)
                        font.family: Settings.font
                        font.pixelSize: Settings.fontSize - 3
                        font.weight: win._clearArmed ? Font.DemiBold : Font.Normal
                        renderType: Text.NativeRendering
                    }

                    HoverHandler { id: _clearHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: win._requestClear() }
                }
            }
        }
    }

    Process {
        id: _listProc
        stdout: StdioCollector { id: _listOut }
        onExited: (code) => {
            if (code === 0) {
                _grid.setHistory(win._parse(_listOut.text || ""))
            } else {
                _grid.setHistory([])
                win._error = "Could not read clipboard history"
                win._showStatus(win._error, false)
            }
        }
    }

    Process {
        id: _deleteProc
        onExited: (code) => { if (code === 0) win._reload() }
    }

    Process {
        id: _wipeProc
        onExited: (code) => {
            if (code === 0) {
                _grid.setHistory([])
                win._showStatus("Clipboard history cleared", true)
            } else {
                win._showStatus("Could not clear history", false)
            }
        }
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

    Timer {
        id: _statusTimer
        interval: 3000
        onTriggered: win._status = ""
    }

    Timer {
        id: _clearTimer
        interval: 4000
        onTriggered: win._clearArmed = false
    }

    function _activate(): void {
        _searchField.text = ""
        _error = ""
        _status = ""
        _clearArmed = false
        _grid.rebuild("")
        _focusTimer.restart()
        void ClipboardPins.pins
        if (_missingCliphist) {
            _grid.setHistory([])
            if (ClipboardPins.pins.length === 0)
                _error = "Install cliphist to use clipboard history"
            return
        }
        if (_missingWlCopy)
            _showStatus("Install wl-clipboard to copy", false)
        _reload()
    }

    function _reload(): void {
        // Opening can call _activate twice (Component.onCompleted and
        // visibleChanged). Re-execing would SIGTERM the in-flight list and
        // surface a spurious failure, so let the running one finish.
        if (_listProc.running) return
        _listProc.exec(["cliphist", "list"])
    }

    function _showStatus(message: string, ok: bool): void {
        _status = message
        _statusOk = ok
        _statusTimer.restart()
    }

    function _delete(entry): void {
        if (!entry) return
        if (entry.pinned) {
            ClipboardPins.unpin(entry.pinId)
            _showStatus("Unpinned", true)
            return
        }
        _deleteProc.exec(["bash", "-c",
            'printf "%s\\n" "$1" | cliphist delete', "bash", String(entry.id)])
    }

    function _togglePin(entry): void {
        if (!entry) return
        if (entry.pinned) {
            ClipboardPins.unpin(entry.pinId)
            _showStatus("Unpinned", true)
            return
        }
        ClipboardPins.pin(entry)
    }

    function _requestClear(): void {
        if (!_clearArmed) {
            _clearArmed = true
            _clearTimer.restart()
            return
        }
        _clearArmed = false
        _clearTimer.stop()
        if (!_wipeProc.running) _wipeProc.exec(["cliphist", "wipe"])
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
        void ClipboardPins.pins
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
            out.push({
                key: "h:" + id,
                id: id,
                preview: preview,
                mime: mime,
                isImage: mime.length > 0,
                pinned: false
            })
        }
        return out
    }

    function _copy(entry): void {
        if (!entry) return
        if (_missingWlCopy) {
            _showStatus("Install wl-clipboard to copy", false)
            return
        }
        if (entry.pinned) {
            const path = ClipboardPins.contentPath(entry)
            const script = entry.mime.length > 0
                ? 'wl-copy --type "$2" < "$1"'
                : 'wl-copy < "$1"'
            Quickshell.execDetached(["bash", "-c", script, "bash", path, entry.mime || ""])
        } else {
            const script = entry.mime.length > 0
                ? 'cliphist decode "$1" | wl-copy --type "$2"'
                : 'cliphist decode "$1" | wl-copy'
            Quickshell.execDetached(["bash", "-c", script, "bash", String(entry.id), entry.mime || ""])
        }
        ClipboardState.close()
    }
}
