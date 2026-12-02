pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// Session lock: one WlSessionLockSurface per screen, password auth via PAM,
// IPC triggers (qs ipc call lock lock/unlock) + automatic lock before suspend.
Scope {
    id: root

    readonly property alias lock: lock
    readonly property alias pam: pam

    WlSessionLock {
        id: lock

        LockSurface {
            lock: lock
            pam: pam
        }
    }

    LockPam {
        id: pam
        lock: lock
    }

    // IPC: `qs ipc call lock lock` / `qs ipc call lock unlock` / `qs ipc call lock isLocked`
    IpcHandler {
        target: "lock"

        function lock(): void { lock.locked = true }
        function unlock(): void { lock.locked = false }
        function isLocked(): bool { return lock.locked }
    }

    // PrepareForSleep: lock before the system suspends so the screen doesn't
    // sit unwrapped during resume.
    Process {
        id: sleepWatcher
        command: ["dbus-monitor", "--system",
            "type='signal',interface='org.freedesktop.login1.Manager',member='PrepareForSleep'"]
        stdout: SplitParser {
            onRead: line => {
                const t = line.trim()
                if (t === "boolean true" && !lock.locked)
                    lock.locked = true
            }
        }
        running: true
    }
}