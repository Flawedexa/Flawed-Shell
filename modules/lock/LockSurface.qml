pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Quickshell.Wayland
import "../../config"
import "../../services"

// Full-screen surface shown while the session is locked. Mirrors caelestia's
// LockSurface: fully blurred wallpaper, solid centered card with a drop shadow,
// card size = 0.7 * screen height, 16:9 ratio.
WlSessionLockSurface {
    id: root

    required property WlSessionLock lock
    required property LockPam pam

    readonly property bool isUnlocking: _unlockAnim.running
    readonly property real _screenHeight: root.screen ? root.screen.height : 1080
    readonly property real _screenWidth: root.screen ? root.screen.width : 1920
    readonly property real _cardW: Math.min(Math.round(root._screenHeight * 0.5 * 16.0 / 9.0), Math.round(root._screenWidth * 0.92))
    readonly property real _cardH: Math.round(root._screenHeight * 0.5)
    readonly property real _cardR: Math.round(36)

    color: "transparent"

    Connections {
        target: root.pam
        function onUnlock() { _unlockAnim.start() }
    }

    // ---- Background: current wallpaper, heavily blurred ----------------------
    Image {
        id: _bg
        anchors.fill: parent
        opacity: 0
        source: {
            const p = ShellSettings.wallpaperCurrent
            return p && p.length > 0 ? "file://" + p : ""
        }
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false

        layer.enabled: true
        layer.effect: MultiEffect {
            blurEnabled: true
            blur: 0.6
            blurMax: 64
            blurMultiplier: 1.0
        }
    }

    // Gentle dim so the solid card reads as the brightest surface.
    Rectangle {
        anchors.fill: parent
        color: Theme.withAlpha(Theme.background, 0.22)
    }

    // ---- The lock card: solid surface + drop shadow ----
    Rectangle {
        id: _card
        anchors.centerIn: parent
        width: root._cardW
        height: root._cardH
        radius: root._cardR
        color: Theme.mix(Theme.background, Theme.accent, 0.05)
        border.width: 1
        border.color: Theme.menuCardBorder
        antialiasing: true
        clip: true
        opacity: 0
        scale: 0.35
        transformOrigin: Item.Center

        layer.enabled: true
        layer.effect: MultiEffect {
            shadowEnabled: true
            blurMax: 32
            shadowBlur: 0.6
            shadowColor: Qt.rgba(0, 0, 0, 0.55)
            shadowHorizontalOffset: 0
            shadowVerticalOffset: 22
            maskSource: _card
        }

        Content {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 2 * Math.round(root._cardH * 0.055)
            lock: root.lock
            pam: root.pam
            screenHeight: root._screenHeight
        }
    }

    // ---- Lock glyph: shown while the card grows in ----
    Text {
        id: _lockGlyph
        anchors.centerIn: parent
        text: "󰌾"
        color: Theme.accent
        font.family: Settings.font
        font.pixelSize: Math.round(56 * Math.min(1, root._screenHeight / 1080))
        font.weight: Font.Bold
        renderType: Text.NativeRendering
        opacity: 1
        scale: 0.9
    }

    // Entrance: fade wallpaper in, grow the card from the lock glyph (caelestia).
    ParallelAnimation {
        id: _enterAnim
        running: true

        NumberAnimation { target: _bg;       property: "opacity"; to: 1; duration: Motion.ms(500); easing.type: Easing.OutCubic }
        SequentialAnimation {
            ParallelAnimation {
                NumberAnimation { target: _card;   property: "scale"; to: 1; duration: Motion.ms(600); easing.type: Easing.OutCubic }
                NumberAnimation { target: _card;   property: "opacity"; to: 1; duration: Motion.ms(300); easing.type: Easing.OutCubic }
                NumberAnimation { target: _lockGlyph; property: "scale"; to: 1.6; duration: Motion.ms(450); easing.type: Easing.OutCubic }
            }
            NumberAnimation { target: _lockGlyph; property: "opacity"; to: 0; duration: Motion.ms(220); easing.type: Easing.InOutQuad }
        }
    }

    // Unlock: shrink card back to the glyph, fade everything out.
    SequentialAnimation {
        id: _unlockAnim

        ParallelAnimation {
            NumberAnimation { target: _card;   property: "scale"; to: 0.35;  duration: Motion.ms(320); easing.type: Easing.OutCubic }
            NumberAnimation { target: _card;   property: "opacity"; to: 0;   duration: Motion.ms(240); easing.type: Easing.OutCubic }
            NumberAnimation { target: _bg;     property: "opacity"; to: 0;   duration: Motion.ms(450); easing.type: Easing.OutCubic }
            NumberAnimation { target: _lockGlyph; property: "opacity"; to: 1; duration: Motion.ms(220); easing.type: Easing.OutCubic }
        }
        ScriptAction { script: root.lock.locked = false }
    }
}