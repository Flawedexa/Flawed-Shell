pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

Singleton {
    id: root

    property real stepPct: 0.05

    readonly property PwNode     sink:  Pipewire.defaultAudioSink
    readonly property PwNodeAudio audio: sink ? sink.audio : null
    readonly property bool ready: audio !== null

    property real targetVolume: ready ? audio.volume : 0
    property bool pendingApply: false
    property bool _componentReady: false

    readonly property real effectiveVolume: Math.max(0, Math.min(1.0,
        pendingApply ? targetVolume : (ready ? audio.volume : 0)))
    // optimistic mute, flips immediately, confirmed async by Pipewire
    property bool _pendingMuted: false
    property bool _desiredMuted: false
    property bool _muteWritePending: false
    // Bound the confirm-retry timers, a sink that never acks must not self-rearm forever.
    readonly property int _maxConfirmRetries: 6
    property int _volRetries: 0
    property int _muteRetries: 0
    readonly property bool muted: ready ? _pendingMuted : false
    readonly property real uiVolume: Math.max(0, Math.min(1, muted ? 0 : effectiveVolume))

    readonly property string icon:
        !ready                   ? "󰖁" :
        muted || uiVolume === 0  ? "󰖁" :
        uiVolume < 0.33          ? "󰕿" :
        uiVolume < 0.66          ? "󰖀" : "󰕾"
    readonly property string label: ready ? `${Math.round(uiVolume * 100)}%` : "--%"
    readonly property string sinkName: sink ? (sink.description || "") : ""

    // ── Output devices ──────────────────────────────────────────────────────
    // A handful of stable device nodes (not per-app streams), so enumerating and
    // tracking them costs effectively nothing at idle.
    readonly property var sinks: {
        const out = []
        const all = Pipewire.nodes.values
        for (let i = 0; i < all.length; i++) {
            const n = all[i]
            if (n && n.isSink && !n.isStream) out.push(n)
        }
        return out
    }
    readonly property int sinkCount: sinks.length

    // Shape for the SelectRow dropdown: [{ value: node, label }].
    readonly property var sinkModel: sinks.map(n => ({ value: n, label: root.sinkLabel(n) }))

    PwObjectTracker { objects: root.sinks }

    function setSink(node): void {
        if (node) Pipewire.preferredDefaultAudioSink = node
    }

    function sinkLabel(node): string {
        if (!node) return ""
        return node.description || node.nickname || node.name || "Output"
    }

    // ── Playback streams ────────────────────────────────────────────────────
    // One node per app stream (browser tab, player, game…). Unlike sinks these
    // appear and disappear with playback, so the tracker follows the live list.
    readonly property var streams: {
        const out = []
        const all = Pipewire.nodes.values
        for (let i = 0; i < all.length; i++) {
            const n = all[i]
            // Pipewire streams carry no media.class in the QML property map, so
            // use the direction flag: playback streams report isSink, capture
            // streams (mics, cava) do not.
            if (!n || !n.isStream || !n.isSink) continue
            const cls = String(n.properties["media.class"] || "")
            if (cls.length > 0 && cls.indexOf("Stream/Output/Audio") !== 0) continue
            out.push(n)
        }
        // id order is stable while the node exists; sorting by app name would
        // make the array depend on properties and rebuild on every update.
        out.sort((a, b) => a.id - b.id)
        return out
    }
    readonly property int streamCount: streams.length

    PwObjectTracker { objects: root.streams }

    function streamAppName(node): string {
        if (!node) return ""
        const p = node.properties || {}
        const app = String(p["application.name"] || "")
        const bin = String(p["application.process.binary"] || "")
        // The process binary is usually the better label (Discord reports
        // "WEBRTC VoiceEngine" as its app name, and games report "FMOD Ex App"),
        // but only look up a desktop entry for it: heuristicLookup("Spotify")
        // matches the launcher entry, not the player.
        if (bin.length > 0) {
            const de = DesktopEntries.heuristicLookup(bin)
            if (de && de.name && de.name.length > 0) return de.name
            return bin
        }
        if (app.length > 0) return app
        return String(p["node.name"] || node.description || "Audio")
    }

    function streamDetail(node): string {
        if (!node) return ""
        const p = node.properties || {}
        const media = String(p["media.name"] || "")
        if (media.length === 0) return ""
        const lower = media.toLowerCase()
        const generic = ["mixer stream", "playstream", "audio stream", "playback", "output", "audio"]
        if (generic.indexOf(lower) >= 0) return ""
        // Browsers put the tab title here, which is exactly what we want; skip
        // the values that merely repeat the app/node identity.
        if (lower === root.streamAppName(node).toLowerCase()) return ""
        if (lower === String(p["application.name"] || "").toLowerCase()) return ""
        if (lower === String(p["node.name"] || "").toLowerCase()) return ""
        return media
    }

    function streamIcon(node): string {
        if (!node) return ""
        const p = node.properties || {}
        const hint = String(p["application.icon-name"]
            || p["application.process.binary"]
            || p["application.name"]
            || "")
        if (hint.length === 0) return ""
        const de = DesktopEntries.heuristicLookup(hint)
        const icon = (de && de.icon) ? de.icon : hint
        return Quickshell.iconPath(icon, true) || ""
    }

    // Throttle per-stream writes the same way the master volume is throttled:
    // a fast drag otherwise floods PipeWire and some updates are dropped.
    property var _pendingStreams: ({})
    function setStreamVolume(node, v: real): void {
        if (!node || !node.audio) return
        v = Math.max(0, Math.min(1, v))
        if (node.audio.muted && v > 0) node.audio.muted = false
        root._pendingStreams[String(node.id)] = ({ node: node, v: v })
        if (!_streamWrite.running) {
            node.audio.volume = v
            _streamWrite.restart()
        }
    }

    function toggleStreamMute(node): void {
        if (node && node.audio) node.audio.muted = !node.audio.muted
    }

    Timer {
        id: _streamWrite
        interval: 16
        repeat: false
        onTriggered: {
            const pending = root._pendingStreams
            root._pendingStreams = ({})
            for (const k in pending) {
                const e = pending[k]
                if (e && e.node && e.node.audio
                    && Math.abs(e.node.audio.volume - e.v) >= 0.005)
                    e.node.audio.volume = e.v
            }
        }
    }

    function _syncAudio(): void {
        if (!_componentReady) return
        writeThrottle.stop()
        pendingSafety.stop()
        muteSafety.stop()
        pendingApply = false
        targetVolume = ready ? audio.volume : 0
        _pendingMuted = ready ? audio.muted : false
        _desiredMuted = _pendingMuted
        _muteWritePending = false
        _volRetries = 0
        _muteRetries = 0
    }
    onAudioChanged: _syncAudio()
    Component.onCompleted: {
        _componentReady = true
        _syncAudio()
    }

    Connections {
        target: root.audio
        enabled: root.ready
        function onVolumesChanged() {
            if (root.pendingApply && Math.abs(root.audio.volume - root.targetVolume) < 0.005)
                root.pendingApply = false
            else if (!root.pendingApply)
                root.targetVolume = root.audio.volume
        }
        function onMutedChanged() {
            if (root._muteWritePending) {
                if (root.audio.muted === root._desiredMuted) {
                    root._pendingMuted = root.audio.muted
                    root._muteWritePending = false
                    muteSafety.stop()
                }
                return
            }
            root._pendingMuted = root.audio.muted
            root._desiredMuted = root.audio.muted
        }
    }

    // Throttle writes to Pipewire, without this, fast touchpad scrolls
    // flood the daemon and writes get dropped silently.
    Timer {
        id: writeThrottle
        interval: 16     // ~60Hz, matches display refresh
        repeat: false
        onTriggered: {
            if (!root.ready) return
            if (Math.abs(root.audio.volume - root.targetVolume) >= 0.005)
                root.audio.volume = Math.max(0, Math.min(1.0, root.targetVolume))
        }
    }

    // retry if Pipewire doesn't confirm within 600ms
    Timer {
        id: pendingSafety
        interval: 600
        onTriggered: {
            if (!root.ready || !root.pendingApply) return
            if (Math.abs(root.audio.volume - root.targetVolume) >= 0.005) {
                if (root._volRetries >= root._maxConfirmRetries) { root.pendingApply = false; return }
                root._volRetries++
                root.audio.volume = Math.max(0, Math.min(1.0, root.targetVolume))
                pendingSafety.restart()
            } else {
                root.pendingApply = false
            }
        }
    }

    Timer {
        id: muteSafety
        interval: 350
        onTriggered: {
            if (!root.ready || !root._muteWritePending) return
            if (root.audio.muted === root._desiredMuted) {
                root._pendingMuted = root.audio.muted
                root._muteWritePending = false
            } else if (root._muteRetries >= root._maxConfirmRetries) {
                // sink won't confirm, accept its actual state instead of looping forever
                root._pendingMuted = root.audio.muted
                root._muteWritePending = false
            } else {
                root._muteRetries++
                root.audio.muted = root._desiredMuted
                muteSafety.restart()
            }
        }
    }

    function bumpBy(delta: real): void {
        if (!ready) return
        let v = pendingApply ? targetVolume : audio.volume
        _writeVolume(v + delta)
    }

    function setVolume(v: real): void {
        if (!ready) return
        if (_pendingMuted && v > 0) unmute()
        _writeVolume(v)
    }

    function _writeVolume(v: real): void {
        v = Math.max(0, Math.min(1.0, v))
        if (v === targetVolume && pendingApply) return
        targetVolume = v
        pendingApply = true

        // Leading-edge: write immediately if throttle window is open
        if (!writeThrottle.running) {
            audio.volume = v
            writeThrottle.restart()
        }
        _volRetries = 0
        pendingSafety.restart()
    }

    function toggleMute(): void {
        if (!ready) return
        const wasMuted = _pendingMuted
        _setMuted(!wasMuted)
    }

    function unmute(): void {
        if (!ready || !_pendingMuted) return
        _setMuted(false)
    }

    function _setMuted(shouldMute: bool): void {
        if (!ready) return
        _desiredMuted = shouldMute
        _pendingMuted = shouldMute
        _muteWritePending = true
        _muteRetries = 0
        audio.muted = shouldMute
        muteSafety.restart()
    }
}
