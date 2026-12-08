import QtQuick
import "../../config"
import "../../services"
import "../common"

// Synced lyric lines for the media popup. The list keeps the current line in
// the middle and dims past/future lines; manual scrolling is allowed, and the
// next line change re-centres it.
Item {
    id: root

    readonly property int _listH: 84

    implicitHeight: _col.implicitHeight

    function _center(): void {
        if (!Lyrics.available) { _list.positionViewAtBeginning(); return }
        const i = Lyrics.lineIndex
        if (i < 0) _list.positionViewAtBeginning()
        else _list.positionViewAtIndex(i, ListView.Center)
    }

    Connections {
        target: Lyrics
        function onLineIndexChanged() { root._center() }
        function onLinesChanged() { Qt.callLater(root._center) }
    }

    Component.onCompleted: Qt.callLater(root._center)
    onVisibleChanged: if (visible) Qt.callLater(root._center)

    Column {
        id: _col
        width: parent.width
        spacing: 4

        Row {
            width: parent.width
            height: 14
            spacing: 6

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "󰎆"
                color: Theme.withAlpha(Theme.accent, 0.75)
                font.family: Settings.font
                font.pixelSize: Settings.fontSize - 2
                renderType: Text.NativeRendering
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "LYRICS"
                color: Theme.withAlpha(Theme.subtext, 0.55)
                font.family: Settings.font
                font.pixelSize: Math.max(9, Settings.fontSize - 3)
                font.letterSpacing: 1.2
                renderType: Text.NativeRendering
            }

            Item { width: Math.max(0, parent.width - 140); height: 1 }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "LRCLIB"
                color: Theme.withAlpha(Theme.subtext, 0.28)
                font.family: Settings.font
                font.pixelSize: Math.max(8, Settings.fontSize - 4)
                font.letterSpacing: 0.6
                renderType: Text.NativeRendering
            }
        }

        Item {
            width: parent.width
            height: root._listH
            clip: true

            ListView {
                id: _list
                anchors.fill: parent
                model: Lyrics.lines
                spacing: 4
                boundsBehavior: Flickable.StopAtBounds
                flickableDirection: Flickable.VerticalFlick
                interactive: true
                cacheBuffer: 120

                delegate: Text {
                    required property var modelData
                    required property int index

                    width: _list.width
                    text: modelData.text
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    color: index === Lyrics.lineIndex
                        ? Theme.accent
                        : Theme.withAlpha(Theme.text,
                            index < Lyrics.lineIndex ? 0.34 : 0.60)
                    font.family: Settings.font
                    font.pixelSize: Settings.fontSize
                    font.weight: index === Lyrics.lineIndex ? Font.DemiBold : Font.Normal
                    renderType: Text.NativeRendering
                    Behavior on color { ColorAnimation { duration: Motion.fast } }
                }
            }

            ListEdgeFade {
                anchors.fill: parent
                list: _list
                fadeColor: Theme.popup
                thickness: 12
                ramp: 20
                maxOpacity: 0.72
            }
        }
    }
}
