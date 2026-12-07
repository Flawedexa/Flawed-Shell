#!/usr/bin/env python3
"""Behavioural tests for scripts/apply-theme.py.

Runs entirely inside a temporary HOME/XDG tree so it never touches the real
desktop. The tests focus on the safety contract: user files must survive a
theme apply, and ``--clear`` must put the originals back.
"""

from __future__ import annotations

import importlib.util
import json
import os
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

HERE = Path(__file__).resolve().parent
SPEC = importlib.util.spec_from_file_location("apply_theme", HERE / "apply-theme.py")
assert SPEC and SPEC.loader
apply_theme = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(apply_theme)

PALETTE = {
    "primary": "#ffcc88",
    "on_primary": "#332200",
    "background": "#101010",
    "on_background": "#eeeeee",
    "surface_container": "#202020",
    "surface_container_high": "#2a2a2a",
    "on_surface": "#eeeeee",
    "on_surface_variant": "#bbbbbb",
    "outline": "#777777",
    "surface_variant": "#444444",
    "secondary": "#88ccff",
    "on_secondary": "#001122",
    "secondary_container": "#223344",
    "on_secondary_container": "#ddeeff",
    "tertiary": "#cc88ff",
    "error": "#ff5555",
    "primary_fixed_dim": "#ddaa66",
}


