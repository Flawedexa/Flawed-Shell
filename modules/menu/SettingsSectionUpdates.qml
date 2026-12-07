pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "../../config"
import "../../services"

// SYSTEM · Updates
// Split out of SettingsPage; `page` is the SettingsPage root and supplies
// _shownSection. Keeping each section in its own file stops the settings
// page from growing into one 2k-line component.
Column {
    id: root
    property var page
    width: parent.width
    spacing: 0
    visible: !!page && page._shownSection === "updates"

    Loader {
        width: parent.width
        active: page._shownSection === "updates"
        height: item ? item.implicitHeight : 0
        sourceComponent: Component {
            Column {
                width: parent.width

                SettingsCard {
                    UpdateStatusCard {
                        flat: true
                        glyph: ShellUpdate.checking || ShellUpdate.applying ? "󰓦"
                            : ShellUpdate.lastCheckError.length > 0 || ShellUpdate.lastApplyError.length > 0 ? "󰀦"
                            : ShellUpdate.pending ? "󰚰" : "󰄬"
                        title: "Flawed Shell"
                        status: ShellUpdate.statusText
                        meta: ShellUpdate.currentVersion.length > 0 ? "#" + ShellUpdate.currentVersion : ""
                        detail: ShellUpdate.lastApplyError.length > 0 ? ShellUpdate.lastApplyError
                            : ShellUpdate.lastCheckError.length > 0 ? ShellUpdate.lastCheckError
                            : ShellUpdate.pending ? ShellUpdate.summary : ""
                        detailError: ShellUpdate.lastApplyError.length > 0 || ShellUpdate.lastCheckError.length > 0
                        statusColor: ShellUpdate.lastCheckError.length > 0 || ShellUpdate.lastApplyError.length > 0
                            ? Theme.warning : ShellUpdate.checking || ShellUpdate.applying || ShellUpdate.pending
                                ? Theme.accent : Theme.success
                        busy: ShellUpdate.checking || ShellUpdate.applying

                        primaryLabel: ShellUpdate.applying ? "Installing…"
                            : ShellUpdate.checking ? "Checking…"
                            : ShellUpdate.pending ? "Install" : "Check"
                        primaryGlyph: ShellUpdate.pending ? "󰅢" : "󰓦"
                        primaryEnabled: !ShellUpdate.checking && !ShellUpdate.applying
                        primaryEmphasis: ShellUpdate.pending
                        onPrimaryTriggered: {
                            if (ShellUpdate.pending) ShellUpdate.apply()
                            else ShellUpdate.check()
                        }

                        secondaryShown: ShellUpdate.pending && !ShellUpdate.applying
                        secondaryGlyph: "󰑐"
                        secondaryEnabled: !ShellUpdate.checking && !ShellUpdate.applying
                        onSecondaryTriggered: ShellUpdate.check()
                    }

                    UpdateStatusCard {
                        flat: true
                        glyph: Updates.isChecking ? "󰓦" : Updates.lastFailed ? "󰀦" : Updates.icon
                        title: "System packages"
                        status: Updates.statusText
                        meta: Updates.managerLabel
                        detail: Updates.lastFailed ? Updates.lastError : ""
                        detailError: Updates.lastFailed
                        statusColor: Updates.lastFailed ? Theme.warning
                            : Updates.isChecking ? Theme.accent
                            : Updates.ready && Updates.count === 0 ? Theme.success
                            : Updates.count > 0 ? Theme.accent : Theme.subtext
                        busy: Updates.isChecking

                        primaryLabel: !SystemTools.ready ? "Detecting…"
                            : !Updates.supported ? "Unavailable"
                            : !ShellSettings.updatesWidget ? "Off"
                            : Updates.isChecking ? "Checking…" : "Check"
                        primaryGlyph: "󰓦"
                        primaryEnabled: SystemTools.ready && Updates.supported && ShellSettings.updatesWidget && !Updates.isChecking
                        onPrimaryTriggered: Updates.refresh()
                    }
                    ToggleRow {
                        glyph: "󰚰"; label: "Track package updates"
                        description: "Counts pending packages and shows a badge in the bar"
                        checked: ShellSettings.updatesWidget
                        onToggled: ShellSettings.updatesWidget = !ShellSettings.updatesWidget
                        available: !SystemTools.ready || Updates.supported
                        dependsNote: "No package manager"
                    }
                }

                SectionLabel { label: "AUTOMATIC CHECKS" }
                SettingsCard {
                    ToggleRow {
                        glyph: "󰥔"; label: "Daily Flawed update check"
                        checked: ShellUpdate.timerEnabled
                        enabled: !ShellUpdate.timerBusy
                        available: ShellUpdate.timerSupported
                        dependsNote: ShellUpdate.timerBusy ? "Working" : (!SystemTools.ready ? "Checking" : "No systemd")
                        onToggled: ShellUpdate.setTimerEnabled(!ShellUpdate.timerEnabled)
                    }
                    HintText { text: "Checks only update the badge — nothing installs without your confirmation." }
                }
            }
        }
    }
}
