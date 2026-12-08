//@ pragma UseQApplication
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import "modules/bar"
import "modules/osd"
import "modules/notifications"
import "modules/menu"
import "modules/calendar"
import "modules/traymenu"
import "modules/quickactions"
import "modules/lock"
import "services"
import "config"

ShellRoot {
    id: root

    property bool pickerActive: false
    property bool pickerWatcherReady: false

    readonly property ShellScreen activeOverlayScreen: Monitors.overlayScreen

    Connections {
        target: Quickshell
        function onReloadCompleted() { Quickshell.inhibitReloadPopup() }
    }

    // Quickshell lazy-loads singletons, reading a member instantiates them; a
    // bare type reference would not. These are startup diagnostics/alerts whose
    // watchers must arm even before the user opens a related panel.
    Component.onCompleted: {
        void SystemAlerts.armed
        void NotifWatch.armed
        void Screenshot.armed
        void WallpaperTheme.armed
        void WallpaperRotate.armed
        void HyprTheme.armed
        void Lyrics.armed
    }

    Lock {}

    Timer {
        interval: 250
        running: true
        repeat: false
        onTriggered: root.pickerWatcherReady = true
    }

    // Watch picker lock, state dir gets many unrelated writes, filter to just this file
    Process {
        id: pickerWatcher
        running: root.pickerWatcherReady && SystemTools.ready && SystemTools.hasInotifywait
        // The shell resolves XDG_STATE_HOME, then execs inotifywait so reloads
        // kill the watcher directly instead of orphaning a pipeline.
        command: ["bash", "-c",
            "state=\"${XDG_STATE_HOME:-$HOME/.local/state}\"; " +
            "mkdir -p \"$state\"; " +
            "lock=\"$state/wallpaper-picker.lock\"; " +
            "[ -f \"$lock\" ] && echo active || echo inactive; " +
            "exec inotifywait -m -q -e create,delete,moved_to,moved_from --format '%e|%f' \"$state\" 2>/dev/null"]
        stdout: SplitParser {
            onRead: line => {
                const s = line.trim()
                if (s === "active" || s === "inactive") {
                    root.pickerActive = (s === "active")
                    return
                }
                const parts = s.split("|")
                if (parts.length < 2 || parts[1] !== "wallpaper-picker.lock") return
                root.pickerActive = parts[0].indexOf("DELETE") < 0
                    && parts[0].indexOf("MOVED_FROM") < 0
            }
        }
        Component.onDestruction: running = false
    }

    Variants {
        model: Quickshell.screens
        delegate: Scope {
            id: _barScope
            required property ShellScreen modelData

            // Recreate the bar window when it changes edges: remapping a live
            // layer-shell surface's anchors leaves stale geometry on the old
            // edge, so the surface must be torn down and mapped fresh. First
            // map waits for settings so a saved bottom bar starts at the
            // bottom instead of flashing top-then-recreating.
            LazyLoader {
                id: _barLoader
                active: false
                readonly property bool barOn: ShellSettings.ready && Monitors.barEnabled(_barScope.modelData)
                readonly property string barPos: ShellSettings.barPosition
                onBarOnChanged: active = barOn
                Component.onCompleted: active = barOn
                onBarPosChanged: {
                    if (!active) return
                    active = false
                    Qt.callLater(() => _barLoader.active = _barLoader.barOn)
                }
                component: Bar { targetScreen: _barScope.modelData; pickerActive: root.pickerActive }
            }
        }
    }

    // Popup surfaces are relatively large object trees, even while their
    // PanelWindow is unmapped. Build them only when they have content to show,
    // and tear down unloadDelay after close so the exit animation finishes on
    // a live surface. Notification popups skip the delay: their model removes
    // the final entry only after the delegate exit animation has completed.
    component PopupLoader: Scope {
        id: _pl
        required property bool wantOpen
        required property Component surface
        property int unloadDelay: Math.max(80, Motion.ms(210) + 80)
        onWantOpenChanged: {
            if (wantOpen) { _plUnload.stop(); _plLoader.active = true }
            else _plUnload.restart()
        }
        LazyLoader {
            id: _plLoader
            active: false
            // wantOpen can already be true when the shell (re)loads; the
            // binding won't fire a change for the initial value.
            Component.onCompleted: if (_pl.wantOpen) active = true
            component: _pl.surface
        }
        Timer { id: _plUnload; interval: _pl.unloadDelay; onTriggered: _plLoader.active = false }
    }

    PopupLoader {
        wantOpen: OsdBarState.activeCount > 0
        unloadDelay: 50
        surface: Component { OsdWindow { targetScreen: root.activeOverlayScreen } }
    }

    LazyLoader {
        active: ShellSettings.notifPopupEnabled && Notifications.activeCount > 0
        component: NotificationPopups { targetScreen: root.activeOverlayScreen }
    }

    PopupLoader {
        wantOpen: MenuState.open
        unloadDelay: Math.max(80, Motion.ms(220) + 80)
        surface: Component { MenuWindow { targetScreen: MenuState.triggerScreen ?? root.activeOverlayScreen } }
    }

    PopupLoader {
        wantOpen: CalendarState.open
        surface: Component { CalendarPopup { targetScreen: CalendarState.triggerScreen ?? root.activeOverlayScreen } }
    }

    PopupLoader {
        wantOpen: TrayMenuState.open
        surface: Component { TrayMenuPopup { targetScreen: TrayMenuState.triggerScreen ?? root.activeOverlayScreen } }
    }

    PopupLoader {
        wantOpen: QuickActionsState.open
        surface: Component { QuickActionsPopup { targetScreen: QuickActionsState.triggerScreen ?? root.activeOverlayScreen } }
    }

    PopupLoader {
        wantOpen: MediaState.open
        surface: Component { MediaPopup { targetScreen: MediaState.triggerScreen ?? root.activeOverlayScreen } }
    }

    PopupLoader {
        wantOpen: WeatherState.open
        surface: Component { WeatherPopup { targetScreen: WeatherState.triggerScreen ?? root.activeOverlayScreen } }
    }

    // IPC: `qs ipc -p ~/.config/Flawed-Shell call weather toggle`
    IpcHandler {
        target: "weather"

        function toggle(): void {
            if (WeatherState.open) { WeatherState.close(); return }
            const screen = root.activeOverlayScreen
            WeatherState.toggleAt(screen ? screen.width / 2 : 960, screen ?? Monitors.primary)
        }
        function show(): void {
            if (WeatherState.open) return
            const screen = root.activeOverlayScreen
            WeatherState.toggleAt(screen ? screen.width / 2 : 960, screen ?? Monitors.primary)
        }
        function hide(): void { WeatherState.close() }
        function isOpen(): bool { return WeatherState.open }
        function status(): string {
            return JSON.stringify({
                ready: Weather.ready,
                failed: Weather.failed,
                city: Weather.city,
                temp: Weather.tempC,
                code: Weather.weatherCode,
                description: Weather.description,
                hours: Weather.hourlyForecast.length
            })
        }
    }

    Shortcut {
        sequence: "Ctrl+Space"
        context: Qt.ApplicationShortcut
        enabled: true
        onActivated: {
            const screen = root.activeOverlayScreen
            if (LauncherState.open) { LauncherState.close(); return }
            const bar = screen ? screen.width / 2 : 960
            LauncherState.toggleAt(bar, screen ?? Monitors.primary)
        }
    }

    PopupLoader {
        wantOpen: LauncherState.open
        surface: Component { LauncherPopup { targetScreen: LauncherState.triggerScreen ?? root.activeOverlayScreen } }
    }

    PopupLoader {
        wantOpen: ClipboardState.open
        surface: Component { ClipboardPopup { targetScreen: ClipboardState.triggerScreen ?? root.activeOverlayScreen } }
    }

    PopupLoader {
        wantOpen: CheatsheetState.open
        surface: Component { KeybindCheatsheet { targetScreen: CheatsheetState.triggerScreen ?? root.activeOverlayScreen } }
    }

    // IPC: `qs ipc -p ~/.config/Flawed-Shell call clipboard toggle`
    IpcHandler {
        target: "clipboard"

        function toggle(): void {
            if (ClipboardState.open) { ClipboardState.close(); return }
            const screen = root.activeOverlayScreen
            ClipboardState.toggleAt(screen ? screen.width / 2 : 960, screen ?? Monitors.primary)
        }
        function show(): void {
            if (ClipboardState.open) return
            const screen = root.activeOverlayScreen
            ClipboardState.toggleAt(screen ? screen.width / 2 : 960, screen ?? Monitors.primary)
        }
        function hide(): void { ClipboardState.close() }
        function isOpen(): bool { return ClipboardState.open }
    }

    // IPC: `qs ipc -p ~/.config/Flawed-Shell call launcher toggle`
    IpcHandler {
        target: "launcher"

        function toggle(): void {
            if (LauncherState.open) { LauncherState.close(); return }
            const screen = root.activeOverlayScreen
            LauncherState.toggleAt(screen ? screen.width / 2 : 960, screen ?? Monitors.primary)
        }
        function show(): void {
            if (LauncherState.open) return
            const screen = root.activeOverlayScreen
            LauncherState.toggleAt(screen ? screen.width / 2 : 960, screen ?? Monitors.primary)
        }
        function hide(): void { LauncherState.close() }
        function isOpen(): bool { return LauncherState.open }
    }

    // IPC: `qs ipc -p ~/.config/Flawed-Shell call cheatsheet toggle`
    IpcHandler {
        target: "cheatsheet"

        function toggle(): void {
            if (CheatsheetState.open) { CheatsheetState.close(); return }
            const screen = root.activeOverlayScreen
            CheatsheetState.toggleAt(screen ? screen.width / 2 : 960, screen ?? Monitors.primary)
        }
        function show(): void {
            if (CheatsheetState.open) return
            const screen = root.activeOverlayScreen
            CheatsheetState.toggleAt(screen ? screen.width / 2 : 960, screen ?? Monitors.primary)
        }
        function hide(): void { CheatsheetState.close() }
        function isOpen(): bool { return CheatsheetState.open }
    }

    PopupLoader {
        wantOpen: NotificationPopupState.open
        surface: Component { NotificationPopup { targetScreen: NotificationPopupState.triggerScreen ?? root.activeOverlayScreen } }
    }
}
