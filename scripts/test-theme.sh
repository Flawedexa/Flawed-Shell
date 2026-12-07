#!/usr/bin/env bash
# Behavioural tests for the wallpaper theme applier. Runs in a temp HOME, so
# it is safe to run on a live desktop and in CI.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
exec python3 "$ROOT/scripts/test_apply_theme.py" "$@"
