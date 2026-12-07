import QtQuick
import QtTest
import "../../services/OsdLogic.js" as OsdLogic

// Unit tests for the OSD decision rules. The helpers take plain state objects,
// so the "mocks" here are the same MPRIS/fullscreen/menu values the singleton
// would pass in at runtime.
TestCase {
    name: "OsdLogic"

    // ── bar vs pill placement ──────────────────────────────────────────────
    function test_hasBarKind() {
        verify(OsdLogic.hasBarKind("volume"))
        verify(OsdLogic.hasBarKind("brightness"))
        verify(!OsdLogic.hasBarKind("battery"))
        verify(!OsdLogic.hasBarKind("temp"))
        verify(!OsdLogic.hasBarKind("notif"))
        verify(!OsdLogic.hasBarKind("media"))
        verify(!OsdLogic.hasBarKind(""))
    }

    // ── entry identity / echo suppression ──────────────────────────────────
    function test_entry_sig_volume() {
        compare(OsdLogic.entrySig("volume", 0.5, false, "50%", ""), "volume:50")
        compare(OsdLogic.entrySig("volume", 0.5, true, "Muted", ""), "volume:50:m")
        compare(OsdLogic.entrySig("brightness", 0.42, false, "42%", ""), "brightness:42")
    }

    function test_entry_sig_media_folds_track() {
        const a = OsdLogic.entrySig("media", 1.0, false, "Song A", "Artist")
        const b = OsdLogic.entrySig("media", 1.0, false, "Song B", "Artist")
        const aAgain = OsdLogic.entrySig("media", 1.0, false, "Song A", "Artist")
        verify(a !== b, "a different track must produce a different signature")
        compare(a, aAgain)
    }

    function test_entry_sig_rounds_value() {
        // PipeWire echoes can land a fraction of a percent off; rounding keeps
        // them identical instead of reopening the OSD.
        compare(OsdLogic.entrySig("volume", 0.504, false, "50%", ""),
                OsdLogic.entrySig("volume", 0.496, false, "50%", ""))
    }

    // ── volume warning tint ────────────────────────────────────────────────
    function test_volume_tint() {
        compare(OsdLogic.volumeTintAmount("volume", 0.5, false, true), 0)
        compare(OsdLogic.volumeTintAmount("volume", 0.85, false, true), 0)
        verify(OsdLogic.volumeTintAmount("volume", 0.925, false, true) > 0.49)
        compare(OsdLogic.volumeTintAmount("volume", 1.0, false, true), 1)
        // muted, other kinds and the disabled setting never tint
        compare(OsdLogic.volumeTintAmount("volume", 1.0, true, true), 0)
        compare(OsdLogic.volumeTintAmount("brightness", 1.0, false, true), 0)
        compare(OsdLogic.volumeTintAmount("volume", 1.0, false, false), 0)
    }

    // ── gating ─────────────────────────────────────────────────────────────
    property var baseState: ({ armed: true, enabled: true, menuOpen: false, kindFilter: "all" })

    function test_show_allows_by_default() {
        compare(OsdLogic.showBlockReason("volume", baseState), "")
        compare(OsdLogic.showBlockReason("brightness", baseState), "")
    }

    function test_show_blocks_unarmed() {
        compare(OsdLogic.showBlockReason("volume", Object.assign({}, baseState, { armed: false })), "unarmed")
    }

    function test_show_blocks_disabled() {
        compare(OsdLogic.showBlockReason("volume", Object.assign({}, baseState, { enabled: false })), "disabled")
    }

    function test_show_blocks_while_menu_open() {
        compare(OsdLogic.showBlockReason("volume", Object.assign({}, baseState, { menuOpen: true })), "menu")
    }

    function test_show_kind_filter() {
        compare(OsdLogic.showBlockReason("volume", Object.assign({}, baseState, { kindFilter: "volume" })), "")
        compare(OsdLogic.showBlockReason("brightness", Object.assign({}, baseState, { kindFilter: "volume" })), "filter")
        compare(OsdLogic.showBlockReason("brightness", Object.assign({}, baseState, { kindFilter: "brightness" })), "")
        compare(OsdLogic.showBlockReason("volume", Object.assign({}, baseState, { kindFilter: "brightness" })), "filter")
    }

    // ── media gating adds fullscreen ───────────────────────────────────────
    function test_media_allows_when_clear() {
        compare(OsdLogic.mediaBlockReason(Object.assign({}, baseState, { fullscreen: false })), "")
    }

    function test_media_blocks_in_fullscreen() {
        compare(OsdLogic.mediaBlockReason(Object.assign({}, baseState, { fullscreen: true })), "fullscreen")
    }

    function test_media_fullscreen_does_not_block_volume() {
        const state = Object.assign({}, baseState, { fullscreen: true })
        compare(OsdLogic.mediaBlockReason(state), "fullscreen")
        // the volume/brightness gate has no fullscreen rule at all
        compare(OsdLogic.showBlockReason("volume", state), "")
        compare(OsdLogic.showBlockReason("brightness", state), "")
    }

    function test_media_respects_filter_and_menu() {
        compare(OsdLogic.mediaBlockReason(Object.assign({}, baseState, { fullscreen: false, kindFilter: "volume" })), "filter")
        compare(OsdLogic.mediaBlockReason(Object.assign({}, baseState, { fullscreen: false, kindFilter: "brightness" })), "filter")
        compare(OsdLogic.mediaBlockReason(Object.assign({}, baseState, { fullscreen: false, menuOpen: true })), "menu")
        compare(OsdLogic.mediaBlockReason(Object.assign({}, baseState, { fullscreen: true, menuOpen: true })), "menu")
    }

    // ── mocked session sequence ────────────────────────────────────────────
    function test_mock_fullscreen_transition() {
        // A track change while a game is fullscreen is dropped, and starts
        // showing again the moment the game leaves fullscreen.
        let state = Object.assign({}, baseState, { fullscreen: false })
        compare(OsdLogic.mediaBlockReason(state), "")
        state = Object.assign({}, state, { fullscreen: true })
        compare(OsdLogic.mediaBlockReason(state), "fullscreen")
        state = Object.assign({}, state, { fullscreen: false })
        compare(OsdLogic.mediaBlockReason(state), "")
    }
}