class ThemeApplierTest(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = tempfile.TemporaryDirectory()
        root = Path(self.tmp.name)
        self.config = root / "config"
        self.cache = root / "cache"
        self.state = root / "state"
        self.home = root / "home"
        for path in (self.config, self.cache, self.state, self.home):
            path.mkdir()
        self.palette = root / "palette.json"
        self.palette.write_text(json.dumps(PALETTE), encoding="utf-8")
        self.env = patch.dict(os.environ, {
            "HOME": str(self.home),
            "XDG_CONFIG_HOME": str(self.config),
            "XDG_CACHE_HOME": str(self.cache),
            "XDG_STATE_HOME": str(self.state),
        })
        self.env.start()

    def tearDown(self) -> None:
        self.env.stop()
        self.tmp.cleanup()

    def run_applier(self, *args: str) -> int:
        argv = ["apply-theme.py"]
        if "--clear" not in args:
            argv += ["--json", str(self.palette)]
        argv += list(args)
        with patch.object(sys, "argv", argv):
            return apply_theme.main()

    # ── GTK ────────────────────────────────────────────────────────────
    def test_gtk_preserves_user_css_and_is_idempotent(self) -> None:
        gtk = self.config / "gtk-3.0"
        gtk.mkdir()
        css = gtk / "gtk.css"
        original = (
            "@define-color custom_bg #123456;\n"
            "\n"
            "@import \"thunar.css\";\n"
        )
        css.write_text(original, encoding="utf-8")

        self.assertEqual(self.run_applier(), 0)
        text = css.read_text(encoding="utf-8")
        self.assertIn("@define-color custom_bg #123456;", text)
        self.assertEqual(text.count(apply_theme._GTK_MARKER), 1)
        self.assertEqual(text.count(apply_theme._GTK_END), 1)
        self.assertIn("@define-color accent_color #ffcc88;", text)
        self.assertFalse((gtk / "flawed-colors.css").exists())

        # A second apply must not stack another block.
        self.assertEqual(self.run_applier(), 0)
        text = css.read_text(encoding="utf-8")
        self.assertEqual(text.count(apply_theme._GTK_MARKER), 1)
        self.assertEqual(text.count(apply_theme._GTK_END), 1)

        self.assertEqual(self.run_applier("--clear"), 0)
        text = css.read_text(encoding="utf-8")
        self.assertNotIn(apply_theme._GTK_MARKER, text)
        self.assertNotIn(apply_theme._GTK_END, text)
        self.assertIn("@define-color custom_bg #123456;", text)
        self.assertIn("@import \"thunar.css\";", text)
        self.assertFalse((gtk / "flawed-colors.css").exists())

    def test_gtk_migrates_the_old_whole_file_output(self) -> None:
        gtk = self.config / "gtk-3.0"
        gtk.mkdir()
        css = gtk / "gtk.css"
        old = "\n".join([
            "@define-color accent_color #112233;",
            "@define-color accent_fg_color #445566;",
            "@define-color accent_bg_color #112233;",
            "@define-color window_bg_color #101010;",
            "@define-color window_fg_color #eeeeee;",
            "@define-color headerbar_bg_color #202020;",
            "@define-color headerbar_fg_color #eeeeee;",
            "@define-color popover_bg_color #202020;",
            "@define-color popover_fg_color #eeeeee;",
            "@define-color view_bg_color #101010;",
            "@define-color view_fg_color #eeeeee;",
            "@define-color card_bg_color #202020;",
            "@define-color card_fg_color #eeeeee;",
            "@define-color sidebar_bg_color @window_bg_color;",
            "@define-color sidebar_fg_color @window_fg_color;",
            "@define-color sidebar_border_color @window_bg_color;",
            "@define-color sidebar_backdrop_color @window_bg_color;",
            "@define-color theme_selected_bg_color alpha(@accent_color, 0.15);",
            "@define-color theme_selected_fg_color @window_fg_color;",
            "",
            "@import \"thunar.css\";",
            "",
        ])
        css.write_text(old, encoding="utf-8")

        self.assertEqual(self.run_applier(), 0)
        text = css.read_text(encoding="utf-8")
        self.assertIn(apply_theme._GTK_MARKER, text)
        self.assertIn(apply_theme._GTK_END, text)
        self.assertIn(apply_theme._GTK_OLD_IMPORT, text)
        self.assertNotIn("#112233", text)
        self.assertIn("@define-color accent_color #ffcc88;", text)
        self.assertFalse((gtk / "flawed-colors.css").exists())

    def test_gtk_does_not_mistake_a_user_file_for_generated_output(self) -> None:
        gtk = self.config / "gtk-3.0"
        gtk.mkdir()
        css = gtk / "gtk.css"
        original = "\n".join([
            "@define-color accent_color #bfc1ff;",
            "@define-color accent_fg_color #282b60;",
            "@define-color accent_bg_color #bfc1ff;",
            "@define-color window_bg_color #131317;",
            "@define-color window_fg_color #e5e1e7;",
            "@define-color headerbar_bg_color #131317;",
            "@define-color headerbar_fg_color #e5e1e7;",
            "@define-color popover_bg_color #131317;",
            "@define-color popover_fg_color #e5e1e7;",
            "@define-color view_bg_color #131317;",
            "@define-color view_fg_color #e5e1e7;",
            "@define-color card_bg_color #131317;",
            "@define-color card_fg_color #e5e1e7;",
            "@define-color sidebar_bg_color @window_bg_color;",
            "@define-color sidebar_fg_color @window_fg_color;",
            "@define-color sidebar_border_color @window_bg_color;",
            "@define-color sidebar_backdrop_color @window_bg_color;",
            "@define-color theme_selected_bg_color alpha(@accent_color, 0.15);",
            "@define-color theme_selected_fg_color @primary;",
            "",
            "@import \"thunar.css\";",
            "",
        ])
        css.write_text(original, encoding="utf-8")

        self.assertEqual(self.run_applier(), 0)
        text = css.read_text(encoding="utf-8")
        self.assertIn("@define-color theme_selected_fg_color @primary;", text)
        self.assertIn("@define-color accent_color #bfc1ff;", text)
        # The managed block must come last so its defines win.
        self.assertGreater(text.index("@define-color accent_color #ffcc88;"),
                           text.index("@define-color accent_color #bfc1ff;"))
        self.assertIn(apply_theme._GTK_END, text)

    # ── foot ───────────────────────────────────────────────────────────
    def test_foot_restores_the_original_section(self) -> None:
        foot = self.config / "foot"
        foot.mkdir()
        ini = foot / "foot.ini"
        original = (
            "[main]\n"
            "font=Test Mono\n"
            "\n"
            "[colors-dark]\n"
            "alpha=0.5\n"
            "background=111111\n"
            "foreground=eeeeee\n"
            "\n"
            "[other]\n"
            "key=value\n"
        )
        ini.write_text(original, encoding="utf-8")

        self.assertEqual(self.run_applier(), 0)
        text = ini.read_text(encoding="utf-8")
        self.assertIn(apply_theme._FOOT_MARKER, text)
        self.assertIn("background=101010", text)
        self.assertIn("[other]\nkey=value", text)
        self.assertIn("alpha=0.5", text)

        self.assertEqual(self.run_applier("--clear"), 0)
        text = ini.read_text(encoding="utf-8")
        self.assertNotIn(apply_theme._FOOT_MARKER, text)
        self.assertIn("[colors-dark]\nalpha=0.5\nbackground=111111\nforeground=eeeeee", text)
        self.assertIn("[main]\nfont=Test Mono", text)
        self.assertIn("[other]\nkey=value", text)

    def test_foot_without_an_existing_section(self) -> None:
        foot = self.config / "foot"
        foot.mkdir()
        ini = foot / "foot.ini"
        ini.write_text("[main]\nfont=Test Mono\n", encoding="utf-8")

        self.assertEqual(self.run_applier(), 0)
        self.assertIn("[colors-dark]", ini.read_text(encoding="utf-8"))
        self.assertEqual(self.run_applier("--clear"), 0)
        text = ini.read_text(encoding="utf-8")
        self.assertNotIn("[colors-dark]", text)
        self.assertIn("[main]\nfont=Test Mono", text)

    # ── Qt ─────────────────────────────────────────────────────────────
    def test_qt_backs_up_and_restores(self) -> None:
        qt = self.config / "qtengine"
        qt.mkdir()
        flawed = qt / "flawed.colors"
        original = "[General]\nName=Original\n"
        flawed.write_text(original, encoding="utf-8")

        self.assertEqual(self.run_applier(), 0)
        self.assertNotEqual(flawed.read_text(encoding="utf-8"), original)
        self.assertTrue((qt / "caelestia.colors").exists())
        state = self.state / "flawed-shell" / "theme"
        self.assertTrue((state / "qt-flawed.colors").exists())
        self.assertTrue((state / "qt-caelestia.colors.absent").exists())

        self.assertEqual(self.run_applier("--clear"), 0)
        self.assertEqual(flawed.read_text(encoding="utf-8"), original)
        self.assertFalse((qt / "caelestia.colors").exists())

    # ── Hyprland cache ─────────────────────────────────────────────────
    def test_hypr_cache_is_removed_on_clear(self) -> None:
        self.assertEqual(self.run_applier(), 0)
        scheme = self.cache / "Flawed-Shell" / "hypr-scheme.lua"
        self.assertTrue(scheme.exists())
        self.assertIn("scheme = {", scheme.read_text(encoding="utf-8"))
        self.assertEqual(self.run_applier("--clear"), 0)
        self.assertFalse(scheme.exists())

    def test_clear_is_idempotent(self) -> None:
        self.assertEqual(self.run_applier("--clear"), 0)
        self.assertEqual(self.run_applier("--clear"), 0)


if __name__ == "__main__":
    unittest.main()
