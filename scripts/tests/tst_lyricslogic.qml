import QtQuick
import QtTest
import "../../services/LyricsLogic.js" as LyricsLogic

// Unit tests for the lyrics helpers. The service and the panel only move data
// around these functions, so the parsing/timing rules can be checked headless.
TestCase {
    name: "LyricsLogic"

    // ── LRC parsing ────────────────────────────────────────────────────────
    function test_parse_basic() {
        const lines = LyricsLogic.parseLrc("[00:12.34]Hello\n[00:15.00]World")
        compare(lines.length, 2)
        fuzzyCompare(lines[0].t, 12.34, 0.001)
        compare(lines[0].text, "Hello")
        fuzzyCompare(lines[1].t, 15, 0.001)
        compare(lines[1].text, "World")
    }

    function test_parse_metadata_and_blanks_skipped() {
        const lines = LyricsLogic.parseLrc("[ar:Some Artist]\n[ti:Track]\n\n[00:01.00]First")
        compare(lines.length, 1)
        compare(lines[0].text, "First")
    }

    function test_parse_multiple_stamps_per_line() {
        const lines = LyricsLogic.parseLrc("[00:05.00][00:20.00]Chorus")
        compare(lines.length, 2)
        compare(lines[0].text, "Chorus")
        compare(lines[1].text, "Chorus")
        fuzzyCompare(lines[0].t, 5, 0.001)
        fuzzyCompare(lines[1].t, 20, 0.001)
    }

    function test_parse_unsorted_input_is_sorted() {
        const lines = LyricsLogic.parseLrc("[00:30.00]Later\n[00:10.00]Earlier")
        compare(lines.length, 2)
        compare(lines[0].text, "Earlier")
        compare(lines[1].text, "Later")
    }

    function test_parse_empty() {
        compare(LyricsLogic.parseLrc("").length, 0)
        compare(LyricsLogic.parseLrc("[00:01.00]").length, 0)
    }

    // ── current line lookup ────────────────────────────────────────────────
    function test_line_index() {
        const lines = LyricsLogic.parseLrc("[00:10.00]A\n[00:20.00]B\n[00:30.00]C")
        compare(LyricsLogic.lineIndexAt(lines, 0), -1)
        compare(LyricsLogic.lineIndexAt(lines, 9.9), -1)
        compare(LyricsLogic.lineIndexAt(lines, 10), 0)
        compare(LyricsLogic.lineIndexAt(lines, 19.9), 0)
        compare(LyricsLogic.lineIndexAt(lines, 20), 1)
        compare(LyricsLogic.lineIndexAt(lines, 999), 2)
        compare(LyricsLogic.lineIndexAt([], 5), -1)
    }

    // ── candidate selection ────────────────────────────────────────────────
    function test_pick_prefers_duration_match() {
        const list = [
            { duration: 100, syncedLyrics: "[00:01.00]A" },
            { duration: 204, syncedLyrics: "[00:01.00]B" },
            { duration: 400, syncedLyrics: "[00:01.00]C" }
        ]
        const best = LyricsLogic.pickCandidate(list, 202)
        verify(best !== null)
        compare(best.duration, 204)
    }

    function test_pick_ignores_plain_only() {
        const list = [
            { duration: 100, syncedLyrics: "" },
            { duration: 100, inactive: true },
            { duration: 101, syncedLyrics: "[00:01.00]Synced" }
        ]
        const best = LyricsLogic.pickCandidate(list, 100)
        verify(best !== null)
        compare(best.duration, 101)
    }

    function test_pick_empty_or_no_synced() {
        compare(LyricsLogic.pickCandidate([], 100), null)
        compare(LyricsLogic.pickCandidate(null, 100), null)
        compare(LyricsLogic.pickCandidate([{ duration: 100, syncedLyrics: "plain" }], 100), null)
    }

    // ── cache identity ─────────────────────────────────────────────────────
    function test_cache_key_normalizes() {
        compare(LyricsLogic.cacheKey("  Song ", "Artist", "Album"),
                "song\u0001artist\u0001album")
        verify(LyricsLogic.cacheKey("Song", "Artist", "Album")
               === LyricsLogic.cacheKey("song", "artist", "album"))
        verify(LyricsLogic.cacheKey("Song", "Artist", "Album")
               !== LyricsLogic.cacheKey("Song", "Artist", "Other"))
    }
}
