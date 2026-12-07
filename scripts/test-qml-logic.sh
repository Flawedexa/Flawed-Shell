#!/usr/bin/env bash
# Behavioral tests for pure QML/JS logic (OSD rules today). Runs headless with
# QtQuickTest; skips cleanly when the Qt6 test runner or QtTest module is not
# installed, so the same script works on a dev box and in a minimal container.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

find_qmltestrunner() {
    local candidate
    for candidate in \
        /usr/lib/qt6/bin/qmltestrunner \
        /usr/lib64/qt6/bin/qmltestrunner \
        /usr/lib/x86_64-linux-gnu/qt6/bin/qmltestrunner \
        /usr/lib/qt6/qmltestrunner \
        /usr/local/lib/qt6/bin/qmltestrunner
    do
        [ -x "$candidate" ] && { printf '%s\n' "$candidate"; return 0; }
    done
    candidate="$(command -v qmltestrunner 2>/dev/null || true)"
    if [ -n "$candidate" ] && [ -x "$candidate" ]; then
        printf '%s\n' "$candidate"
        return 0
    fi
    return 1
}

find_qml_root() {
    local candidate
    if command -v qtpaths6 >/dev/null 2>&1; then
        candidate="$(qtpaths6 --query QT_INSTALL_QML 2>/dev/null || true)"
        [ -n "$candidate" ] && [ -d "$candidate" ] && { printf '%s\n' "$candidate"; return 0; }
    fi
    for candidate in \
        /usr/lib/qt6/qml \
        /usr/lib64/qt6/qml \
        /usr/lib/x86_64-linux-gnu/qt6/qml \
        /usr/local/lib/qt6/qml
    do
        [ -d "$candidate" ] && { printf '%s\n' "$candidate"; return 0; }
    done
    return 1
}

RUNNER="$(find_qmltestrunner || true)"
if [ -z "$RUNNER" ]; then
    echo "SKIP: Qt6 qmltestrunner not found; QML logic tests unavailable"
    exit 0
fi
QML_ROOT="$(find_qml_root || true)"
if [ -z "$QML_ROOT" ] || [ ! -f "$QML_ROOT/QtTest/TestCase.qml" ]; then
    echo "SKIP: QtTest QML module not found; QML logic tests unavailable"
    exit 0
fi

tests_dir="$ROOT/scripts/tests"
if [ ! -d "$tests_dir" ]; then
    echo "SKIP: no scripts/tests directory"
    exit 0
fi

QT_QPA_PLATFORM=offscreen "$RUNNER" -input "$tests_dir" -import "$QML_ROOT"
