pragma Singleton

import QtQuick
import Quickshell
import "../services"

Singleton {
    readonly property bool _n: ShellSettings.neutralTheme

    // neutral base tones (only the dark base changes); text/accent/status shared across tones and matugen. selectable in Appearance.
    // surfaces step clearly above the base (sidebar→card→surface, no clustering) with a whisper of cool in blue — graphite not dead grey, without a visible tint.
    readonly property var _tones: ({
        charcoal: { background: "#090a0c", surface: "#17191d", subtext: "#a0a3aa" },
        black:    { background: "#030303", surface: "#101114", subtext: "#9699a0" },
        auto:     { background: null,      surface: null,      subtext: null      },
        white:    { background: "#f2f3f5", surface: "#ffffff", subtext: "#6c6f78" }
    })
    // custom tone derives surface/subtext from the picked base so elevation steps stay intact
    readonly property var _pal: {
        if (ShellSettings.baseTone === "custom") {
            const cb = Qt.color(ShellSettings.customBase)
            return { background: cb, surface: mix(cb, "#f2f4f8", 0.060), subtext: mix("#a0a3aa", cb, 0.10) }
        }
        return _tones[ShellSettings.baseTone] ?? _tones.charcoal
    }

    // wallpaper mode can accent from any material role (secondary/tertiary land in success/warning)
    readonly property color _matuAccent: ShellSettings.matugenAccentRole === "secondary" ? MatugenColors.success
                                       : ShellSettings.matugenAccentRole === "tertiary"  ? MatugenColors.warning
                                       : MatugenColors.accent

    readonly property bool _w: ShellSettings.baseTone === "white"

    readonly property color background: _n ? (_pal.background ?? MatugenColors.background) : MatugenColors.background
    readonly property color surface:    _n ? (_pal.surface ?? MatugenColors.surface)       : MatugenColors.surface
    readonly property color text:       _w ? "#2c2e33" : (_n ? "#f2f4f8" : MatugenColors.text)
    readonly property color subtext:    _w ? "#5a5d66" : (_n ? (_pal.subtext ?? MatugenColors.subtext) : MatugenColors.subtext)
    readonly property color accent:     _n ? (ShellSettings.neutralAccentAuto ? MatugenColors.accent : ShellSettings.neutralAccent) : _matuAccent
    readonly property color error:      _n ? "#f7768e" : MatugenColors.error
    readonly property color warning:    _n ? "#e0af68" : MatugenColors.warning
    readonly property color success:    _n ? "#9ece6a" : MatugenColors.success

    // neutral mode keeps chrome neutral — accent only for active/focus/selected/status, not tinting every pane
    readonly property color outline: _n ? withAlpha(subtext, 0.14)
                                        : withAlpha(mix(subtext, accent, 0.22), 0.17)

    readonly property real _blurFactor: ShellSettings.panelBlur ? ShellSettings.panelBlurStrength : 1.0

    readonly property color panel: ShellSettings.barMatchMenuOpacity
        ? withAlpha(_menuBg, ShellSettings.menuOpacity * _blurFactor)
        : ShellSettings.barCustomColor
            ? withAlpha(mix(background, accent, 0.25), ShellSettings.barOpacity * _blurFactor)
            : _w ? withAlpha(background, ShellSettings.barOpacity * _blurFactor)
                 : withAlpha("#000000", ShellSettings.barOpacity * _blurFactor)

    // When base tone is "auto" the menu picks up the same accent-tinted background
    // the bar uses with barCustomColor, so the whole shell reads as one surface.
    readonly property color _menuBg: _w ? background
        : ShellSettings.baseTone === "auto" ? mix(background, accent, 0.25)
        : background
    readonly property color popup: withAlpha(_menuBg, ShellSettings.menuOpacity)

    // Bar surface: in Wallpaper mode the strip picks up a whisper of the
    // generated accent at its ends, while the centre stays the plain panel so
    // text contrast doesn't drift. Neutral stays effectively flat.
    readonly property color barSurfaceStart: withAlpha(mix(panel, accent, _n ? 0.015 : 0.075), panel.a)
    readonly property color barSurfaceEnd:   withAlpha(mix(panel, accent, _n ? 0.005 : 0.035), panel.a)
    // Group capsules: one quiet elevation step above the bar, so the clusters
    // read as islands without adding another full panel.
    readonly property color barCapsule:      withAlpha(mix(panel, text, 0.05), Math.min(0.55, panel.a * 0.9))
    readonly property color barCapsuleLine:  withAlpha(mix(subtext, accent, _n ? 0.14 : 0.26), 0.16)
    // Edge hairline: neutral keeps the old subtext seam; Wallpaper leans it
    // toward the generated accent.
    readonly property color barEdge:         _n ? subtext : mix(subtext, accent, 0.32)

    // tonal elevation: dark-mode depth reads lighter-on-darker, so menu surfaces step UP from base (~6/8% toward text). cards/panels = L1, interactive tiles a hair higher.
    readonly property color menuPane:        _n ? withAlpha(mix(_menuBg, text, 0.030), ShellSettings.menuOpacity)
                                                : withAlpha(mix(_menuBg, surface, 0.18), ShellSettings.menuOpacity)
    readonly property color menuCard:        _n ? withAlpha(mix(_menuBg, text, 0.060), ShellSettings.menuOpacity)
                                                : withAlpha(mix(_menuBg, text, 0.07), ShellSettings.menuOpacity)
    readonly property color menuCardBorder:  _n ? withAlpha(subtext, 0.105)
                                                : withAlpha(mix(subtext, accent, 0.22), 0.17)
    readonly property color menuDivider:     _n ? withAlpha(subtext, 0.075)
                                                : withAlpha(subtext, 0.085)
    readonly property color menuHover:       accent
    readonly property color menuControl:     _n ? withAlpha(mix(_menuBg, text, 0.090), ShellSettings.menuOpacity)
                                                : withAlpha(mix(_menuBg, text, 0.09), ShellSettings.menuOpacity)
    readonly property color menuControlLine: _n ? withAlpha(subtext, 0.115)
                                                : withAlpha(subtext, 0.135)
    readonly property color menuControlLineHot: _n ? withAlpha(subtext, 0.18)
                                                   : withAlpha(mix(subtext, accent, 0.18), 0.20)
    readonly property color menuTrack:       _n ? withAlpha(subtext, 0.14)
                                                : withAlpha(subtext, 0.16)
    readonly property color menuTextMuted:   mix(subtext, text, _n ? 0.30 : 0.24)
    readonly property color menuTextFaint:   mix(subtext, text, _n ? 0.15 : 0.10)

    readonly property int radiusPanel:   14
    readonly property int radiusCard:    12
    readonly property int radiusControl: 10

    readonly property int gapSection: 12

    function withAlpha(c: color, a: real): color {
        return Qt.rgba(c.r, c.g, c.b, a)
    }

    // linear blend of two opaque colors — use for "tinted surface" instead of withAlpha(); stays opaque so it doesn't pick up what's behind the panel
    function mix(base: color, tint: color, a: real): color {
        return Qt.rgba(
            base.r * (1 - a) + tint.r * a,
            base.g * (1 - a) + tint.g * a,
            base.b * (1 - a) + tint.b * a,
            1.0
        )
    }

    // notification-row surface: elevated menu/card tone, error-tinted when critical, lifted on hover. shared by popups + history so neutral mode doesn't fall back to the flatter generic surface.
    function rowFill(hovered: bool, danger: bool): color {
        return danger ? mix(menuCard, error, hovered ? 0.18 : 0.13)
                      : hovered ? mix(menuCard, text, 0.045) : menuCard
    }
}
