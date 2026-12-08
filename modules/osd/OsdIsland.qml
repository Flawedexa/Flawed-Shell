pragma ComponentBehavior: Bound

import QtQuick
import "../../config"
import "../../services"
import "../common"

// One morphing capsule for every active OSD entry. Replaces the vertical stack
// of separate pills when the island layout is on: rows fade/slide inside the
// same surface and the capsule grows as entries arrive and collapse.
Item {
    id: root

    property bool active: true

    readonly property bool _bottom: ShellSettings.barPosition === "bottom"
    readonly property int  _rowH:  30
    readonly property int  _mediaRowH: ShellSettings.osdMediaCompact ? 34 : 46
    readonly property int  _padX:  16
    readonly property int  _padY:  10
    readonly property int  _gap:   6
    readonly property int  _mediaCtrlW: 88
    // Media needs room for a title and artist; plain alerts shrink to the
    // capsule's comfortable minimum instead of always reserving 340px. The
    // media width also leaves room for the transport controls on the right.
    readonly property int  _w: OsdBarState.hasMedia
                             ? (ShellSettings.osdMediaCompact ? 320 : 380)
                             : OsdBarState.hasBarEntry ? 300
                             : 260

    property real _op:    0
    property real _y:     root._bottom ? 9 : -9
    property real _scale: 0.94

    implicitWidth:  root._w
    implicitHeight: _col.implicitHeight + root._padY * 2
    visible:        root.active && root._op > 0.001
    opacity:        root._op
    // Follow the live entries, not the model count: when the last entry starts
    // closing the surface fades out with its content still drawn instead of
    // sitting there empty until the entry is removed a beat later.
    state:          root.active && OsdBarState.showing ? "visible" : "hidden"

    Behavior on implicitHeight {
        enabled: !ShellSettings.reduceMotion
        NumberAnimation { duration: Motion.ms(170); easing.type: Easing.OutCubic }
    }
    Behavior on implicitWidth {
        enabled: !ShellSettings.reduceMotion
        NumberAnimation { duration: Motion.ms(180); easing.type: Easing.OutCubic }
    }

    transform: [
        Translate { y: root._y },
        Scale {
            origin.x: root.width / 2
            origin.y: root.height / 2
            xScale: root._scale
            yScale: root._scale
        }
    ]

    // Keep the island on screen while the pointer is over it, so the media
    // transport controls don't expire mid-click. Release as soon as it hides
    // or the pointer leaves.
    HoverHandler {
        id: _holdHover
        property bool _holding: false

        onHoveredChanged: {
            if (hovered && !_holding) {
                _holding = true
                OsdBarState.hold()
            } else if (!hovered && _holding) {
                _holding = false
                OsdBarState.release()
            }
        }
    }

    onVisibleChanged: {
        if (!visible && _holdHover._holding) {
            _holdHover._holding = false
            OsdBarState.release()
        }
    }

    Component.onDestruction: {
        if (_holdHover._holding) OsdBarState.release()
    }

    states: [
        State { name: "hidden";  PropertyChanges { target: root; _op: 0;   _y: root._bottom ? 9 : -9; _scale: 0.94 } },
        State { name: "visible"; PropertyChanges { target: root; _op: 1.0; _y: 0;                    _scale: 1.0  } }
    ]
    transitions: [
        Transition {
            to: "visible"
            ParallelAnimation {
                NumberAnimation { target: root; property: "_op";    duration: Motion.ms(120); easing.type: Easing.OutCubic }
                NumberAnimation { target: root; property: "_y";     duration: Motion.ms(190); easing.type: Easing.OutQuart }
                NumberAnimation { target: root; property: "_scale"; duration: Motion.ms(190); easing.type: Easing.OutQuart }
            }
        },
        Transition {
            to: "hidden"
            ParallelAnimation {
                NumberAnimation { target: root; property: "_op";    duration: Motion.ms(120); easing.type: Easing.InCubic }
                NumberAnimation { target: root; property: "_y";     duration: Motion.ms(150); easing.type: Easing.InCubic }
                NumberAnimation { target: root; property: "_scale"; duration: Motion.ms(150); easing.type: Easing.InCubic }
            }
        }
    ]

    Loader {
        active: ShellSettings.barFloating && ShellSettings.barShadow
        anchors.fill: parent
        sourceComponent: FloatingShadow {
            radius: root.height / 2
            atBottom: root._bottom
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        antialiasing: true
        border.width: 1
        border.color: Theme.outline
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: Theme.barSurfaceStart }
            GradientStop { position: 0.5; color: Theme.panel }
            GradientStop { position: 1.0; color: Theme.barSurfaceEnd }
        }
    }

    Column {
        id: _col
        x: root._padX
        y: root._padY
        width: root._w - root._padX * 2
        spacing: root._gap

        Repeater {
            model: OsdBarState.activeCount > 0 ? OsdBarState.entries : null

            delegate: Item {
                id: _row

                required property string kind
                required property string icon
                required property string label
                required property string detail
                required property bool muted
                required property bool hasBar
                required property real clamped
                required property bool closing
                required property var fillColor
                required property var barColor

                readonly property bool _isMedia: _row.kind === "media"

                width:  _col.width
                // While another entry keeps the island up, a closing row
                // collapses as before. If it is the last one, hold its size so
                // the fade-out shows the card rather than a blank capsule.
                readonly property bool _hold: _row.closing && !OsdBarState.showing
                height: _row.closing && !_row._hold ? 0 : (_row._isMedia ? root._mediaRowH : root._rowH)
                visible: !_row.closing || _row._hold
                clip: true

                // The island isn't part of Media.positionVisible, so keep the
                // playhead drifting while the media row is on screen.
                Timer {
                    interval: 500
                    repeat: true
                    running: _row._isMedia && !_row.closing && Media.playing && Media.hasPosition
                    onTriggered: Media.tickPosition()
                }

                Row {
                    id: _line
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 10

                    // ── Leading glyph, or a larger cover for media ───────
                    Item {
                        width:  _row._isMedia
                            ? (ShellSettings.osdMediaCompact ? 26 : 38)
                            : 20
                        height: width

                        Rectangle {
                            id: _artTile
                            anchors.fill: parent
                            visible: _row._isMedia
                            radius: 8
                            antialiasing: true
                            color: Theme.menuControl
                            border.width: 1
                            border.color: Theme.withAlpha(Theme.accent, 0.28)

                            Image {
                                id: _art
                                anchors.fill: parent
                                anchors.margins: 1
                                visible: status === Image.Ready
                                source: _row._isMedia ? Media.stableArtUrl : ""
                                sourceSize.width: 76
                                sourceSize.height: 76
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                smooth: true
                                opacity: status === Image.Ready ? 1 : 0
                                Behavior on opacity {
                                    enabled: !ShellSettings.reduceMotion
                                    NumberAnimation { duration: Motion.fast; easing.type: Easing.OutCubic }
                                }
                            }

                            Text {
                                anchors.centerIn: parent
                                visible: _art.status !== Image.Ready
                                text: _row.icon
                                color: Theme.withAlpha(Theme.accent, 0.85)
                                font.family: Settings.font
                                font.pixelSize: Settings.fontSize + 5
                                renderType: Text.NativeRendering
                            }
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: !_row._isMedia
                            text: _row.icon
                            color: _row.hasBar ? Theme.text : _row.fillColor
                            font.family: Settings.font
                            font.pixelSize: Settings.fontSize + 4
                            renderType: Text.NativeRendering
                            Behavior on color { enabled: !ShellSettings.reduceMotion; ColorAnimation { duration: Motion.medium } }
                        }
                    }

                    // ── Level bar (volume / brightness) ────────────────
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: _row.hasBar
                        width:  visible ? Math.max(96, _line.width - 20 - 46 - 30) : 0
                        height: 6
                        radius: 3
                        color:  Theme.withAlpha(Theme.text, 0.22)

                        Rectangle {
                            width: {
                                const v = _row.clamped
                                return v <= 0 ? 0 : Math.max(parent.radius * 2, parent.width * v)
                            }
                            height: parent.height
                            radius: parent.radius

                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop {
                                    position: 0.0
                                    color: _row.muted
                                        ? Theme.withAlpha(Theme.subtext, 0.40)
                                        : Theme.withAlpha(_row.barColor, 0.65)
                                }
                                GradientStop {
                                    position: 1.0
                                    color: _row.muted
                                        ? Theme.withAlpha(Theme.subtext, 0.68)
                                        : Theme.withAlpha(_row.barColor, 0.95)
                                }
                            }

                            Behavior on width {
                                enabled: !ShellSettings.reduceMotion && !OsdBarState.rapid
                                NumberAnimation { duration: Motion.normal; easing.type: Easing.OutCubic }
                            }
                        }
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: _row.hasBar
                        width: visible ? 46 : 0
                        horizontalAlignment: Text.AlignRight
                        text: _row.muted ? "Muted" : (Math.round(_row.clamped * 100) + "%")
                        color: _row.muted ? Theme.withAlpha(Theme.subtext, 0.7) : Theme.text
                        font.family: Settings.font
                        font.pixelSize: Settings.fontSize
                        font.weight: Font.Medium
                        renderType: Text.NativeRendering
                    }

                    // ── Alert copy ─────────────────────────────────────
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: !_row.hasBar && !_row._isMedia
                        width: Math.max(0, _line.width - 30)
                        text: _row.label
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        color: _row.muted ? Theme.withAlpha(Theme.subtext, 0.7) : Theme.text
                        font.family: Settings.font
                        font.pixelSize: Settings.fontSize
                        font.weight: Font.Medium
                        renderType: Text.NativeRendering
                    }

                    // ── Now playing: title, artist, progress ───────────
                    Column {
                        id: _mediaCol
                        visible: _row._isMedia
                        width: Math.max(0, _line.width
                            - (ShellSettings.osdMediaCompact ? 26 : 38) - 10
                            - 10 - root._mediaCtrlW)
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: ShellSettings.osdMediaCompact ? 0 : 1

                        Text {
                            width: parent.width
                            text: _row.label
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            color: Theme.mix(Theme.text, Theme.accent, 0.10)
                            font.family: Settings.font
                            font.pixelSize: Settings.fontSize
                            font.weight: Font.DemiBold
                            renderType: Text.NativeRendering
                        }

                        Text {
                            width: parent.width
                            visible: !ShellSettings.osdMediaCompact
                            text: _row.detail.length > 0
                                ? _row.detail
                                : (Media.playing ? "Now playing" : "Paused")
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            color: Theme.withAlpha(Theme.subtext, 0.86)
                            font.family: Settings.font
                            font.pixelSize: Settings.fontSize - 2
                            renderType: Text.NativeRendering
                        }

                        Item {
                            width: parent.width
                            height: visible ? 2 : 0
                            visible: !ShellSettings.osdMediaCompact && Media.hasPosition

                            Rectangle {
                                anchors.fill: parent
                                radius: height / 2
                                antialiasing: true
                                color: Theme.withAlpha(Theme.text, 0.16)
                            }

                            Rectangle {
                                width: Math.max(0, parent.width * Media.positionRatio)
                                height: parent.height
                                radius: height / 2
                                antialiasing: true
                                color: Theme.withAlpha(Theme.accent, 0.9)

                                Behavior on width {
                                    enabled: !ShellSettings.reduceMotion
                                    NumberAnimation { duration: Motion.ms(450); easing.type: Easing.Linear }
                                }
                            }
                        }
                    }

                    // ── Transport controls ─────────────────────────────
                    // Hovering the island pauses its timeout, so these stay
                    // reachable; tapping a control acts on the active player.
                    Row {
                        id: _mediaCtl
                        visible: _row._isMedia
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2

                        readonly property int _btn: 28

                        Item {
                            width: _mediaCtl._btn; height: _mediaCtl._btn
                            opacity: Media.player && Media.player.canGoPrevious ? 1.0 : 0.28
                            HoverHandler {
                                enabled: Media.player && Media.player.canGoPrevious
                                cursorShape: Qt.PointingHandCursor
                            }
                            TapHandler {
                                enabled: Media.player && Media.player.canGoPrevious
                                onTapped: Media.previous()
                            }
                            Text {
                                anchors.centerIn: parent
                                text: "󰒮"
                                color: Theme.withAlpha(Theme.text, 0.9)
                                font.family: Settings.font
                                font.pixelSize: Settings.fontSize + 2
                                renderType: Text.NativeRendering
                            }
                        }

                        Item {
                            id: _osdPlay
                            width: _mediaCtl._btn; height: _mediaCtl._btn
                            opacity: Media.player && Media.player.canTogglePlaying ? 1.0 : 0.28
                            HoverHandler {
                                id: _osdPlayH
                                enabled: Media.player && Media.player.canTogglePlaying
                                cursorShape: Qt.PointingHandCursor
                            }
                            TapHandler {
                                id: _osdPlayT
                                enabled: Media.player && Media.player.canTogglePlaying
                                onTapped: Media.togglePlay()
                            }

                            Rectangle {
                                anchors.fill: parent
                                radius: width / 2
                                antialiasing: true
                                color: Theme.withAlpha(Theme.accent,
                                    _osdPlayT.pressed ? 0.30 : (_osdPlayH.hovered ? 0.22 : 0.14))
                                Behavior on color { ColorAnimation { duration: Motion.fast } }
                            }

                            Text {
                                anchors.centerIn: parent
                                text: Media.playing ? "󰏤" : "󰐊"
                                color: Theme.accent
                                font.family: Settings.font
                                font.pixelSize: Settings.fontSize + 3
                                renderType: Text.NativeRendering
                            }
                        }

                        Item {
                            width: _mediaCtl._btn; height: _mediaCtl._btn
                            opacity: Media.player && Media.player.canGoNext ? 1.0 : 0.28
                            HoverHandler {
                                enabled: Media.player && Media.player.canGoNext
                                cursorShape: Qt.PointingHandCursor
                            }
                            TapHandler {
                                enabled: Media.player && Media.player.canGoNext
                                onTapped: Media.next()
                            }
                            Text {
                                anchors.centerIn: parent
                                text: "󰒭"
                                color: Theme.withAlpha(Theme.text, 0.9)
                                font.family: Settings.font
                                font.pixelSize: Settings.fontSize + 2
                                renderType: Text.NativeRendering
                            }
                        }
                    }
                }
            }
        }
    }
}
