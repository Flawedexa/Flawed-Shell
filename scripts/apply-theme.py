#!/usr/bin/env python3
"""Apply a matugen palette to the desktop's non-shell surfaces.

Flawed-Shell generates a matugen JSON palette for the shell. This script
reuses that same payload to colour the rest of the session:

    ~/.cache/Flawed-Shell/hypr-scheme.lua   Hyprland scheme table
    ~/.config/foot/foot.ini                 [colors-dark] block
    ~/.config/gtk-3.0/gtk.css               @define-color block
    ~/.config/gtk-4.0/gtk.css
    ~/.config/qtengine/caelestia.colors     KDE/Qt colour scheme
    ~/.config/qtengine/flawed.colors

It is called by WallpaperTheme after a successful matugen run when the
"Theme apps" setting is on. ``--json -`` reads the palette from stdin.

Everything is best-effort: a missing directory or unwritable file is reported
but never aborts the rest of the theme. Pass ``--reload`` to ask Hyprland to
re-read its config so the generated scheme cache takes effect immediately.
"""

from __future__ import annotations

import argparse
import colorsys
import json
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

# ANSI hues anchored to the usual terminal colours. Material's roles are too
# close together (a green wallpaper makes primary/secondary/tertiary all
# green), so take the palette's saturation and lightness and rotate the hue to
# keep red/green/yellow/blue/magenta/cyan recognisable while still matching the
# wallpaper's character.
_ANSI_HUES = {
    1: 0.000,  # red
    2: 0.333,  # green
    3: 0.167,  # yellow
    4: 0.667,  # blue
    5: 0.833,  # magenta
    6: 0.500,  # cyan
}


def _home() -> Path:
    return Path(os.environ.get("HOME", str(Path.home())))


def _config_home() -> Path:
    base = os.environ.get("XDG_CONFIG_HOME", "")
    return Path(base) if base else _home() / ".config"


def _cache_home() -> Path:
    base = os.environ.get("XDG_CACHE_HOME", "")
    return Path(base) if base else _home() / ".cache"


def _camel(role: str) -> str:
    return re.sub(r"_([a-z])", lambda m: m.group(1).upper(), role)


def _load_palette(source: str) -> dict:
    if source == "-":
        return json.load(sys.stdin)
    if source == "env":
        return json.loads(os.environ["FLAWED_THEME_JSON"])
    with open(source, encoding="utf-8") as fh:
        return json.load(fh)


def _colour_map(data: dict) -> dict[str, str]:
    """Flatten matugen v4's per-mode role structure into dark hex strings."""
    colors = data.get("colors", data)
    out: dict[str, str] = {}
    for role, value in colors.items():
        if isinstance(value, str):
            out[role] = value if value.startswith("#") else "#" + value
            continue
        if not isinstance(value, dict):
            continue
        entry = value.get("dark") or value.get("default") or value.get("light")
        if isinstance(entry, dict):
            hexv = entry.get("color")
            if isinstance(hexv, str) and hexv:
                out[role] = hexv if hexv.startswith("#") else "#" + hexv
    return out


def _bare(hexv: str) -> str:
    return hexv.lstrip("#").lower()


def _pick(colors: dict[str, str], role: str, fallback: str = "#000000") -> str:
    return colors.get(role, fallback)


def _rgb(hexv: str) -> tuple[float, float, float]:
    value = hexv.lstrip("#")
    if len(value) == 3:
        value = "".join(ch * 2 for ch in value)
    try:
        return tuple(int(value[i:i + 2], 16) / 255.0 for i in (0, 2, 4))  # type: ignore[return-value]
    except (ValueError, IndexError):
        return (0.5, 0.5, 0.5)


def _hls_hex(hue: float, light: float, sat: float) -> str:
    r, g, b = colorsys.hls_to_rgb(hue % 1.0, max(0.0, min(1.0, light)),
                                  max(0.0, min(1.0, sat)))
    return "#" + "".join(f"{round(v * 255):02x}" for v in (r, g, b))


def _term_colours(colors: dict[str, str]) -> list[str]:
    """Return 16 ANSI colours that follow the palette's tone."""
    base = colors.get("primary") or "#c0c0c0"
    _h, light, sat = colorsys.rgb_to_hls(*_rgb(base))
    # Terminal text needs to stay readable on the dark background even when the
    # wallpaper is nearly monochrome.
    sat = max(sat, 0.42)
    light = max(0.58, min(0.78, light))

    out = [colors.get("surface_variant", "#444444") for _ in range(16)]
    out[0] = colors.get("surface_variant", "#444444")
    out[7] = colors.get("on_surface_variant", "#c0c0c0")
    out[8] = colors.get("outline", "#777777")
    out[15] = colors.get("on_surface", "#e0e0e0")

    for index, hue in _ANSI_HUES.items():
        out[index] = _hls_hex(hue, light, sat)
        out[index + 8] = _hls_hex(hue, min(0.92, light + 0.10),
                                  min(1.0, sat + 0.05))

    # Keep error red semantic rather than a hue-rotated approximation.
    error = colors.get("error")
    if error:
        out[1] = error
        out[9] = error
    return out


