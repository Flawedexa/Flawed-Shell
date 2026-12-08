.pragma library

// Pure helpers for the lyrics panel: LRC parsing, current-line lookup and
// candidate selection. Kept out of Lyrics.qml so the behaviour is unit-testable
// without a Pipewire/MPRIS session.

function cacheKey(title, artist, album) {
    return [title, artist, album]
        .map(v => String(v || "").trim().toLowerCase())
        .join("\u0001")
}

// LRC: one or more [mm:ss.xx] stamps can prefix a line. Metadata tags such as
// [ar:Artist] also match the bracket shape, so only lines whose stamped text is
// non-empty are kept.
function parseLrc(input) {
    if (!input) return []
    const out = []
    const stamp = /\[(\d{1,3}):(\d{2})(?:[.:](\d{1,3}))?\]/g
    const raw = String(input).split(/\r?\n/)

    for (let i = 0; i < raw.length; i++) {
        const line = raw[i]
        if (line.length === 0) continue

        const text = line.replace(/\[[^\]]*\]/g, "").trim()
        if (text.length === 0) continue

        let m
        stamp.lastIndex = 0
        while ((m = stamp.exec(line)) !== null) {
            const min = parseInt(m[1], 10)
            const sec = parseInt(m[2], 10)
            let frac = 0
            if (m[3]) {
                const s = m[3]
                frac = parseInt(s, 10) / Math.pow(10, s.length)
            }
            out.push({ t: min * 60 + sec + frac, text: text })
        }
    }

    out.sort((a, b) => a.t - b.t)
    return out
}

// Index of the last line whose timestamp is at or before `t`; -1 before the
// first line.
function lineIndexAt(lines, t) {
    if (!lines || lines.length === 0) return -1
    let lo = 0
    let hi = lines.length - 1
    let ans = -1
    while (lo <= hi) {
        const mid = (lo + hi) >> 1
        if (lines[mid].t <= t) {
            ans = mid
            lo = mid + 1
        } else {
            hi = mid - 1
        }
    }
    return ans
}

// Pick the synced candidate closest to the track duration. A match within two
// seconds wins immediately; otherwise the closest one still wins. Plain-only
// results are ignored because the panel is for synced lyrics.
function pickCandidate(list, duration) {
    if (!Array.isArray(list) || list.length === 0) return null

    let best = null
    let bestDelta = Infinity
    const target = Number(duration) || 0

    for (let i = 0; i < list.length; i++) {
        const c = list[i]
        if (!c || typeof c.syncedLyrics !== "string" || c.syncedLyrics.trim().length === 0)
            continue
        // Some entries advertise syncedLyrics but contain plain text; only
        // accept candidates that actually parse into timed lines.
        if (parseLrc(c.syncedLyrics).length === 0) continue

        const d = Number(c.duration)
        const delta = (target > 0 && isFinite(d)) ? Math.abs(d - target) : 0
        if (best === null || delta < bestDelta) {
            best = c
            bestDelta = delta
        }
        if (target > 0 && isFinite(d) && delta <= 2) break
    }

    return best
}
