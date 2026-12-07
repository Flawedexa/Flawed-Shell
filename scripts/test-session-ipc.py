#!/usr/bin/env python3
"""Live IPC assertions for session/OSD/notification state.

This talks to a running Flawed-Shell over its own IPC and checks that the
services agree with each other and with the compositor. It is deliberately
read-only by default so it is safe to run during lint: pass --toggle to also
flip the focused window through fullscreen and watch the OSD follow.

Skips (exit 0) when there is no running shell for this config, which is the
normal case in CI containers.
"""

from __future__ import annotations

import argparse
import json
import shutil
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def run(cmd: list[str], timeout: float = 5.0) -> subprocess.CompletedProcess:
    return subprocess.run(
        cmd,
        capture_output=True,
        text=True,
        timeout=timeout,
        cwd=str(ROOT),
    )


def ipc(*args: str, timeout: float = 5.0) -> subprocess.CompletedProcess:
    return run(["qs", "ipc", "-p", str(ROOT), *args], timeout=timeout)


def get_json(target: str, func: str) -> dict:
    proc = ipc("call", target, func)
    if proc.returncode != 0:
        raise RuntimeError(f"ipc call {target} {func} failed: {proc.stderr.strip()}")
    try:
        return json.loads(proc.stdout)
    except json.JSONDecodeError as exc:
        raise RuntimeError(f"ipc call {target} {func} returned non-JSON: {proc.stdout!r}") from exc


def active_fullscreen() -> bool | None:
    if not shutil.which("hyprctl"):
        return None
    proc = run(["hyprctl", "activewindow", "-j"])
    if proc.returncode != 0:
        return None
    try:
        return bool(json.loads(proc.stdout or "{}").get("fullscreen"))
    except json.JSONDecodeError:
        return None


def any_player_playing() -> bool | None:
    if not shutil.which("playerctl"):
        return None
    proc = run(["playerctl", "status"])
    if proc.returncode != 0:
        return None
    return proc.stdout.strip() == "Playing"


def wait_for(predicate, timeout: float = 1.5, interval: float = 0.1) -> bool:
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        if predicate():
            return True
        time.sleep(interval)
    return False


class Failures:
    def __init__(self) -> None:
        self.items: list[str] = []

    def check(self, condition: bool, message: str) -> None:
        if not condition:
            self.items.append(message)
            print(f"FAIL: {message}", file=sys.stderr)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--toggle",
        action="store_true",
        help="toggle the focused window through fullscreen and assert the OSD follows",
    )
    args = parser.parse_args()

    if not shutil.which("qs"):
        print("SKIP: qs not installed")
        return 0
    probe = ipc("call", "osd", "status")
    if probe.returncode != 0:
        print("SKIP: no running Flawed-Shell for this config")
        return 0

    failures = Failures()
    try:
        osd = get_json("osd", "status")
        notif = get_json("notif", "status")
    except RuntimeError as exc:
        print(f"FAIL: {exc}", file=sys.stderr)
        return 1

    # ── payload shape ──────────────────────────────────────────────────────
    for key in ("showing", "enabled", "island", "fullscreen", "menu",
                "mediaActive", "mediaPlaying", "entries"):
        failures.check(key in osd, f"osd status missing {key!r}")
    for key in ("dnd", "activeCount", "fullscreenSilenced", "silenceInFullscreen"):
        failures.check(key in notif, f"notif status missing {key!r}")
    for key in ("showing", "enabled", "island", "fullscreen", "menu",
                "mediaActive", "mediaPlaying"):
        if key in osd:
            failures.check(isinstance(osd[key], bool), f"osd.{key} is not a bool")
    failures.check(isinstance(osd.get("entries"), list), "osd.entries is not a list")

    # ── cross-service invariants ───────────────────────────────────────────
    failures.check(
        notif.get("fullscreenSilenced")
        == (bool(notif.get("silenceInFullscreen")) and bool(osd.get("fullscreen"))),
        "notif.fullscreenSilenced must equal silenceInFullscreen && osd.fullscreen",
    )

    compositor_fs = active_fullscreen()
    if compositor_fs is not None:
        failures.check(
            wait_for(lambda: bool(get_json("osd", "status").get("fullscreen")) == compositor_fs),
            f"osd.fullscreen does not match hyprctl (expected {compositor_fs})",
        )

    playing = any_player_playing()
    if playing:
        failures.check(
            wait_for(lambda: bool(get_json("osd", "status").get("mediaPlaying"))),
            "a player is Playing but osd.mediaPlaying stayed false",
        )

    # ── optional fullscreen transition ─────────────────────────────────────
    if args.toggle:
        before = active_fullscreen()
        if before is None:
            print("SKIP: no hyprctl active window to toggle")
        elif before:
            print("SKIP: active window is already fullscreen; not toggling")
        else:
            toggled = run(["hyprctl", "dispatch", "hl.dsp.window.fullscreen()"])
            if toggled.returncode != 0:
                print(f"SKIP: fullscreen dispatch failed: {toggled.stderr.strip()}")
            else:
                try:
                    failures.check(
                        wait_for(lambda: bool(get_json("osd", "status").get("fullscreen"))),
                        "osd.fullscreen did not turn on after a fullscreen toggle",
                    )
                finally:
                    # two toggles from 0 return to 0
                    if active_fullscreen():
                        run(["hyprctl", "dispatch", "hl.dsp.window.fullscreen()"])
                        wait_for(lambda: active_fullscreen() is False)

    if failures.items:
        print(f"FAIL: {len(failures.items)} session IPC assertion(s) failed", file=sys.stderr)
        return 1
    print("session IPC assertions passed")
    return 0


if __name__ == "__main__":
    sys.exit(main())
