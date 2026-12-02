pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Pam

// PAM password auth for the lock screen. Key events are forwarded from the
// lock surface; a buffer accumulates input until Enter triggers PamContext.
Scope {
    id: root

    enum AuthState {
        None,
        Error,
        MaxTries,
        Failed
    }

    required property WlSessionLock lock

    readonly property alias passwd: passwd
    readonly property bool active: passwd.active
    readonly property bool canAttempt: root.state !== LockPam.AuthState.MaxTries

    property int state: LockPam.AuthState.None
    property string buffer: ""
    property string message: ""
    property string lockMessage: ""

    readonly property bool unlocking: false

    signal unlock   // surfaces play their exit animation, then call lock.unlock()
    signal flashMsg

    function handleKey(event: KeyEvent): void {
        if (passwd.active) return
        if (root.state === LockPam.AuthState.MaxTries) return

        if (event.key === Qt.Key_Enter || event.key === Qt.Key_Return) {
            passwd.start()
        } else if (event.key === Qt.Key_Backspace) {
            if (event.modifiers & Qt.ControlModifier) buffer = ""
            else buffer = buffer.slice(0, -1)
        } else if (/^[^\x00-\x1F\x7F-\x9F]+$/.test(event.text)) {
            buffer += event.text
        }
    }

    function clearTransientState(): void {
        if (root.state !== LockPam.AuthState.MaxTries) root.state = LockPam.AuthState.None
    }

    PamContext {
        id: passwd

        config: "passwd"

        onMessageChanged: {
            if (message.startsWith("The account is locked"))
                root.lockMessage = message
            else if (root.lockMessage && message.endsWith(" left to unlock)"))
                root.lockMessage += "\n" + message
        }

        onResponseRequiredChanged: {
            if (!responseRequired) return
            respond(root.buffer)
            root.buffer = ""
        }

        onCompleted: res => {
            if (res === PamResult.Success) {
                root.buffer = ""
                root.unlock()
                return
            }

            root.clearTransientState()

            if (res === PamResult.Error)
                root.state = LockPam.AuthState.Error
            else if (res === PamResult.MaxTries)
                root.state = LockPam.AuthState.MaxTries
            else if (res === PamResult.Failed)
                root.state = LockPam.AuthState.Failed

            root.message = passwd.message || "Incorrect password"
            root.flashMsg()
            _stateReset.restart()
        }
    }

    Timer {
        id: _stateReset
        interval: 4000
        onTriggered: {
            root.clearTransientState()
            root.message = ""
        }
    }

    Connections {
        target: root.lock
        function onSecureChanged() {
            if (root.lock.secure) {
                root.buffer = ""
                root.state = LockPam.AuthState.None
                root.lockMessage = ""
                root.message = ""
            }
        }
    }
}