pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Persistent clipboard pins. A pin copies the cliphist entry into our own
// state directory instead of storing its id, so pins survive "clear history"
// and entries being evicted from cliphist.
Singleton {
    id: root

    property bool ready: false
    property var pins: []          // newest first
    signal changed()
    signal pinFinished(bool ok, string message)

    readonly property string _stateDir: {
        const base = Quickshell.env("XDG_STATE_HOME")
            || ((Quickshell.env("HOME") || "") + "/.local/state")
        return base + "/flawed-shell/clipboard"
    }
    readonly property string _pinDir: _stateDir + "/pins"

    property bool _dirReady: false
    property bool _savePending: false

    function contentPath(entry): string {
        return root._pinDir + "/" + entry.file
    }

    function fileUrl(entry): string {
        return "file://" + root.contentPath(entry)
    }

    function _extFor(mime: string): string {
        switch (mime) {
        case "image/jpeg": return "jpg"
        case "image/gif":  return "gif"
        case "image/webp": return "webp"
        case "image/bmp":  return "bmp"
        case "image/svg+xml": return "svg"
        case "image/tiff": return "tiff"
        default:           return "png"
        }
    }

    function pin(entry): void {
        if (!entry || entry.pinned) return
        if (!root.ready) { root.pinFinished(false, "Pins are still loading"); return }
        if (_pinProc.running) { root.pinFinished(false, "Wait for the current pin"); return }

        const id = Date.now().toString(36) + Math.random().toString(36).slice(2, 6)
        const file = id + "." + (entry.isImage ? root._extFor(entry.mime || "") : "txt")
        _pinProc._id = id
        _pinProc._file = file
        _pinProc._entry = {
            sourceId: String(entry.id),
            preview: entry.preview || "",
            mime: entry.mime || "",
            isImage: !!entry.isImage
        }
        _pinProc.exec(["bash", "-c",
            'cliphist decode "$1" > "$2"',
            "bash", String(entry.id), root._pinDir + "/" + file])
    }

    function unpin(pinId: string): void {
        const removed = root.pins.find(p => String(p.id) === String(pinId))
        if (!removed) return
        root.pins = root.pins.filter(p => String(p.id) !== String(pinId))
        root._save()
        _rmProc.exec(["rm", "-f", root.contentPath(removed)])
        root.changed()
    }

    function _parse(text: string): void {
        try {
            const j = JSON.parse(text || "{}")
            const arr = Array.isArray(j) ? j : (Array.isArray(j.pins) ? j.pins : [])
            root.pins = arr
                .filter(p => p && p.id !== undefined && p.file)
                .map(p => ({
                    id: String(p.id),
                    sourceId: p.sourceId === undefined ? "" : String(p.sourceId),
                    preview: p.preview || "",
                    mime: p.mime || "",
                    isImage: !!p.isImage,
                    file: String(p.file),
                    created: Number(p.created) || 0
                }))
        } catch (e) {
            root.pins = []
        }
        root.ready = true
        root.changed()
    }

    function _save(): void {
        if (!root._dirReady) { root._savePending = true; return }
        _manifest.setText(JSON.stringify({ version: 1, pins: root.pins }, null, 2) + "\n")
    }

    Component.onCompleted: _mkdirProc.exec(["mkdir", "-p", root._pinDir])

    Process {
        id: _mkdirProc
        onExited: (code) => {
            root._dirReady = code === 0
            if (root._savePending) { root._savePending = false; root._save() }
            // The first load can run before mkdir; retry once the directory exists.
            _manifest.reload()
        }
    }

    FileView {
        id: _manifest
        path: root._stateDir + "/pins.json"
        atomicWrites: true
        blockWrites: true
        printErrors: false
        onLoaded: root._parse(_manifest.text())
        onLoadFailed: {
            if (!root.ready) { root.pins = []; root.ready = true }
        }
    }

    Process {
        id: _pinProc
        property var _entry: null
        property string _id: ""
        property string _file: ""
        onExited: (code) => {
            const e = _pinProc._entry
            if (code === 0 && e) {
                const list = root.pins.slice()
                list.unshift({
                    id: _pinProc._id,
                    sourceId: e.sourceId,
                    preview: e.preview,
                    mime: e.mime,
                    isImage: e.isImage,
                    file: _pinProc._file,
                    created: Date.now()
                })
                root.pins = list
                root._save()
                root.changed()
                root.pinFinished(true, e.isImage ? "Pinned image" : "Pinned")
            } else {
                root.pinFinished(false, "Could not pin entry")
            }
            _pinProc._entry = null
        }
    }

    Process { id: _rmProc }
}