def _write_atomic(path: Path, text: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_name(path.name + ".tmp")
    tmp.write_text(text, encoding="utf-8")
    os.replace(tmp, path)


def _hypr_scheme(colors: dict[str, str]) -> str:
    lines = [
        "-- Generated by Flawed-Shell from the wallpaper palette.",
        "-- Loaded after scheme/current.lua; overrides it while present.",
        "-- Overwritten on every palette change; do not edit.",
        "",
        "scheme = {",
    ]
    keys = set(colors.keys())
    for role in sorted(keys):
        lines.append(f'    {_camel(role)} = "{_bare(colors[role])}",')
    for index, colour in enumerate(_term_colours(colors)):
        lines.append(f'    term{index} = "{_bare(colour)}",')
    # A couple of aliases the old hand-converted scheme exposed.
    lines.append(f'    success = "{_bare(_pick(colors, "secondary"))}",')
    lines.append(f'    onSuccess = "{_bare(_pick(colors, "on_secondary"))}",')
    lines.append(f'    successContainer = "{_bare(_pick(colors, "secondary_container"))}",')
    lines.append(f'    onSuccessContainer = "{_bare(_pick(colors, "on_secondary_container"))}",')
    lines.append("}")
    lines.append("")
    return "\n".join(lines)


def _foot_block(colors: dict[str, str], alpha: str) -> str:
    def c(role: str) -> str:
        return _bare(_pick(colors, role))

    rows = [
        "[colors-dark]",
        f"alpha={alpha}",
        f"background={c('background')}",
        f"foreground={c('on_surface')}",
    ]
    for index, colour in enumerate(_term_colours(colors)):
        name = f"regular{index}" if index < 8 else f"bright{index - 8}"
        rows.append(f"{name}={_bare(colour)}")
    rows.append("")
    return "\n".join(rows)


def _apply_foot(colors: dict[str, str]) -> None:
    path = _config_home() / "foot" / "foot.ini"
    if not path.exists():
        return
    text = path.read_text(encoding="utf-8")
    alpha = "0.78"
    m = re.search(r"^\[colors-dark\]\s*$.*?^alpha=([0-9.]+)\s*$", text, re.M | re.S)
    if m:
        alpha = m.group(1)
    block = _foot_block(colors, alpha)
    # Replace [colors-dark] through the line before the next section header.
    pattern = re.compile(r"^\[colors-dark\]\s*$.*?(?=^\[|\Z)", re.M | re.S)
    if pattern.search(text):
        text = pattern.sub(block + "\n", text, count=1)
    else:
        text = text.rstrip() + "\n\n" + block
    _write_atomic(path, text)


def _gtk_css(colors: dict[str, str]) -> str:
    def c(role: str) -> str:
        return _pick(colors, role)

    return "\n".join([
        f"@define-color accent_color {c('primary')};",
        f"@define-color accent_fg_color {c('on_primary')};",
        f"@define-color accent_bg_color {c('primary')};",
        f"@define-color window_bg_color {c('background')};",
        f"@define-color window_fg_color {c('on_background')};",
        f"@define-color headerbar_bg_color {c('surface_container')};",
        f"@define-color headerbar_fg_color {c('on_surface')};",
        f"@define-color popover_bg_color {c('surface_container')};",
        f"@define-color popover_fg_color {c('on_surface')};",
        f"@define-color view_bg_color {c('background')};",
        f"@define-color view_fg_color {c('on_surface')};",
        f"@define-color card_bg_color {c('surface_container')};",
        f"@define-color card_fg_color {c('on_surface')};",
        "@define-color sidebar_bg_color @window_bg_color;",
        "@define-color sidebar_fg_color @window_fg_color;",
        "@define-color sidebar_border_color @window_bg_color;",
        "@define-color sidebar_backdrop_color @window_bg_color;",
        "@define-color theme_selected_bg_color alpha(@accent_color, 0.15);",
        "@define-color theme_selected_fg_color @window_fg_color;",
        "",
        '@import "thunar.css";',
        "",
    ])


def _apply_gtk(colors: dict[str, str]) -> None:
    css = _gtk_css(colors)
    for version in ("gtk-3.0", "gtk-4.0"):
        path = _config_home() / version / "gtk.css"
        if path.parent.exists():
            _write_atomic(path, css)


def _qt_scheme(colors: dict[str, str]) -> str:
    def c(role: str) -> str:
        return _pick(colors, role)

    surface = c("surface_container")
    surface_high = c("surface_container_high")
    background = c("background")
    text = c("on_surface")
    subtext = c("on_surface_variant")
    accent = c("primary")
    on_accent = c("on_primary")
    error = c("error")
    positive = c("secondary")
    neutral = c("tertiary")
    link = c("primary")
    visited = c("tertiary")
    inactive = c("outline")

    sections = {
        "ColorEffects:Disabled": {
            "Color": surface,
            "ColorAmount": "0.5",
            "ColorEffect": "3",
            "ContrastAmount": "0",
            "ContrastEffect": "0",
            "IntensityAmount": "0",
            "IntensityEffect": "0",
        },
        "ColorEffects:Inactive": {
            "ChangeSelectionColor": "true",
            "Color": background,
            "ColorAmount": "0.025",
            "ColorEffect": "0",
            "ContrastAmount": "0.1",
            "ContrastEffect": "0",
            "Enable": "true",
            "IntensityAmount": "0",
            "IntensityEffect": "0",
        },
    }

    normal = {
        "BackgroundAlternate": surface_high,
        "BackgroundNormal": surface,
        "DecorationFocus": accent,
        "DecorationHover": accent,
        "ForegroundActive": text,
        "ForegroundInactive": inactive,
        "ForegroundLink": link,
        "ForegroundNegative": error,
        "ForegroundNeutral": neutral,
        "ForegroundNormal": text,
        "ForegroundPositive": positive,
        "ForegroundVisited": visited,
    }
    for name in ("Button", "Complementary", "Header", "Header][Inactive",
                 "Tooltip", "View", "Window"):
        section = dict(normal)
        if name in ("View",):
            section["BackgroundNormal"] = background
        if name in ("Header", "Header][Inactive", "Tooltip"):
            section["ForegroundNormal"] = text
        sections[f"Colors:{name}"] = section

    sections["Colors:Selection"] = {
        "BackgroundAlternate": accent,
        "BackgroundNormal": accent,
        "DecorationFocus": accent,
        "DecorationHover": c("primary_fixed_dim"),
        "ForegroundActive": on_accent,
        "ForegroundInactive": on_accent,
        "ForegroundLink": link,
        "ForegroundNegative": error,
        "ForegroundNeutral": neutral,
        "ForegroundNormal": on_accent,
        "ForegroundPositive": positive,
        "ForegroundVisited": visited,
    }

    sections["General"] = {
        "ColorScheme": "Flawed",
        "Name": "Flawed",
        "shadeSortColumn": "true",
    }
    sections["KDE"] = {"contrast": "4"}
    sections["WM"] = {
        "activeBackground": surface_high,
        "activeBlend": "252,252,252",
        "activeForeground": text,
        "inactiveBackground": surface,
        "inactiveBlend": "161,169,177",
        "inactiveForeground": subtext,
    }

    out: list[str] = []
    for name, values in sections.items():
        out.append(f"[{name}]")
        for key, value in values.items():
            out.append(f"{key}={value}")
        out.append("")
    return "\n".join(out)


def _apply_qt(colors: dict[str, str]) -> None:
    directory = _config_home() / "qtengine"
    if not directory.exists():
        return
    scheme = _qt_scheme(colors)
    for name in ("caelestia.colors", "flawed.colors"):
        _write_atomic(directory / name, scheme)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--json", default="-",
                        help="palette JSON path, 'env' for FLAWED_THEME_JSON, or - for stdin")
    parser.add_argument("--reload", action="store_true",
                        help="reload Hyprland so the generated scheme applies now")
    parser.add_argument("--clear", action="store_true",
                        help="remove the generated Hyprland scheme cache")
    args = parser.parse_args()

    if args.clear:
        path = _cache_home() / "Flawed-Shell" / "hypr-scheme.lua"
        removed = False
        try:
            if path.exists():
                path.unlink()
                removed = True
        except OSError as exc:
            print(f"apply-theme: could not remove {path}: {exc}", file=sys.stderr)
            return 1
        if removed and args.reload and shutil.which("hyprctl"):
            try:
                subprocess.run(["hyprctl", "reload", "config-only"],
                               check=False, capture_output=True, timeout=4)
            except Exception:  # noqa: BLE001
                pass
        return 0

    try:
        data = _load_palette(args.json)
    except Exception as exc:  # noqa: BLE001 - report and let the shell continue
        print(f"apply-theme: could not read palette: {exc}", file=sys.stderr)
        return 2

    colors = _colour_map(data)
    if not colors:
        print("apply-theme: palette contained no colours", file=sys.stderr)
        return 2

    failures: list[str] = []
    steps = (
        ("hypr", lambda: _write_atomic(_cache_home() / "Flawed-Shell" / "hypr-scheme.lua",
                                       _hypr_scheme(colors))),
        ("foot", lambda: _apply_foot(colors)),
        ("gtk", lambda: _apply_gtk(colors)),
        ("qt", lambda: _apply_qt(colors)),
    )
    for name, step in steps:
        try:
            step()
        except Exception as exc:  # noqa: BLE001
            failures.append(f"{name}: {exc}")

    if args.reload and shutil.which("hyprctl"):
        try:
            subprocess.run(["hyprctl", "reload", "config-only"],
                           check=False, capture_output=True, timeout=4)
        except Exception:  # noqa: BLE001 - Hyprland may not be running
            pass

    if failures:
        print("apply-theme: " + "; ".join(failures), file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
