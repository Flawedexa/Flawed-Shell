#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

# qmlcachegen AOT-compiles each file to bytecode, which requires fully
# resolving every import and type — a thorough type-check with no Wayland
# display needed. It's part of qt6-declarative, a quickshell dependency, but
# isn't on PATH on most distros.
#
# Earlier attempt used `qs -p scripts/<probe>.qml` with a synthetic file that
# instantiated every exported component. That broke unpredictably: Quickshell
# derives its own project root from the entry file's directory, and probing
# from scripts/ (one level below files importing two levels up, e.g.
# modules/common/Pill.qml's `../../config`) made some otherwise-fine types
# fail to resolve. Per-file qmlcachegen with explicit -I roots has no such
# scoping and needs no component list to maintain.
# Prefer the Qt6 build of these tools: the probe's flags (--only-bytecode, -I,
# --import error) are Qt6-only, and a Qt5 binary on PATH (e.g. /usr/bin/
# qmlcachegen from qt5-declarative) would reject them and fail every file.
# Check the well-known Qt6 install paths first, then fall back to PATH.
find_qmlcachegen() {
    local candidate
    for candidate in \
        /usr/lib/qt6/qmlcachegen \
        /usr/lib64/qt6/qmlcachegen \
        /usr/lib/x86_64-linux-gnu/qt6/libexec/qmlcachegen \
        /usr/lib/qt6/libexec/qmlcachegen \
        /usr/local/lib/qt6/qmlcachegen
    do
        [ -x "$candidate" ] && { printf '%s\n' "$candidate"; return 0; }
    done
    command -v qmlcachegen 2>/dev/null && return 0
    return 1
}

# qmllint only gained --import in Qt6; a Qt5 binary (e.g. /usr/bin/qmllint
# from qt5-declarative) rejects the flag with "Unknown option 'import'". Accept
# a candidate only when it advertises the flag, so a Qt5 binary on PATH is
# skipped rather than failing every file.
_qmllint_supports_import() {
    "$1" --help 2>&1 | grep -q -- '--import'
}

find_qmllint() {
    local candidate
    for candidate in \
        /usr/lib/qt6/bin/qmllint \
        /usr/lib64/qt6/bin/qmllint \
        /usr/lib/x86_64-linux-gnu/qt6/bin/qmllint \
        /usr/lib/qt6/qmllint \
        /usr/local/lib/qt6/bin/qmllint
    do
        [ -x "$candidate" ] && _qmllint_supports_import "$candidate" && {
            printf '%s\n' "$candidate"
            return 0
        }
    done
    candidate="$(command -v qmllint 2>/dev/null || true)"
    [ -n "$candidate" ] && [ -x "$candidate" ] && _qmllint_supports_import "$candidate" && {
        printf '%s\n' "$candidate"
        return 0
    }
    return 1
}

# Shared with install.sh/check.sh/CI: same QML2_IMPORT_PATH/qtpaths6-aware root
# list, instead of a fourth hardcoded copy of just the distro fallback paths.
source "$ROOT/scripts/lib/qml-modules.sh"
find_qml_import_root() {
    local candidate
    for candidate in "${_flawed_qml_import_roots[@]}"; do
        [ -d "$candidate" ] && { printf '%s\n' "$candidate"; return 0; }
    done
    return 1
}

QMLCACHEGEN="$(find_qmlcachegen || true)"
if [ -z "$QMLCACHEGEN" ]; then
    echo "SKIP: qmlcachegen not found (part of qt6-declarative); headless QML type-check unavailable"
    exit 0
fi
QML_IMPORT_ROOT="$(find_qml_import_root || true)"
if [ -z "$QML_IMPORT_ROOT" ]; then
    echo "SKIP: Quickshell QML module directory not found; headless QML type-check unavailable"
    exit 0
fi

tmp="$(mktemp -d "${TMPDIR:-/tmp}/flawed-qmlcache.XXXXXX")"
seeded_theme=false
cleanup() {
    if $seeded_theme; then rm -f "$ROOT/config/MatugenTheme.qml"; fi
    rm -rf "$tmp"
}
trap cleanup EXIT INT TERM

if [ ! -f "$ROOT/config/MatugenTheme.qml" ]; then
    if [ ! -f "$ROOT/config/MatugenTheme.default.qml" ]; then
        echo "FAIL: config/MatugenTheme.default.qml is missing" >&2
        exit 1
    fi
    cp "$ROOT/config/MatugenTheme.default.qml" "$ROOT/config/MatugenTheme.qml"
    seeded_theme=true
fi

# Templates are not real modules: assets/matugen-theme.qml contains literal
# {{placeholder}} tokens, and config/*.default.qml is a seed that install.sh
# renames to MatugenTheme.qml. Linting them is guaranteed to fail, so keep them
# out of both probe passes.
probe_files() {
    find "$ROOT" -name "*.qml" -not -path "*/.git/*" \
        -not -path "$ROOT/assets/*" -not -name "*.default.qml"
}

had_failure=0
count=0
while IFS= read -r f; do
    count=$((count + 1))
    out="$tmp/$count.qmlc"
    if ! err="$("$QMLCACHEGEN" --only-bytecode -I "$ROOT" -I "$QML_IMPORT_ROOT" -o "$out" "$f" 2>&1)"; then
        printf 'FAIL: %s\n%s\n' "${f#"$ROOT"/}" "$err" >&2
        had_failure=1
    fi
done < <(probe_files)

# qmlcachegen --only-bytecode emits bytecode without erroring on a type left
# unresolved by a missing import (RectangularShadow with no `import
# QtQuick.Effects` still compiles). qmllint with the import category promoted to
# an error catches exactly that, and is otherwise silent on the tree. Optional
# like qmlcachegen: a missing qmllint downgrades to a note, not a failure.
#
# Some Quickshell builds (e.g. noctalia-qs) statically link their QML plugins
# into the `qs` binary and ship no .so beside each qmldir. qmlcachegen tolerates
# the unresolved plugin types, but qmllint cannot load them and fails every file
# importing a Quickshell service module. Skip the import check on such builds
# instead of reporting environment-specific false failures.
QMLLINT=""
if [ -d "$QML_IMPORT_ROOT/Quickshell" ] \
    && ! find "$QML_IMPORT_ROOT/Quickshell" -name '*.so' -print -quit | grep -q .; then
    echo "note: Quickshell QML plugins are statically linked; missing-import check skipped"
else
    QMLLINT="$(find_qmllint || true)"
    if [ -z "$QMLLINT" ]; then
        echo "note: a Qt6 qmllint with --import support was not found; missing-import check skipped"
    fi
fi

if [ -n "$QMLLINT" ]; then
    while IFS= read -r f; do
        if ! err="$("$QMLLINT" --import error -I "$ROOT" -I "$QML_IMPORT_ROOT" "$f" 2>&1)"; then
            printf 'FAIL: %s\n%s\n' "${f#"$ROOT"/}" "$err" >&2
            had_failure=1
        fi
    done < <(probe_files)
fi

if [ "$had_failure" -ne 0 ]; then
    echo "FAIL: headless QML type-check found broken imports/types" >&2
    exit 1
fi
echo "headless QML type-check passed ($count files)"
