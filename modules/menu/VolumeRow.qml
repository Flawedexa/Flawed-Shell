pragma ComponentBehavior: Bound

import QtQuick
import "../../config"
import "../../services"

// Volume slider with the output-device dropdown built in: the chevron on the
// row expands the device list inline, directly beneath the slider, within the
// card. Option styling mirrors SelectRow.
Item {
    id: root

    property bool open: false
    property real topRadius:    0
    property real bottomRadius: 0
    property real cardInset:    1

    width: parent ? parent.width : 0
    implicitHeight: _slider.height + _options.height
    height: implicitHeight

    function _focusCurrentSink(): void {
        if (!root.open) return
        for (let i = 0; i < _sinkRepeater.count; i++) {
            const item = _sinkRepeater.itemAt(i)
            if (item && item.active) {
                item.forceActiveFocus()
                return
            }
        }
        const first = _sinkRepeater.itemAt(0)
        if (first) first.forceActiveFocus()
        else if (_streamRepeater.count > 0) _streamRepeater.itemAt(0).forceActiveFocus()
    }

    function _focusSinkIndex(index: int): void {
        if (!root.open || _sinkRepeater.count <= 0) return
        const i = Math.max(0, Math.min(_sinkRepeater.count - 1, index))
        const item = _sinkRepeater.itemAt(i)
        if (item) item.forceActiveFocus()
    }

    // Fold the dropdown away if the extra devices and app streams vanish.
    Connections {
        target: Audio
        function onSinkCountChanged() { if (Audio.sinkCount <= 1 && Audio.streamCount <= 0) root.open = false }
        function onStreamCountChanged() { if (Audio.sinkCount <= 1 && Audio.streamCount <= 0) root.open = false }
    }

    QuickSlider {
        id: _slider
        y: 0
        width: parent.width
        topRadius:    root.topRadius
        bottomRadius: root.open ? 0 : root.bottomRadius
        cardInset:    root.cardInset
        glyph: Audio.icon
        wheelKey: "volume"
        accessibleName: "Volume"
        value: Audio.uiVolume
        valueText: Audio.label
        glyphClickable: true
        expandable: Audio.sinkCount > 1 || Audio.streamCount > 0
        expanded: root.open
        onGlyphClicked: Audio.toggleMute()
        onExpandToggled: {
            root.open = !root.open
            if (root.open) Qt.callLater(root._focusCurrentSink)
        }
        onMoved: (v) => Audio.setVolume(v)
    }

    Item {
        id: _options
        anchors.top: _slider.bottom
        width: parent.width
        height: root.open ? _optCol.implicitHeight + 4 : 0
        clip: true
        visible: height > 0.5

        Behavior on height {
            enabled: !ShellSettings.reduceMotion
            NumberAnimation {
                duration:    root.open ? Motion.medium : Motion.fast
                easing.type: root.open ? Easing.OutQuart : Easing.InCubic
            }
        }

        Column {
            id: _optCol
            width: parent.width
            y:       root.open ? 0 : -8
            opacity: root.open ? 1.0 : 0.0

            Behavior on y {
                enabled: !ShellSettings.reduceMotion
                NumberAnimation {
                    duration:    root.open ? Motion.medium : Motion.fast
                    easing.type: root.open ? Easing.OutQuart : Easing.InCubic
                }
            }
            Behavior on opacity {
                enabled: !ShellSettings.reduceMotion
                NumberAnimation {
                    duration:    root.open ? Motion.medium : Motion.fast
                    easing.type: root.open ? Easing.OutCubic : Easing.InCubic
                }
            }

            Item {
                width:  parent.width
                height: visible ? 22 : 0
                visible: Audio.sinkCount > 1

                Text {
                    anchors.left: parent.left; anchors.leftMargin: 38
                    anchors.verticalCenter: parent.verticalCenter
                    text: "OUTPUT"
                    color: Theme.withAlpha(Theme.subtext, 0.55)
                    font.family: Settings.font
                    font.pixelSize: Math.max(9, Settings.fontSize - 3)
                    font.letterSpacing: 1.2
                    renderType: Text.NativeRendering
                }
            }

            Repeater {
                id: _sinkRepeater
                model: root.open ? Audio.sinkModel : []
                delegate: Item {
                    id: _opt
                    required property var modelData
                    required property int index
                    readonly property bool active: modelData.value === Audio.sink

                    width:  _optCol.width
                    height: 36

                    function _choose(): void {
                        Audio.setSink(_opt.modelData.value)
                        root.open = false
                        _slider.forceActiveFocus()
                    }

                    Accessible.role: Accessible.ListItem
                    Accessible.name: _opt.modelData.label
                    Accessible.description: _opt.active ? "Current output" : "Output device"
                    activeFocusOnTab: root.open
                    Keys.onSpacePressed:  event => { if (!event.isAutoRepeat) _opt._choose(); event.accepted = true }
                    Keys.onReturnPressed: event => { if (!event.isAutoRepeat) _opt._choose(); event.accepted = true }
                    Keys.onEnterPressed:  event => { if (!event.isAutoRepeat) _opt._choose(); event.accepted = true }
                    Keys.onEscapePressed: event => { root.open = false; _slider.forceActiveFocus(); event.accepted = true }
                    Keys.onUpPressed:     event => { root._focusSinkIndex(_opt.index - 1); event.accepted = true }
                    Keys.onDownPressed:   event => { root._focusSinkIndex(_opt.index + 1); event.accepted = true }
                    Keys.onPressed: event => {
                        if (event.key === Qt.Key_Home) {
                            root._focusSinkIndex(0)
                            event.accepted = true
                        } else if (event.key === Qt.Key_End) {
                            root._focusSinkIndex(_sinkRepeater.count - 1)
                            event.accepted = true
                        }
                    }

                    HoverHandler { id: _optHov; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: _opt._choose() }

                    RowHoverBg {
                        anchors.fill: parent
                        bottomRadius: _opt.index === Audio.sinkModel.length - 1
                            && Audio.streamCount === 0 ? root.bottomRadius : 0
                        cardInset:    root.cardInset
                        active:       _optHov.hovered || _opt.activeFocus
                        fillOpacity:  _opt.activeFocus ? 0.13 : 0.08
                    }

                    Rectangle {
                        anchors.left: parent.left; anchors.leftMargin: 2
                        anchors.verticalCenter: parent.verticalCenter
                        width:   3
                        height:  _opt.active ? 16 : 0
                        radius:  2
                        color:   Theme.accent
                        opacity: _opt.active ? 0.90 : 0.0
                        Behavior on height  { enabled: !ShellSettings.reduceMotion; NumberAnimation { duration: Motion.fast; easing.type: Easing.OutCubic } }
                        Behavior on opacity { enabled: !ShellSettings.reduceMotion; NumberAnimation { duration: Motion.fast } }
                    }

                    Text {
                        anchors.left: parent.left;  anchors.leftMargin: 42
                        anchors.right: parent.right; anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        text:       _opt.modelData.label
                        textFormat: Text.PlainText
                        elide:      Text.ElideRight
                        color: _opt.active
                            ? Theme.accent
                            : Theme.withAlpha(Theme.text, (_optHov.hovered || _opt.activeFocus) ? 0.90 : 0.70)
                        font.family:    Settings.font
                        font.pixelSize: Settings.fontSize
                        font.weight:    _opt.active ? Font.DemiBold : Font.Normal
                        renderType:     Text.NativeRendering
                        Behavior on color { ColorAnimation { duration: Motion.fast } }
                    }
                }
            }

            Item {
                width:  parent.width
                height: visible ? 26 : 0
                visible: Audio.streamCount > 0

                Rectangle {
                    visible: Audio.sinkCount > 1
                    anchors.left: parent.left; anchors.right: parent.right
                    anchors.leftMargin: 38; anchors.rightMargin: 12
                    anchors.top: parent.top; anchors.topMargin: 2
                    height: 1
                    color: Theme.withAlpha(Theme.subtext, 0.10)
                }

                Text {
                    anchors.left: parent.left; anchors.leftMargin: 38
                    anchors.bottom: parent.bottom; anchors.bottomMargin: 5
                    text: "APPS"
                    color: Theme.withAlpha(Theme.subtext, 0.55)
                    font.family: Settings.font
                    font.pixelSize: Math.max(9, Settings.fontSize - 3)
                    font.letterSpacing: 1.2
                    renderType: Text.NativeRendering
                }
            }

            Repeater {
                id: _streamRepeater
                model: root.open ? Audio.streams : []
                delegate: Item {
                    id: _stream
                    required property var modelData
                    required property int index
                    readonly property var node: modelData
                    readonly property var nodeAudio: node && node.audio ? node.audio : null
                    readonly property real vol: nodeAudio
                        ? Math.max(0, Math.min(1, nodeAudio.volume)) : 0
                    readonly property bool isMuted: nodeAudio ? nodeAudio.muted : false
                    readonly property string appName: Audio.streamAppName(node)
                    readonly property string detail: Audio.streamDetail(node)
                    readonly property string iconPath: Audio.streamIcon(node)
                    readonly property int pct: Math.round(vol * 100)
                    // Narrow menus get a shorter slider so the app name keeps
                    // enough room to be readable.
                    readonly property real _sliderW: Math.max(52, Math.min(76, _optCol.width * 0.23))

                    width:  _optCol.width
                    height: 46
                    activeFocusOnTab: root.open

                    Accessible.role: Accessible.Slider
                    Accessible.name: "App volume: " + appName
                    Accessible.description: isMuted ? "Muted" : pct + "%"

                    Keys.onPressed: event => {
                        if (event.key === Qt.Key_Escape) {
                            root.open = false
                            _slider.forceActiveFocus()
                            event.accepted = true
                        } else if (event.key === Qt.Key_Space) {
                            Audio.toggleStreamMute(_stream.node)
                            event.accepted = true
                        } else {
                            _streamSlider.handleKey(event)
                        }
                    }

                    HoverHandler { id: _streamHov; cursorShape: Qt.PointingHandCursor }

                    RowHoverBg {
                        anchors.fill: parent
                        bottomRadius: _stream.index === Audio.streams.length - 1
                            ? root.bottomRadius : 0
                        cardInset:    root.cardInset
                        active:       _streamHov.hovered || _stream.activeFocus
                        fillOpacity:  _stream.activeFocus ? 0.13 : 0.08
                    }

                    Item {
                        id: _streamIconBox
                        anchors.left: parent.left; anchors.leftMargin: 14
                        anchors.verticalCenter: parent.verticalCenter
                        width: 18; height: 18

                        Image {
                            id: _streamIconImg
                            anchors.fill: parent
                            source: _stream.iconPath
                            sourceSize.width: 36; sourceSize.height: 36
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            asynchronous: true
                            visible: status === Image.Ready
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: _streamIconImg.status !== Image.Ready
                            text: "󰝚"
                            color: Theme.withAlpha(Theme.subtext, 0.75)
                            font.family: Settings.font
                            font.pixelSize: Settings.fontSize + 1
                            renderType: Text.NativeRendering
                        }
                    }

                    Column {
                        id: _streamLabels
                        anchors.left: _streamIconBox.right; anchors.leftMargin: 8
                        anchors.right: _streamSlider.left; anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        Text {
                            width: parent.width
                            text: _stream.appName
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            color: _stream.isMuted
                                ? Theme.withAlpha(Theme.subtext, 0.75)
                                : Theme.withAlpha(Theme.text, 0.92)
                            font.family: Settings.font
                            font.pixelSize: Settings.fontSize
                            font.weight: Font.Medium
                            renderType: Text.NativeRendering
                        }

                        Text {
                            width: parent.width
                            visible: _stream.detail.length > 0
                            text: _stream.detail
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            color: Theme.withAlpha(Theme.subtext, 0.58)
                            font.family: Settings.font
                            font.pixelSize: Math.max(9, Settings.fontSize - 3)
                            renderType: Text.NativeRendering
                        }
                    }

                    SliderTrack {
                        id: _streamSlider
                        anchors.right: _streamPct.left; anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        width:  _stream._sliderW
                        height: 16
                        min: 0; max: 1; step: 0.05
                        interactive: root.open
                        focused: _stream.activeFocus
                        value: _stream.vol
                        onChanged: value => Audio.setStreamVolume(_stream.node, value)
                    }

                    Text {
                        id: _streamPct
                        anchors.right: _streamMute.left; anchors.rightMargin: 4
                        anchors.verticalCenter: parent.verticalCenter
                        width: 30
                        horizontalAlignment: Text.AlignRight
                        text: _stream.pct + "%"
                        color: Theme.withAlpha(Theme.text, _stream.isMuted ? 0.40 : 0.60)
                        font.family: Settings.font
                        font.pixelSize: Math.max(9, Settings.fontSize - 3)
                        renderType: Text.NativeRendering
                    }

                    Item {
                        id: _streamMute
                        anchors.right: parent.right; anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        width: 18; height: 18
                        opacity: _stream.nodeAudio ? 1 : 0.3

                        Accessible.role: Accessible.Button
                        Accessible.name: (_stream.isMuted ? "Unmute " : "Mute ") + _stream.appName

                        HoverHandler { id: _streamMuteHov; cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: Audio.toggleStreamMute(_stream.node) }

                        Text {
                            anchors.centerIn: parent
                            text: _stream.isMuted ? "󰖁" : "󰕾"
                            color: _stream.isMuted
                                ? Theme.withAlpha(Theme.accent, 0.9)
                                : Theme.withAlpha(Theme.subtext, _streamMuteHov.hovered ? 0.95 : 0.72)
                            font.family: Settings.font
                            font.pixelSize: Settings.fontSize + 1
                            renderType: Text.NativeRendering
                            Behavior on color { ColorAnimation { duration: Motion.fast } }
                        }
                    }
                }
            }
        }
    }
}
