pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "LyricsLogic.js" as Logic

// Synced lyrics for the current MPRIS track, fetched from LRCLIB (no API key).
// Lines are parsed once and cached in memory and in ~/.cache/Flawed-Shell so
// reopening a track is instant. The media popup owns the presentation; this
// singleton only tracks the track and the current line.
Singleton {
    id: root

    readonly property bool enabled: ShellSettings.mediaLyrics
    // Read at shell startup so this singleton warms the cache for the current
    // track even before the media popup is opened.
    readonly property bool armed: true
    property var lines: []
    readonly property bool available: lines.length > 0
    readonly property int lineIndex: Logic.lineIndexAt(lines, Media.positionNow)

    readonly property string trackKey: Logic.cacheKey(Media.title, Media.artist, Media.album)

    property var _cache: ({})
    property string _activeKey: ""
    property string _requestKey: ""
    property bool _loading: false
    property bool _queued: false
    property bool _cacheLoaded: false
    property bool _savePending: false
    property int _attempts: 0

    readonly property string _cacheDir: {
        const env = Quickshell.env("XDG_CACHE_HOME")
        const base = (env && String(env).length > 0)
            ? String(env)
            : String(Quickshell.env("HOME")) + "/.cache"
        return base + "/Flawed-Shell"
    }
    readonly property string _cachePath: _cacheDir + "/lyrics.json"

    // Called by the popup when it opens so a track whose first fetch failed gets
    // another chance without waiting for a track change.
    function ensure(): void { root._sync() }

    function _sync(): void {
        _fetchTimer.stop()

        if (!root.enabled || !Media.available || Media.title.length === 0) {
            root._activeKey = ""
            root.lines = []
            return
        }

        const key = root.trackKey
        if (Object.prototype.hasOwnProperty.call(root._cache, key)) {
            root._activeKey = key
            root.lines = root._cache[key].lines || []
            return
        }

        if (key === root._activeKey && (root._loading || root._queued)) return

        if (key !== root._activeKey) root._attempts = 0
        root._activeKey = key
        root.lines = []
        _fetchTimer.restart()
    }

    onTrackKeyChanged: _sync()
    onEnabledChanged: _sync()
    Component.onCompleted: root._sync()
    Connections {
        target: Media
        function onAvailableChanged() { root._sync() }
    }
    Connections {
        target: Network
        function onConnectedChanged() { if (Network.connected) root._sync() }
    }

    Timer { id: _fetchTimer; interval: 300; onTriggered: root._fetch() }
    Timer {
        id: _retryTimer
        interval: 30000
        onTriggered: if (root.enabled && root._requestKey === root.trackKey) root._fetch()
    }

    function _fetch(): void {
        if (!root.enabled || root.trackKey.length === 0) return
        if (!Network.connected) return
        if (_fetchProc.running) { root._queued = true; return }

        root._requestKey = root.trackKey
        root._loading = true
        root._attempts++

        const args = [
            "curl", "-sS", "--max-time", "8",
            "-H", "User-Agent: Flawed-Shell/1.0 (lyrics)",
            "--get", "https://lrclib.net/api/search",
            "--data-urlencode", "track_name=" + Media.title
        ]
        if (Media.artist.length > 0)
            args.push("--data-urlencode", "artist_name=" + Media.artist)
        if (Media.album.length > 0)
            args.push("--data-urlencode", "album_name=" + Media.album)
        _fetchProc.exec(args)
    }

    Process {
        id: _fetchProc
        stdout: StdioCollector { id: _out }
        onExited: (code) => {
            root._loading = false
            const key = root._requestKey
            if (code === 0 && key === root.trackKey)
                root._apply(key, _out.text || "")
            else if (code !== 0 && root.enabled && key === root.trackKey
                     && root._attempts < 3)
                _retryTimer.restart()

            if (root._queued) {
                root._queued = false
                if (key !== root.trackKey) Qt.callLater(root._fetch)
            }
        }
    }

    function _apply(key: string, text: string): void {
        let list = []
        try {
            const parsed = JSON.parse(text)
            if (Array.isArray(parsed)) list = parsed
        } catch (e) { list = [] }

        const best = Logic.pickCandidate(list, Media.length)
        const parsedLines = best ? Logic.parseLrc(best.syncedLyrics) : []
        root._cache[key] = {
            lines: parsedLines,
            at: Date.now(),
            title: best ? (best.trackName || "") : ""
        }

        if (key === root.trackKey) root.lines = parsedLines
        if (parsedLines.length > 0) root._saveSoon()
    }

    // ── Persistent cache ────────────────────────────────────────────────────
    // One JSON map keyed by the track identity, pruned to the 80 most recent
    // entries. Failures are silent: lyrics are an extra, never a blocker.

    function _loadCache(text: string): void {
        try {
            const data = JSON.parse(text)
            if (data && typeof data === "object" && !Array.isArray(data)) {
                for (const k in data) {
                    if (!Object.prototype.hasOwnProperty.call(root._cache, k))
                        root._cache[k] = data[k]
                }
            }
        } catch (e) { /* corrupt cache: ignore and refetch */ }
        root._cacheLoaded = true
        if (root._savePending) { root._savePending = false; root._saveSoon() }
        if (root._activeKey.length > 0) root._sync()
    }

    function _saveSoon(): void {
        if (!root._cacheLoaded) { root._savePending = true; return }
        _saveTimer.restart()
    }

    function _saveCache(): void {
        const entries = []
        for (const k in root._cache) {
            const e = root._cache[k]
            if (!e || !Array.isArray(e.lines) || e.lines.length === 0) continue
            entries.push({ k: k, at: Number(e.at) || 0, lines: e.lines, title: e.title || "" })
        }
        entries.sort((a, b) => b.at - a.at)

        const out = {}
        for (let i = 0; i < entries.length && i < 80; i++) {
            const e = entries[i]
            out[e.k] = { at: e.at, lines: e.lines, title: e.title }
        }
        _cacheFile.setText(JSON.stringify(out))
    }

    Timer { id: _saveTimer; interval: 800; onTriggered: root._saveCache() }

    FileView {
        id: _cacheFile
        path: root._cachePath
        atomicWrites: true
        printErrors: false
        onLoaded: root._loadCache(_cacheFile.text())
        onLoadFailed: {
            root._cacheLoaded = true
            if (root._savePending) { root._savePending = false; root._saveSoon() }
        }
    }

    // The cache directory is created by the installer/theme writer, but make
    // sure a first run can still persist lyrics.
    Process {
        id: _mkdirProc
        command: ["mkdir", "-p", root._cacheDir]
        Component.onCompleted: running = true
        onExited: (code) => { if (code === 0) _cacheFile.reload() }
    }
}
