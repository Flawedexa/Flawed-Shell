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
    readonly property int  _padX:  16
    readonly property int  _padY:  10
    readonly property int  _gap:   6
    readonly property int  _w:     340

    property real _op:    0
    property real _y:     root._bottom ? 9 : -9
    property real _scale: 0.94

    implicitWidth:  root._w
    implicitHeight: _col.implicitHeight + root._padY * 2
    visible:        root.active && root._op > 0.001
    state:          root.active && OsdBarState.activeCount > 0 ? "visible" : "hidden"

    Behavior on implicitHeight {
        enabled: !ShellSettings.reduceMotion
        NumberAnimation { duration: Motion.ms(170); easing.type: Easing.OutCubic }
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
                required property bool muted
                required property bool hasBar
                required property real clamped
                required property bool closing
                required property var fillColor
                required property var barColor

                readonly property bool _isMedia: _row.kind === "media"
                readonly property bool _artReady: _art.status === Image.Ready

                width:  _col.width
                height: _row.closing ? 0 : root._rowH
                visible: !_row.closing
                clip: true

                Behavior on y { enabled: !ShellSettings.reduceMotion; NumberAnimation { duration: Motion.ms(150); easing.type: Easing.OutCubic } }

                Row {
                    id: _line
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 10

                    // ── Leading glyph or album art ──────────────────────
                    Item {
                        width: 20
                        height: 20

                        Image {
                            id: _art
                            anchors.fill: parent
                            visible: _row._isMedia && status === Image.Ready
                            source: _row._isMedia ? Media.stableArtUrl : ""
                            sourceSize.width: 40
                            sourceSize.height: 40
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            smooth: true
                        }

                        Rectangle {
                            anchors.fill: parent
                            visible: _row._isMedia && !_row._artReady
                            radius: 5
                            antialiasing: true
                            color: Theme.menuControl
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: !_row._isMedia || !_row._artReady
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

                    // ── Alert / media copy ──────────────────────────────
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: !_row.hasBar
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
                }

                // Media progress trace along the row's bottom edge.
                Rectangle {
                    visible: _row._isMedia && Media.hasPosition
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    width: Math.max(0, parent.width * Media.positionRatio)
                    height: 1.5
                    radius: height / 2
                    antialiasing: true
                    color: Theme.withAlpha(Theme.accent, 0.85)
                }
            }
        }
    }
}
