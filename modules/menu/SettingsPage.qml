pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "../../config"
import "../../services"

PageShell {
    id: root

    implicitHeight: _detail.height
    scaleFrom: 0.985
    enterFade: 145; enterScale: 165; exitFade: 110
    scaleEasing: Easing.OutQuart


    // lags behind MenuState.settingsSection during the swap; detail pane renders whichever section this points at
    property string _shownSection: MenuState.settingsSection

    // section id → { glyph, label, group }, for the detail-pane page header.
    readonly property var _sectionMeta: {
        const m = ({})
        const tree = MenuState.settingsTree
        for (let i = 0; i < tree.length; i++) {
            const it = tree[i]
            if (it.children) {
                for (let j = 0; j < it.children.length; j++) {
                    const c = it.children[j]
                    m[c.section] = { glyph: c.glyph, label: c.label, group: it.label }
                }
            } else {
                m[it.section] = { glyph: it.glyph, label: it.label, group: "" }
                    }
                }
            }

    // ── Detail pane ────────────────────────────────────────────────────────
    Item {
        id: _detail
        width:  root.width
        height: _detailHeader.height + _bodyGap + _detailBody.height

        readonly property int _bodyGap: 8

        readonly property real _bodyH:
                root._shownSection === "theme"      ? _secTheme.implicitHeight
              : root._shownSection === "motion"     ? _secMotion.implicitHeight
              : root._shownSection === "nightlight" ? _secNightLight.implicitHeight
              : root._shownSection === "surface"    ? _secSurface.implicitHeight
              : root._shownSection === "separators" ? _secSeparators.implicitHeight
              : root._shownSection === "underline"  ? _secUnderline.implicitHeight
              : root._shownSection === "clock"      ? _secClock.implicitHeight
              : root._shownSection === "workspaces" ? _secWorkspaces.implicitHeight
              : root._shownSection === "media"      ? _secMedia.implicitHeight
              : root._shownSection === "indicators" ? _secIndicators.implicitHeight
              : root._shownSection === "popups"     ? _secPopups.implicitHeight
              : root._shownSection === "osd"        ? _secOsd.implicitHeight
              : root._shownSection === "warnings"   ? _secWarnings.implicitHeight
              : root._shownSection === "updates"    ? _secUpdates.implicitHeight
              :                                       _secSystem.implicitHeight

        property real _slide: 0
        transform: Translate { y: _detail._slide }

        Connections {
            target: MenuState
            function onSettingsSectionChanged() {
                if (ShellSettings.reduceMotion) {
                    root._shownSection = MenuState.settingsSection
                    _detail.opacity = 1
                    _detail._slide = 0
                    return
                }
                if (!_detailSwap.running) _detailSwap.restart()
            }
        }

        SequentialAnimation {
            id: _detailSwap
            NumberAnimation { target: _detail; property: "opacity"; to: 0.0; duration: Motion.ms(60); easing.type: Easing.InCubic }
            ScriptAction    { script: { root._shownSection = MenuState.settingsSection; _detail._slide = 8 } }
            ParallelAnimation {
                NumberAnimation { target: _detail; property: "opacity"; to: 1.0; duration: Motion.ms(120); easing.type: Easing.OutCubic }
                NumberAnimation { target: _detail; property: "_slide";  to: 0.0; duration: Motion.ms(120); easing.type: Easing.OutQuart }
            }
            ScriptAction { script: if (root._shownSection !== MenuState.settingsSection) _detailSwapAgain.restart() }
        }
        Timer {
            id: _detailSwapAgain
            interval: 0
            onTriggered: if (!ShellSettings.reduceMotion && root._shownSection !== MenuState.settingsSection) _detailSwap.restart()
        }

            Item {
                id: _detailHeader
                width: parent.width
                height: 32
                readonly property var _meta: root._sectionMeta[root._shownSection]
                                            ?? ({ glyph: "", label: "", group: "" })

                // compact section title: no badge or rule, the card below supplies the structure
                Item {
                    id: _hdrIconSlot
                    anchors.left:           parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    width:  24
                    height: 24
                    Text {
                        anchors.centerIn: parent
                        text:           _detailHeader._meta.glyph
                        color:          Theme.withAlpha(Theme.menuTextMuted, 0.92)
                        font.family:    Settings.font
                        font.pixelSize: Settings.fontSize + 1
                        renderType:     Text.NativeRendering
                    }
                }
                Text {
                    id: _hdrTitle
                    anchors.left:           _hdrIconSlot.right
                    anchors.leftMargin:     9
                    anchors.right:          parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text:           _detailHeader._meta.label
                    color:          Theme.text
                    font.family:    Settings.font
                    font.pixelSize: Settings.fontSize + 3
                    font.weight:    Font.DemiBold
                    renderType:     Text.NativeRendering
                    elide:          Text.ElideRight
                }
            }

            Item {
                id: _detailBody
                y:      _detailHeader.height + _detail._bodyGap
                width:  parent.width
                height: _detail._bodyH

            SettingsSectionTheme { id: _secTheme; page: root }
            SettingsSectionMotion { id: _secMotion; page: root }
            SettingsSectionNightLight { id: _secNightLight; page: root }
            SettingsSectionSurface { id: _secSurface; page: root }
            SettingsSectionSeparators { id: _secSeparators; page: root }
            SettingsSectionUnderline { id: _secUnderline; page: root }
            SettingsSectionClock { id: _secClock; page: root }
            SettingsSectionWorkspaces { id: _secWorkspaces; page: root }
            SettingsSectionMedia { id: _secMedia; page: root }
            SettingsSectionIndicators { id: _secIndicators; page: root }
            SettingsSectionPopups { id: _secPopups; page: root }
            SettingsSectionOsd { id: _secOsd; page: root }
            SettingsSectionWarnings { id: _secWarnings; page: root }
            SettingsSectionSystem { id: _secSystem; page: root }
            SettingsSectionUpdates { id: _secUpdates; page: root }
            }   // _detailBody
    }
}
