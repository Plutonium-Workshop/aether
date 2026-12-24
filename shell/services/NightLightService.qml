pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../core"

// Optional night light through hyprsunset IPC (hyprctl hyprsunset ...).
// Unavailable when hyprsunset is not installed; no fake warmth is shown.
Singleton {
    id: root

    property bool available: false
    property bool checked: false
    property bool enabled: false
    readonly property int temperature: Config.system.nightLightTemperature
    property string unavailableReason: "Night light is unavailable."
    property string lastError: ""
    property bool busy: false

    readonly property string ensureScript: "if command -v hyprsunset >/dev/null 2>&1 && ! pgrep -x hyprsunset >/dev/null 2>&1; then nohup hyprsunset --identity >/dev/null 2>&1 & fi"

    function clearError() {
        root.lastError = "";
    }

    function setEnabled(value) {
        if (!root.available) {
            root.lastError = root.unavailableReason;
            return false;
        }
        if (root.busy) return false;
        root.clearError();
        if (value) {
            root.busy = true;
            root.pendingKind = "temperature";
            ensureProc.exec(["sh", "-c", root.ensureScript]);
        } else {
            root.busy = true;
            root.pendingKind = "identity";
            enableDelay.stop();
            applyProc.exec(["hyprctl", "hyprsunset", "identity"]);
        }
        return true;
    }

    function toggle() {
        root.setEnabled(!root.enabled);
    }

    function setTemperature(value) {
        var t = Math.round(Math.max(2500, Math.min(6500, Number(value) || 4000)));
        Config.update("system.nightLightTemperature", t);
        if (root.enabled) temperatureDebounce.restart();
    }

    function _applyTemperature() {
        if (!root.available || !root.enabled) return;
        root.pendingKind = "temperature";
        applyProc.exec(["hyprctl", "hyprsunset", "temperature", String(root.temperature)]);
    }

    property string pendingKind: ""

    Component.onCompleted: {
        probeTrigger.running = true;
    }

    Process {
        id: probeTrigger
        command: ["sh", "-c", "command -v hyprsunset >/dev/null 2>&1 && command -v hyprctl >/dev/null 2>&1"]
        onExited: (exitCode, exitStatus) => {
            root.checked = true;
            root.available = exitCode === 0;
            root.unavailableReason = exitCode === 0 ? "" : "hyprsunset is not installed or hyprctl is unavailable.";
        }
    }

    Process {
        id: ensureProc
        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0) {
                root.busy = false;
                root.enabled = false;
                root.lastError = "Could not start hyprsunset.";
                return;
            }
            enableDelay.restart();
        }
    }

    Timer {
        id: enableDelay
        interval: 250
        repeat: false
        onTriggered: {
            root.pendingKind = "temperature";
            applyProc.exec(["hyprctl", "hyprsunset", "temperature", String(root.temperature)]);
        }
    }

    Timer {
        id: temperatureDebounce
        interval: 80
        repeat: false
        onTriggered: root._applyTemperature()
    }

    Process {
        id: applyProc
        onExited: (exitCode, exitStatus) => {
            var kind = pendingKind;
            pendingKind = "";
            root.busy = false;
            if (kind === "identity") {
                if (exitCode === 0) {
                    root.enabled = false;
                    root.lastError = "";
                } else {
                    root.lastError = "Could not disable night light.";
                }
                return;
            }
            if (kind === "temperature") {
                if (exitCode === 0) {
                    root.enabled = true;
                    root.lastError = "";
                } else {
                    root.enabled = false;
                    root.lastError = "Could not apply the night-light temperature. Check that hyprsunset is running.";
                }
            }
        }
    }
}
