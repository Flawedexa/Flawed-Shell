#!/usr/bin/env python3
"""Apply a matugen palette to the desktop's non-shell surfaces.

Flawed-Shell generates a matugen JSON palette for the shell. This script
reuses that same payload to colour the rest of the session:

    ~/.cache/Flawed-Shell/hypr-scheme.lua   Hyprland scheme table
    ~/.config/foot/foot.ini                 [colors-dark] block
    ~/.config/gtk-3.0/gtk.css               marked @define-color block
    ~/.config/gtk-4.0/gtk.css
    ~/.config/qtengine/caelestia.colors     KDE/Qt colour scheme
    ~/.config/qtengine/flawed.colors

It is called by WallpaperTheme after a successful matugen run when the
"Theme apps" setting is on. ``--json -`` reads the palette from stdin.

The applier is deliberately conservative with files it does not own:

* GTK gets a marked block appended to ``gtk.css``. The user's own rules and
  imports stay untouched, and the block comes last so its defines win.
* foot's ``[colors-dark]`` section is replaced in place, but the original
  section is saved on the first run and put back by ``--clear``.
* Qt colour-scheme files are backed up on the first run and restored by
  ``--clear``. The backups live in ``$XDG_STATE_HOME/flawed-shell/theme``.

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

_GTK_MARKER = "/* Flawed-Shell wallpaper palette (managed) */"
_GTK_END = "/* End Flawed-Shell wallpaper palette */"
_GTK_IMPORT = '@import url("flawed-colors.css");'
_GTK_OLD_IMPORT = '@import "thunar.css";'
_GTK_DEFINES = (
    "accent_color",
    "accent_fg_color",
    "accent_bg_color",
    "window_bg_color",
    "window_fg_color",
    "headerbar_bg_color",
    "headerbar_fg_color",
    "popover_bg_color",
    "popover_fg_color",
    "view_bg_color",
    "view_fg_color",
    "card_bg_color",
    "card_fg_color",
    "sidebar_bg_color",
    "sidebar_fg_color",
    "sidebar_border_color",
    "sidebar_backdrop_color",
    "theme_selected_bg_color",
    "theme_selected_fg_color",
)

_FOOT_MARKER = "# Flawed-Shell wallpaper palette (managed)"
_FOOT_SECTION_RE = re.compile(r"^\[colors-dark\]\s*$.*?(?=^\[|\Z)", re.M | re.S)
_FOOT_MANAGED_RE = re.compile(
    r"^# Flawed-Shell wallpaper palette \(managed\)\s*\n?"
    r"\[colors-dark\]\s*$.*?(?=^\[|\Z)",
    re.M | re.S,
)

_QT_NAMES = ("caelestia.colors", "flawed.colors")


def _home() -> Path:
    return Path(os.environ.get("HOME", str(Path.home())))


def _config_home() -> Path:
    base = os.environ.get("XDG_CONFIG_HOME", "")
    return Path(base) if base else _home() / ".config"


def _cache_home() -> Path:
    base = os.environ.get("XDG_CACHE_HOME", "")
    return Path(base) if base else _home() / ".cache"


def _state_home() -> Path:
    base = os.environ.get("XDG_STATE_HOME", "")
    return Path(base) if base else _home() / ".local" / "state"


def _theme_state_dir() -> Path:
    return _state_home() / "flawed-shell" / "theme"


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
    if path.exists():
        try:
            shutil.copymode(path, tmp)
        except OSError:
            pass
    os.replace(tmp, path)


def _backup_path(name: str) -> Path:
    return _theme_state_dir() / name


def _backup_exists(name: str) -> bool:
    return _backup_path(name).exists() or _backup_path(name + ".absent").exists()


def _backup_once(path: Path, name: str) -> None:
    """Save the pre-theme file (or an 'absent' marker) exactly once."""
    if _backup_exists(name):
        return
    _theme_state_dir().mkdir(parents=True, exist_ok=True)
    if path.exists():
        shutil.copy2(path, _backup_path(name))
    else:
        _backup_path(name + ".absent").touch()


def _restore_backup(path: Path, name: str) -> bool:
    """Put the original file back and clear its backup. Returns True if changed."""
    backup = _backup_path(name)
    absent = _backup_path(name + ".absent")
    restored = False
    try:
        if absent.exists():
            if path.exists():
                path.unlink()
                restored = True
            absent.unlink()
        elif backup.exists():
            path.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(backup, path)
            backup.unlink()
            restored = True
    except OSError as exc:
        print(f"apply-theme: could not restore {path}: {exc}", file=sys.stderr)
    return restored


def _remove_backup(name: str) -> None:
    for suffix in ("", ".absent"):
        try:
            _backup_path(name + suffix).unlink()
        except FileNotFoundError:
            pass
        except OSError as exc:
            print(f"apply-theme: could not remove backup {name}: {exc}", file=sys.stderr)


def _read_backup(name: str) -> str:
    path = _backup_path(name)
    try:
        return path.read_text(encoding="utf-8")
    except OSError:
        return ""


def _drop_empty_state_dir() -> None:
    directory = _theme_state_dir()
    try:
        directory.rmdir()
    except OSError:
        pass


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

    if not _backup_exists("foot-colors-dark.orig"):
        match = _FOOT_SECTION_RE.search(text)
        section = match.group(0) if match else ""
        _theme_state_dir().mkdir(parents=True, exist_ok=True)
        if section.strip():
            _backup_path("foot-colors-dark.orig").write_text(section, encoding="utf-8")
        else:
            _backup_path("foot-colors-dark.orig.absent").touch()

    alpha = "0.78"
    m = re.search(r"^\[colors-dark\]\s*$.*?^alpha=([0-9.]+)\s*$", text, re.M | re.S)
    if m:
        alpha = m.group(1)
    block = _FOOT_MARKER + "\n" + _foot_block(colors, alpha)

    if _FOOT_MANAGED_RE.search(text):
        text = _FOOT_MANAGED_RE.sub(block + "\n", text, count=1)
    elif _FOOT_SECTION_RE.search(text):
        text = _FOOT_SECTION_RE.sub(block + "\n", text, count=1)
    else:
        text = text.rstrip() + "\n\n" + block + "\n"
    _write_atomic(path, text)


def _clear_foot() -> bool:
    path = _config_home() / "foot" / "foot.ini"
    changed = False
    if path.exists():
        text = path.read_text(encoding="utf-8")
        match = _FOOT_MANAGED_RE.search(text)
        if match:
            original = _read_backup("foot-colors-dark.orig")
            replacement = original if original.strip() else ""
            text = text[:match.start()] + replacement + text[match.end():]
            text = re.sub(r"\n{3,}", "\n\n", text)
            _write_atomic(path, text)
            changed = True
    _remove_backup("foot-colors-dark.orig")
    return changed


def _gtk_block(colors: dict[str, str]) -> str:
    def c(role: str) -> str:
        return _pick(colors, role)

    return "\n".join([
        _GTK_MARKER,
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
        _GTK_END,
        "",
    ])


def _looks_like_old_gtk(text: str) -> bool:
    """Recognise the whole-file GTK css written by the previous applier.

    Only migrate the exact template: every non-empty line is one of our known
    defines or the thunar import, in order, and the alias values match the old
    template. A user's own gtk.css (for example one that uses ``@primary``)
    fails this check and is preserved untouched.
    """
    lines = [line.strip() for line in text.splitlines() if line.strip()]
    if len(lines) != len(_GTK_DEFINES) + 1:
        return False
    if lines[-1] != _GTK_OLD_IMPORT:
        return False
    for index, name in enumerate(_GTK_DEFINES):
        prefix = f"@define-color {name} "
        if not lines[index].startswith(prefix):
            return False
    aliases = {
        "sidebar_bg_color": "@window_bg_color;",
        "sidebar_fg_color": "@window_fg_color;",
        "sidebar_border_color": "@window_bg_color;",
        "sidebar_backdrop_color": "@window_bg_color;",
        "theme_selected_bg_color": "alpha(@accent_color, 0.15);",
        "theme_selected_fg_color": "@window_fg_color;",
    }
    for index, name in enumerate(_GTK_DEFINES):
        if name in aliases and lines[index] != f"@define-color {name} {aliases[name]}":
            return False
    return True


def _strip_gtk_block(text: str) -> str:
    pattern = re.compile(
        rf"^{re.escape(_GTK_MARKER)}\s*$.*?^{re.escape(_GTK_END)}\s*$\n?",
        re.M | re.S,
    )
    text = pattern.sub("", text, count=1)
    # Clean up the interim import-based form too.
    import_pattern = re.compile(
        rf"^{re.escape(_GTK_MARKER)}\s*\n{re.escape(_GTK_IMPORT)}\s*\n?",
        re.M,
    )
    return import_pattern.sub("", text, count=1)


def _apply_gtk(colors: dict[str, str]) -> None:
    block = _gtk_block(colors)
    for version in ("gtk-3.0", "gtk-4.0"):
        directory = _config_home() / version
        if not directory.exists():
            continue
        path = directory / "gtk.css"
        text = path.read_text(encoding="utf-8") if path.exists() else ""
        if _looks_like_old_gtk(text):
            # The old applier owned the whole file; keep its thunar import.
            text = _GTK_OLD_IMPORT + "\n"
        text = _strip_gtk_block(text).rstrip()
        text = (text + "\n\n" if text else "") + block
        if not text.endswith("\n"):
            text += "\n"
        _write_atomic(path, text)
        generated = directory / "flawed-colors.css"
        try:
            if generated.exists():
                generated.unlink()
        except OSError as exc:
            print(f"apply-theme: could not remove {generated}: {exc}", file=sys.stderr)


def _clear_gtk() -> bool:
    changed = False
    for version in ("gtk-3.0", "gtk-4.0"):
        directory = _config_home() / version
        generated = directory / "flawed-colors.css"
        try:
            if generated.exists():
                generated.unlink()
                changed = True
        except OSError as exc:
            print(f"apply-theme: could not remove {generated}: {exc}", file=sys.stderr)
        path = directory / "gtk.css"
        if path.exists():
            text = path.read_text(encoding="utf-8")
            updated = _strip_gtk_block(text).rstrip()
            updated = updated + "\n" if updated else ""
            if updated != text:
                _write_atomic(path, updated)
                changed = True
    return changed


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
    for name in _QT_NAMES:
        path = directory / name
        _backup_once(path, "qt-" + name)
        _write_atomic(path, scheme)


def _clear_qt() -> bool:
    directory = _config_home() / "qtengine"
    if not directory.exists():
        return False
    changed = False
    for name in _QT_NAMES:
        path = directory / name
        if _restore_backup(path, "qt-" + name):
            changed = True
    return changed


def _reload_hyprland() -> None:
    if shutil.which("hyprctl"):
        try:
            subprocess.run(["hyprctl", "reload", "config-only"],
                           check=False, capture_output=True, timeout=4)
        except Exception:  # noqa: BLE001 - Hyprland may not be running
            pass


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--json", default="-",
                        help="palette JSON path, 'env' for FLAWED_THEME_JSON, or - for stdin")
    parser.add_argument("--reload", action="store_true",
                        help="reload Hyprland so the generated scheme applies now")
    parser.add_argument("--clear", action="store_true",
                        help="remove generated theme files and restore the originals")
    args = parser.parse_args()

    if args.clear:
        removed = False
        scheme = _cache_home() / "Flawed-Shell" / "hypr-scheme.lua"
        try:
            if scheme.exists():
                scheme.unlink()
                removed = True
        except OSError as exc:
            print(f"apply-theme: could not remove {scheme}: {exc}", file=sys.stderr)
            return 1
        changed = _clear_gtk()
        changed = _clear_foot() or changed
        changed = _clear_qt() or changed
        _drop_empty_state_dir()
        if args.reload and (removed or changed):
            _reload_hyprland()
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
        _reload_hyprland()

    if failures:
        print("apply-theme: " + "; ".join(failures), file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
