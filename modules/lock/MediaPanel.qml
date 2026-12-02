import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import "../../config"
import "../../services"

// Media player mirroring caelestia's lock Media: album art fills the whole
// card as a background, dimmed with a surface overlay, with centered title,
// artist and controls on top. No dead space regardless of panel height.
Item {
    id: root

    required property real screenHeight

    readonly property real _scale: Math.max(0.78, Math.min(1.15, root.screenHeight / 1440))
    readonly property bool hasArt: Media.stableArtUrl.length > 0
    readonly property bool playing: Media.playing

    implicitHeight: _content.implicitHeight + Math.round(52 * root._scale)

    Rectangle {
        id: _card
        anchors.fill: parent
        radius: 16
        color: Theme.mix(Theme.background, Theme.accent, 0.10)
        border.width: 1
        border.color: Theme.menuCardBorder
        antialiasing: true
        clip: true

        // ---- full-bleed album art background, masked to the rounded card ----
        Rectangle {
            id: _artMask
            anchors.fill: parent
            radius: 16
            visible: false
        }

        Image {
            anchors.fill: parent
            visible: root.hasArt
            source: Media.stableArtUrl
            sourceSize.width: 512; sourceSize.height: 512
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            opacity: 0.9

            layer.enabled: true
            layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: _artMask
            }
        }

        // ---- dim overlay so the text reads over the art ----
        Rectangle {
            anchors.fill: parent
            color: Theme.mix(Theme.background, Theme.accent, 0.05)
            opacity: root.hasArt ? 0.62 : 1

            layer.enabled: true
            layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: _artMask
            }
        }

        // fallback glyph when no art
        Text {
            visible: !root.hasArt
            anchors.centerIn: parent
            text: "󰝚"
            color: Theme.withAlpha(Theme.subtext, 0.30)
            font.family: Settings.font
            font.pixelSize: Math.round(64 * root._scale)
            renderType: Text.NativeRendering
        }

        // ---- centered content ----
        ColumnLayout {
            id: _content
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.margins: Math.round(20 * root._scale)
            spacing: Math.round(8 * root._scale)

            Text {
                Layout.fillWidth: true
                text: Media.title.length > 0 ? Media.title : "No media playing"
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                color: Theme.text
                font.family: Settings.font
                font.pixelSize: Math.round(19 * root._scale)
                font.weight: Font.DemiBold
                renderType: Text.NativeRendering
            }

            Text {
                Layout.fillWidth: true
                text: Media.artist.length > 0 ? Media.artist : (Media.identity.length > 0 ? Media.identity : "Try playing some music!")
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                color: Theme.withAlpha(Theme.subtext, 0.85)
                font.family: Settings.font
                font.pixelSize: Math.round(14 * root._scale)
                renderType: Text.NativeRendering
            }

            // progress bar + times (times above the bar, not overlapping)
            Item {
                Layout.fillWidth: true
                Layout.topMargin: Math.round(8 * root._scale)
                height: Math.round(30 * root._scale)
                visible: Media.hasPosition

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: 4
                    radius: 2
                    color: Theme.menuTrack

                    Rectangle {
                        width: parent.width * Media.positionRatio
                        height: parent.height
                        radius: parent.radius
                        color: Theme.accent
                    }
                }

                Text {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    text: Media.formatTime(Media.positionNow / 1000)
                    color: Theme.withAlpha(Theme.text, 0.5)
                    font.family: Settings.font
                    font.pixelSize: Math.round(10 * root._scale)
                    renderType: Text.NativeRendering
                }
                Text {
                    anchors.right: parent.right
                    anchors.top: parent.top
                    text: Media.formatTime(Media.length / 1000)
                    color: Theme.withAlpha(Theme.text, 0.5)
                    font.family: Settings.font
                    font.pixelSize: Math.round(10 * root._scale)
                    renderType: Text.NativeRendering
                }
            }

            // controls
            Row {
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: Math.round(10 * root._scale)
                spacing: Math.round(26 * root._scale)

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "󰒮"
                    color: Media.player ? Theme.withAlpha(Theme.text, 0.85) : Theme.withAlpha(Theme.subtext, 0.25)
                    font.family: Settings.font
                    font.pixelSize: Math.round(26 * root._scale)
                    renderType: Text.NativeRendering

                    TapHandler {
                        enabled: Media.player !== null
                        onTapped: Media.previous()
                    }
                }

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.round(60 * root._scale)
                    height: Math.round(60 * root._scale)
                    radius: Math.round(30 * root._scale)
                    color: root.playing ? Theme.accent : Theme.withAlpha(Theme.menuControl, 0.7)
                    Behavior on color { ColorAnimation { duration: Motion.color } }

                    Text {
                        anchors.centerIn: parent
                        text: root.playing ? "󰏤" : "󰐊"
                        color: root.playing ? "#0a0a0c" : Theme.withAlpha(Theme.subtext, 0.8)
                        font.family: Settings.font
                        font.pixelSize: Math.round(30 * root._scale)
                        renderType: Text.NativeRendering
                    }

                    TapHandler {
                        enabled: Media.player !== null
                        onTapped: Media.togglePlay()
                    }
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "󰒭"
                    color: Media.player ? Theme.withAlpha(Theme.text, 0.85) : Theme.withAlpha(Theme.subtext, 0.25)
                    font.family: Settings.font
                    font.pixelSize: Math.round(26 * root._scale)
                    renderType: Text.NativeRendering

                    TapHandler {
                        enabled: Media.player !== null
                        onTapped: Media.next()
                    }
                }
            }
        }
    }
}