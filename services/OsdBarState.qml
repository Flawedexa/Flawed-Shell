pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "../config"
import "OsdLogic.js" as OsdLogic

// Owns all OSD trigger logic + state. Display layers (OsdWindow pill, the
// bar OSD widget) read this and run their own entrance/icon animations.
Singleton {
    id: root

    property string kind:    ""      // "volume" | "brightness" | "battery" | "temp" | "notif"
    property bool   showing: false
    property string icon:    ""
    property string nextIcon: ""
    property real   value:   0
    property string label:   ""
    property bool   muted:   false
    property color  fillColor: Theme.accent
    readonly property bool hasBar: _hasBarKind(kind)
    readonly property real clamped: Math.max(0, Math.min(1, value))
    // The bar-integrated OSD has no visible surface while the overview or a
    // fullscreen window covers the bar; display layers hand off to the
    // floating pill so volume/brightness feedback never silently vanishes.
    readonly property bool barConcealed: OverviewState.active || SessionState.fullscreenActive
    property alias entries: _entries
    readonly property int activeCount: _entries.count
    // Bumped on every model mutation so the island can size itself from the
    // entry mix without reaching into the ListModel from its width binding.
    property int revision: 0
    readonly property bool hasMedia: {
        root.revision
        return _entryIndex("media") >= 0
    }
    readonly property bool hasBarEntry: {
        root.revision
        // Include closing entries: the island keeps its width while the last
        // row fades out, then resizes once the model drops it.
        for (let i = 0; i < _entries.count; i++) {
            const e = _entries.get(i)
            if (_hasBarKind(e.kind)) return true
        }
        return false
    }
    Behavior on fillColor { ColorAnimation { duration: Motion.medium } }

    // emitted when a show() lands while already visible — display layers kick a bump
    signal bumped()
    signal entryBumped(string kind)

    // volume bar warms toward the warning hue near max — a "loud" cue
    readonly property color barColor: _barColor(kind, value, muted, fillColor)

    // A fast scroll burst pushes updates faster than an eased Behavior can
    // settle, so it perpetually chases and looks stuck — display layers
    // should snap instead of animate while this is true.
    property real _lastUpdateAt: 0
    property bool rapid: false
    Timer { id: _rapidTimer; interval: 180; repeat: false; onTriggered: root.rapid = false }
    function _markUpdate(): void {
        const now = Date.now()
        rapid = (now - _lastUpdateAt) < 150
        _lastUpdateAt = now
        revision++
        _rapidTimer.restart()
    }

    // skip the first brightness event, initial device scan can fire before we're ready
    property bool _seenInitialBrightness: false

    property bool _armed: false
    Timer {
        interval: 600
        running:  true
        repeat:   false
        onTriggered: root._armed = true
    }

    ListModel { id: _entries }

    property int _serial: 0
    property var _expiresAt: ({})
    property var _removeAt: ({})
    property var _closingSig: ({})
    // Number of pointers/interactions holding the island open. While held,
    // live rows stop expiring so the media transport controls stay usable.
    property int _holds: 0
    // Kind-keyed deadline: once a kind closes, ignore re-shows of that same kind
    // until this passes, so a PipeWire echo (remapped %, different sig) can't
    // bounce the OSD back open. A real later user change clears past it.
    property var _commitClose: ({})
    readonly property int _removeDelay: Motion.ms(170) + 70
    readonly property int _commitCloseWindow: Motion.ms(220) + 80

    function _sig(kind: string, value: real, muted: bool, label: string, detail: string): string {
        return OsdLogic.entrySig(kind, value, muted, label, detail)
    }

    function _hasBarKind(kind: string): bool {
        return OsdLogic.hasBarKind(kind)
    }

    function _barColor(kind: string, value: real, muted: bool, base: color): color {
        const amount = OsdLogic.volumeTintAmount(kind, value, muted, ShellSettings.osdVolumeTint)
        return amount > 0 ? Theme.mix(base, Theme.warning, amount) : base
    }

    function _entryIndex(kind: string): int {
        for (let i = 0; i < _entries.count; i++) {
            if (_entries.get(i).kind === kind) return i
        }
        return -1
    }

    function _setExpiry(kind: string): void {
        _expiresAt[kind] = Date.now() + Math.max(500, ShellSettings.osdTimeout)
        _expiresAt = _expiresAt
        delete _removeAt[kind];     _removeAt = _removeAt
        delete _closingSig[kind];   _closingSig = _closingSig
        delete _commitClose[kind]
        _scheduleSweep()
    }

    function _syncPrimary(): void {
        let best = null
        for (let i = 0; i < _entries.count; i++) {
            const e = _entries.get(i)
            if (e.closing) continue
            if (best === null || e.serial > best.serial) best = e
        }

        if (best === null) {
            showing = false
            return
        }

        // A fresh show (nothing visible, or the primary switched kind, or icon
        // not yet set) jumps icon straight to its value — the entrance handles
        // the reveal. An icon change on an already-visible same-kind entry sets
        // nextIcon FIRST so onNextIconChanged sees nextIcon !== icon and stamps;
        // the stamp's ScriptAction commits icon = nextIcon at its midpoint.
        const fresh = !showing || kind !== best.kind || icon === ""
        kind = best.kind
        nextIcon = best.icon
        if (fresh) icon = best.icon
        value = best.value
        label = best.label
        muted = best.muted
        fillColor = best.fillColor
        showing = true
    }

    function _upsertEntry(kind: string, icon: string, value: real, label: string, muted: bool, fillColor: color, detail: string): bool {
        const sig = _sig(kind, value, muted, label, detail)
        const idx = _entryIndex(kind)
        const serial = ++_serial
        const data = {
            kind: kind,
            icon: icon,
            value: value,
            label: label,
            detail: detail,
            muted: muted,
            fillColor: fillColor,
            hasBar: _hasBarKind(kind),
            clamped: Math.max(0, Math.min(1, value)),
            barColor: _barColor(kind, value, muted, fillColor),
            closing: false,
            serial: serial,
            sig: sig
        }

        if (idx >= 0) {
            const old = _entries.get(idx)
            if (old.closing && _closingSig[kind] === sig) return false
            // One model update instead of one update per changed role. During
            // volume/brightness bursts this avoids repeatedly re-evaluating
            // every binding in the floating delegate.
            _entries.set(idx, data)
        } else {
            _entries.append(data)
        }

        _markUpdate()
        _setExpiry(kind)
        _syncPrimary()
        return true
    }

    function _closeEntry(index: int): void {
        const e = _entries.get(index)
        if (e.closing) return

        _entries.setProperty(index, "closing", true)
        root.revision++

        _removeAt[e.kind] = Date.now() + _removeDelay
        _removeAt = _removeAt
        _closingSig[e.kind] = e.sig
        _closingSig = _closingSig
        _commitClose[e.kind] = Date.now() + _commitCloseWindow

        _syncPrimary()
        _scheduleSweep()
    }

    function _setEntryProperty(kind: string, role: string, value): void {
        const idx = _entryIndex(kind)
        if (idx < 0) return
        _entries.setProperty(idx, role, value)
        _syncPrimary()
    }

    function _applyValues(kind: string, icon: string, value: real, label: string, muted: bool, color: color, detail: string): void {
        const idx = _entryIndex(kind)
        const live = idx >= 0 && !_entries.get(idx).closing
        // Within the commit-close window with no live entry of this kind, the
        // event is a trailing echo of the value we just dismissed — drop it.
        // Media is exempt: its sig already encodes the track, so only a real
        // new song can differ from the closing one.
        if (!live && kind !== "media" && (_commitClose[kind] || 0) > Date.now()) return
        if (!_upsertEntry(kind, icon, value, label, muted, color, detail)) return
        // A single deliberate step gets tactile feedback. A scroll burst is
        // already visible in the level change and must not keep a transform
        // animation alive on slower GPUs.
        if (live && !root.rapid && !ShellSettings.reduceMotion) {
            root.bumped()
            root.entryBumped(kind)
        }
    }

    function show(kind: string, icon: string, value: real, label: string, muted: bool): void {
        // The menu's quick sliders already show these levels live, so a
        // simultaneous OSD is double feedback; the shared gate also handles
        // the armed/enabled/filter checks.
        if (OsdLogic.showBlockReason(kind, {
                armed: _armed,
                enabled: ShellSettings.osdEnabled,
                menuOpen: SessionState.menuOpen,
                kindFilter: ShellSettings.osdKindFilter
            }) !== "") return

        root.fillColor = Theme.accent
        _applyValues(kind, icon, value, label, muted, Theme.accent, "")
    }

    function showAlert(kind: string, icon: string, value: real, label: string, fillColor: color): void {
        if (!_armed || !ShellSettings.osdEnabled) return
        root.fillColor = fillColor
        _applyValues(kind, icon, value, label, false, fillColor, "")
    }

    // Drop a kind immediately (used when a fullscreen game starts so a track
    // card that was already on screen doesn't linger over it).
    function dismiss(kind: string): void {
        const idx = _entryIndex(kind)
        if (idx >= 0) _closeEntry(idx)
    }

    // Media rows keep title and artist separate so the island can render a
    // two-line block instead of one long "Title · Artist" string.
    function showMedia(title: string, artist: string): void {
        // A track change shouldn't interrupt a fullscreen window.
        if (OsdLogic.mediaBlockReason({
                armed: _armed,
                enabled: ShellSettings.osdEnabled,
                menuOpen: SessionState.menuOpen,
                kindFilter: ShellSettings.osdKindFilter,
                fullscreen: SessionState.fullscreenActive
            }) !== "") return
        root.fillColor = Theme.accent
        _applyValues("media", "󰝚", 1.0, title, false, Theme.accent, artist)
    }

    // Hovering the island (or otherwise interacting with it) pauses the
    // timeout so the media controls don't disappear under the pointer.
    function hold(): void {
        _holds++
        _entrySweep.stop()
    }
    function release(): void {
        if (_holds === 0) return
        _holds = Math.max(0, _holds - 1)
        if (_holds > 0) return
        const now = Date.now()
        for (let i = 0; i < _entries.count; i++) {
            const e = _entries.get(i)
            if (e.closing) continue
            _expiresAt[e.kind] = now + Math.max(500, ShellSettings.osdTimeout)
        }
        _expiresAt = _expiresAt
        _scheduleSweep()
    }

    function _nextDeadline(): real {
        let next = 0
        for (let i = 0; i < _entries.count; i++) {
            const e = _entries.get(i)
            const t = e.closing ? (_removeAt[e.kind] || 0) : (_expiresAt[e.kind] || 0)
            if (t > 0 && (next === 0 || t < next)) next = t
        }
        return next
    }

    function _scheduleSweep(): void {
        if (_holds > 0) {
            _entrySweep.stop()
            return
        }
        const next = _nextDeadline()
        if (next <= 0) {
            _entrySweep.stop()
            return
        }
        _entrySweep.interval = Math.max(1, next - Date.now())
        _entrySweep.restart()
    }

    function _sweepEntries(): void {
        if (_holds > 0) return
        const now = Date.now()
        for (let i = _entries.count - 1; i >= 0; i--) {
            const e = _entries.get(i)
            if (e.closing) {
                if ((_removeAt[e.kind] || 0) <= now) {
                    delete _expiresAt[e.kind];  _expiresAt = _expiresAt
                    delete _removeAt[e.kind];   _removeAt = _removeAt
                    delete _closingSig[e.kind]; _closingSig = _closingSig
                    _entries.remove(i)
                    root.revision++
                }
                // _commitClose intentionally outlives removal: the echo can
                // land after the entry is gone, so the guard must persist
                // until its own window expires.
            } else if ((_expiresAt[e.kind] || 0) <= now) {
                _closeEntry(i)
            }
        }
        _syncPrimary()
        _scheduleSweep()
    }

    Timer {
        id: _entrySweep
        repeat: false
        onTriggered: root._sweepEntries()
    }

    property string _lastSinkName: ""
    property bool   _showDeviceName: false

    Timer {
        id: _deviceNameTimer
        interval: 3000
        repeat: false
        onTriggered: {
            root._showDeviceName = false
            if (root.kind === "volume" && root.showing && !root.muted) {
                root.label = Audio.label
                root._setEntryProperty("volume", "label", Audio.label)
            }
        }
    }

    function _updateVolume(): void {
        const effectiveMuted = Audio.muted || Audio.uiVolume <= 0
        const lbl = effectiveMuted ? "Muted"
            : (root._showDeviceName && Audio.sinkName ? `${Audio.sinkName} · ${Audio.label}` : Audio.label)
        root.show("volume", Audio.icon, Audio.uiVolume, lbl, effectiveMuted)
    }

    Connections {
        target: Audio
        // A mute toggle changes BOTH muted and uiVolume (uiVolume = muted ? 0 :
        // vol) in one frame. Defer through Qt.callLater, which dedups identical
        // callbacks within a tick, so the two signals collapse into one show()
        // instead of firing it twice (the second one stamped a spurious bump).
        function onUiVolumeChanged() {
            Qt.callLater(root._updateVolume)
        }
        function onMutedChanged() {
            Qt.callLater(root._updateVolume)
        }
        function onSinkNameChanged() {
            const name = Audio.sinkName
            if (!name || name === root._lastSinkName) return
            const isFirst = root._lastSinkName === ""
            root._lastSinkName = name
            if (isFirst) return
            root._showDeviceName = true
            _deviceNameTimer.restart()
            // same muted test as _updateVolume, so the bar fill renders consistently
            const effectiveMuted = Audio.muted || Audio.uiVolume <= 0
            root.show("volume", Audio.icon, Audio.uiVolume, `${name} · ${Audio.label}`, effectiveMuted)
        }
    }

    Connections {
        target: Brightness
        function onPctChanged() {
            if (!Brightness.ready) return
            if (!root._seenInitialBrightness) {
                root._seenInitialBrightness = true
                return
            }
            root.show("brightness", Brightness.icon, Brightness.pct, Brightness.label, false)
        }
    }

    Connections {
        target: Battery
        function onLowChanged() {
            if (!Battery.low || !ShellSettings.osdBatteryWarn) return
            const label = "Low Battery · " + Math.round(Battery.pct) + "%"
                + (Battery.timeLabel ? "  " + Battery.timeLabel : "")
            root.showAlert("battery", Battery.icon, Battery.pct / 100, label, Theme.warning)
        }
        function onCriticalChanged() {
            if (!Battery.critical || !ShellSettings.osdBatteryWarn) return
            const label = "Critical Battery · " + Math.round(Battery.pct) + "%"
                + (Battery.timeLabel ? "  " + Battery.timeLabel : "")
            root.showAlert("battery", Battery.icon, Battery.pct / 100, label, Theme.error)
        }
        function onFullChanged() {
            if (!Battery.full || !Battery.charging || !ShellSettings.osdChargedNotify) return
            root.showAlert("battery", Battery.icon, 1.0, "Fully charged · 100%", Theme.success)
        }
    }

    Connections {
        target: CpuTemp
        function onHotChanged() {
            if (!CpuTemp.hot || !ShellSettings.osdTempWarn) return
            root.showAlert("temp", "󰔏", Math.min(1.0, (CpuTemp.temp - 50) / 65),
                "CPU Hot · " + Math.round(CpuTemp.temp) + "°", Theme.warning)
        }
        function onCriticalChanged() {
            if (!CpuTemp.critical || !ShellSettings.osdTempWarn) return
            root.showAlert("temp", "󰔏", Math.min(1.0, (CpuTemp.temp - 50) / 65),
                "CPU Critical · " + Math.round(CpuTemp.temp) + "°", Theme.error)
        }
    }

    // One-time at startup: another notification daemon holds the bus, so Flawed's
    // notifications are dead. Flash it once (NotifWatch also logs the culprit).
    Connections {
        target: NotifWatch
        function onConflictChanged() {
            if (NotifWatch.conflict.length === 0) return
            root.showAlert("notif", "󰂛", 0, "Notifications blocked · " + NotifWatch.conflict, Theme.warning)
        }
    }

    // Entering fullscreen hides a media card that was already on screen; new
    // track changes are suppressed in showMedia().
    Connections {
        target: SessionState
        function onFullscreenActiveChanged() {
            if (SessionState.fullscreenActive) root.dismiss("media")
        }
    }

    // Track changes feed the island. Prime on the first title after startup so
    // the track already playing when the shell loads doesn't pop an OSD; only
    // a real later change (or the next track) does. A short debounce collapses
    // rapid skips into one card for the track the user lands on, instead of
    // flashing through every intermediate title. Suppressed in fullscreen.
    property string _lastTrackKey: ""
    property bool   _mediaPrimed: false
    function _trackKey(): string {
        return (Media.title || "") + "\u0001" + (Media.artist || "")
    }
    Timer {
        id: _trackDebounce
        interval: 280
        repeat: false
        onTriggered: {
            if (!root._armed || !ShellSettings.osdMediaTrack) return
            if (!Media.playing || Media.title.length === 0) return
            const key = root._trackKey()
            if (key === root._lastTrackKey) return
            root._lastTrackKey = key
            root.showMedia(Media.title, Media.artist)
        }
    }
    Connections {
        target: Media
        function onTitleChanged() {
            const t = Media.title || ""
            if (t.length === 0) return
            if (!root._mediaPrimed) {
                root._mediaPrimed = true
                root._lastTrackKey = root._trackKey()
                return
            }
            _trackDebounce.restart()
        }
        function onArtistChanged() {
            if (root._mediaPrimed) _trackDebounce.restart()
        }
    }

    // Diagnostics for the floating surface; also handy for exercising the
    // island without waiting for a real track change.
    //   qs ipc -p ... call osd status
    //   qs ipc -p ... call osd testMedia
    IpcHandler {
        target: "osd"

        function status(): string {
            const items = []
            for (let i = 0; i < _entries.count; i++) {
                const e = _entries.get(i)
                items.push({ kind: e.kind, label: e.label, detail: e.detail, closing: e.closing })
            }
            return JSON.stringify({
                showing: root.showing,
                activeCount: root.activeCount,
                hasMedia: root.hasMedia,
                hasBarEntry: root.hasBarEntry,
                enabled: ShellSettings.osdEnabled,
                island: ShellSettings.osdIsland,
                barIntegrated: ShellSettings.osdBarIntegrated,
                mediaTrack: ShellSettings.osdMediaTrack,
                compact: ShellSettings.osdMediaCompact,
                fullscreen: SessionState.fullscreenActive,
                menu: SessionState.menuOpen,
                mediaActive: SessionState.mediaActive,
                mediaPlaying: SessionState.mediaPlaying,
                entries: items
            })
        }

        function testMedia(): void {
            root.showMedia("Debug Track", "Debug Artist")
        }
    }
}
