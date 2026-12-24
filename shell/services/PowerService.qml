pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import "../core"

// UPower battery + power profiles and real session/system power actions.
// Logout is enabled only when a UWSM-managed session is verified.
Singleton {
    id: root

    function toList(model) {
        if (!model) return [];
        if (model.values !== undefined) return model.values;
        if (Array.isArray(model)) return model;
        return [];
    }

    readonly property string home: Config.home
    readonly property string lockHelper: Config.home + "/.local/bin/aether-lock-request"

    // Battery (read-only on the lock screen through its own adapter; this
    // service is used by the bar, control center, settings and power panel).
    readonly property var devices: root.toList(UPower.devices)
    readonly property var battery: {
        var disp = UPower.displayDevice;
        if (disp && disp.isLaptopBattery) return disp;
        var list = root.devices;
        for (var i = 0; i < list.length; i++) {
            var d = list[i];
            if (d && d.isLaptopBattery && d.ready) return d;
        }
        return null;
    }
    readonly property bool hasBattery: battery !== null
    readonly property bool batteryReady: hasBattery && !!battery.ready

    function batteryStateText(device) {
        if (!device) return "";
        var raw = "";
        try {
            raw = String(UPowerDeviceState.toString(device.state));
        } catch (e) {
            raw = "";
        }
        return raw;
    }

    readonly property string stateText: batteryStateText(battery)
    readonly property bool charging: !!battery && (battery.state === UPowerDeviceState.Charging || battery.state === UPowerDeviceState.PendingCharge)
    readonly property bool discharging: !!battery && (battery.state === UPowerDeviceState.Discharging || battery.state === UPowerDeviceState.PendingDischarge || battery.state === UPowerDeviceState.Empty)
    readonly property int percentage: {
        if (!root.battery) return -1;
        var v = Number(root.battery.percentage);
        return isFinite(v) ? Math.max(0, Math.min(100, Math.round(v))) : -1;
    }
    readonly property string iconName: {
        if (!root.hasBattery) return "";
        return Format.batteryIcon(root.percentage, root.charging);
    }
    readonly property string lockBatteryLine: root.hasBattery ? Format.lockBatteryLine(root.percentage, root.stateText) : ""
    readonly property string timeRemaining: {
        if (!root.battery) return "";
        if (root.charging && root.battery.timeToFull > 0) return Format.minutes(root.battery.timeToFull);
        if (root.discharging && root.battery.timeToEmpty > 0) return Format.minutes(root.battery.timeToEmpty);
        return "";
    }
    readonly property string batteryLabel: {
        if (!root.hasBattery || root.percentage < 0) return "";
        var label = root.percentage + "%";
        var state = Format.batteryStateLabel(root.stateText);
        if (state.length > 0) label += " · " + state;
        if (root.timeRemaining.length > 0) label += " · " + root.timeRemaining;
        return label;
    }

    // Power profiles (power-profiles-daemon). Hidden when unavailable.
    readonly property bool profilesAvailable: {
        var p = PowerProfiles.profile;
        if (p === undefined || p === null) return false;
        try {
            var s = String(PowerProfile.toString(p));
            return s.length > 0 && s !== "undefined";
        } catch (e) {
            return false;
        }
    }
    readonly property string profileKey: {
        if (!root.profilesAvailable) return "";
        var p = PowerProfiles.profile;
        if (p === PowerProfile.PowerSaver) return "saver";
        if (p === PowerProfile.Performance) return "performance";
        return "balanced";
    }
    readonly property string profileLabel: {
        if (root.profileKey === "saver") return "Power saver";
        if (root.profileKey === "performance") return "Performance";
        if (root.profileKey === "balanced") return "Balanced";
        return "";
    }
    readonly property bool performanceAvailable: root.profilesAvailable && !!PowerProfiles.hasPerformanceProfile

    function setProfile(key) {
        if (!root.profilesAvailable) return false;
        if (key === "performance" && !root.performanceAvailable) {
            root.lastError = "The performance profile is not available on this system.";
            return false;
        }
        try {
            if (key === "saver") PowerProfiles.profile = PowerProfile.PowerSaver;
            else if (key === "performance") PowerProfiles.profile = PowerProfile.Performance;
            else PowerProfiles.profile = PowerProfile.Balanced;
            root.lastError = "";
            return true;
        } catch (e) {
            root.lastError = "Could not change the power profile.";
            return false;
        }
    }

    // Session capabilities
    property bool uwsmManaged: false
    property bool _uwsmChecked: false
    property int _uwsmExit: -1
    property bool _uwsmStreamDone: false
    property bool _uwsmSettled: true
    property string _uwsmText: ""
    readonly property bool logoutAvailable: uwsmManaged
    readonly property string logoutUnavailableReason: "Log out requires a UWSM-managed session (uwsm stop is unavailable here)."

    property bool busy: false
    property string pendingAction: ""
    property string lastError: ""
    property int _warnBucket: 0

    function clearError() {
        root.lastError = "";
    }

    function _errorFor(action, code) {
        if (action === "lock") return "Could not lock the screen. Check the lock helper and the Aether locker service.";
        if (action === "logout") return "Could not log out (uwsm stop exited with code " + code + ").";
        if (action === "suspend") return "Could not suspend. Check systemd-logind and your session permissions.";
        if (action === "reboot") return "Could not restart the system.";
        if (action === "poweroff") return "Could not shut down the system.";
        return "The action failed (exit code " + code + ").";
    }

    function _run(action, command) {
        if (root.busy) return false;
        root.pendingAction = action;
        root.busy = true;
        root.lastError = "";
        actionProcess.exec(command);
        return true;
    }

    // Run the clipboard wipe to completion before the session-ending command so
    // history is gone before logout, restart or shut down actually begins.
    function _runEnd(action, bin, args) {
        if (!Config.system.clipboardClearOnLogout) {
            return root._run(action, [bin].concat(args));
        }
        var wipeThenExec = "if command -v cliphist >/dev/null 2>&1; then cliphist wipe >/dev/null 2>&1 || true; fi; exec \"$@\"";
        return root._run(action, ["sh", "-c", wipeThenExec, "aether-end", bin].concat(args));
    }

    function lock() {
        return root._run("lock", ["sh", "-c", "exec \"$1\"", "aether-lock", root.lockHelper]);
    }

    function logout() {
        if (!root.uwsmManaged) {
            root.lastError = root.logoutUnavailableReason;
            return false;
        }
        return root._runEnd("logout", "uwsm", ["stop"]);
    }

    function suspend() {
        return root._run("suspend", ["systemctl", "suspend"]);
    }

    function reboot() {
        return root._runEnd("reboot", "systemctl", ["reboot"]);
    }

    function poweroff() {
        return root._runEnd("poweroff", "systemctl", ["poweroff"]);
    }

    onPercentageChanged: {
        if (!root.hasBattery || !root.batteryReady) return;
        if (root.charging || (root.battery && root.battery.state === UPowerDeviceState.FullyCharged) || root.percentage > 15) {
            root._warnBucket = 0;
            return;
        }
        if (root.percentage <= 10 && root.percentage > 5 && root._warnBucket < 1) {
            root._warnBucket = 1;
            OsdService.showBattery(root.percentage, false);
        } else if (root.percentage <= 5 && root.percentage >= 0 && root._warnBucket < 2) {
            root._warnBucket = 2;
            OsdService.showBattery(root.percentage, false);
        }
    }

    Component.onCompleted: {
        var envMarker = Quickshell.env("UWSM_UNIT_RUNG") || Quickshell.env("UWSM_WAIT_VARNAMES");
        if (envMarker && envMarker.length > 0) {
            root.uwsmManaged = true;
            root._uwsmChecked = true;
        } else {
            uwsmProbe.running = true;
        }
    }

    Process {
        id: actionProcess
        onExited: (exitCode, exitStatus) => {
            var action = root.pendingAction;
            root.busy = false;
            root.pendingAction = "";
            if (exitCode !== 0) root.lastError = root._errorFor(action, exitCode);
        }
    }

    function _settleUwsmProbe() {
        if (root._uwsmSettled || root._uwsmExit < 0 || !root._uwsmStreamDone) return;
        root._uwsmSettled = true;
        root._uwsmChecked = true;
        if (root._uwsmExit === 0 && root._uwsmText.trim() === "active") root.uwsmManaged = true;
        else if (Quickshell.env("UWSM_UNIT_RUNG") || Quickshell.env("UWSM_WAIT_VARNAMES")) root.uwsmManaged = true;
    }

    Process {
        id: uwsmProbe
        command: ["systemctl", "--user", "is-active", "wayland-wm@hyprland.desktop.service"]
        stdout: StdioCollector {
            id: uwsmProbeOut
            onStreamFinished: {
                root._uwsmText = uwsmProbeOut.text;
                root._uwsmStreamDone = true;
                root._settleUwsmProbe();
            }
        }
        onExited: (exitCode, exitStatus) => {
            root._uwsmExit = exitCode;
            root._settleUwsmProbe();
        }
    }
}
