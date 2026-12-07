.pragma library

// Pure OSD decision helpers, kept free of Qt/Quickshell imports so the rules
// can be unit-tested with mocked session inputs (see scripts/tests).

// Kinds that render inside the bar itself; everything else only has a place in
// the floating pill.
function hasBarKind(kind) {
    return kind === "volume" || kind === "brightness"
}

// Identity for an entry update. Media folds the track in so a genuinely new
// song during the close window is not mistaken for a trailing echo of the one
// that just timed out.
function entrySig(kind, value, muted, label, detail) {
    const base = kind + ":" + Math.round(value * 100) + (muted ? ":m" : "")
    return kind === "media" ? base + ":" + label + "\u0001" + detail : base
}

// 0..1 blend toward the warning colour near the top of the volume range.
function volumeTintAmount(kind, value, muted, tintEnabled) {
    return (kind === "volume" && !muted && tintEnabled && value > 0.85)
        ? Math.min(1, (value - 0.85) / 0.15)
        : 0
}

// Why a normal (volume/brightness/alert) OSD row may not open, or "" if it can.
// `state` is { armed, enabled, menuOpen, kindFilter }.
function showBlockReason(kind, state) {
    if (!state.armed) return "unarmed"
    if (!state.enabled) return "disabled"
    if (state.menuOpen) return "menu"
    if (state.kindFilter === "volume" && kind !== "volume") return "filter"
    if (state.kindFilter === "brightness" && kind !== "brightness") return "filter"
    return ""
}

// Media additionally waits out a fullscreen window. `state` adds `fullscreen`.
function mediaBlockReason(state) {
    const reason = showBlockReason("media", state)
    if (reason !== "") return reason
    return state.fullscreen ? "fullscreen" : ""
}
