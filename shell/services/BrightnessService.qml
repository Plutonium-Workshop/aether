pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../core"

// Internal backlight via brightnessctl. Read on demand (panel open, after set),
// never polled. External DDC/CI is deliberately out of scope.
Singleton {
    id: root

    property bool available: false
    property bool checking: true
    property string unavailableReason: "Checking for a backlight…"
    property string device: ""
    property int percent: 0
    property string lastError: ""
    property bool _probing: false
    property bool _probeSettled: true
    property int _probeExit: -1
    property bool _probeTextReady: false
    property string _probeText: ""

    readonly property string probeScript: "command -v brightnessctl >/dev/null 2>&1 || exit 127; brightnessctl -m 2>/dev/null"

    function _parse(text) {
        var lines = String(text || "").split(/\r?\n/);
        for (var i = 0; i < lines.length; i++) {
            var line = lines[i];
            if (!line) continue;
            var parts = line.split(",");
            if (parts.length < 4) continue;
            if (parts[1] !== "backlight") continue;
            var pct = parseInt(String(parts[3]).replace("%", ""), 10);
            if (!isFinite(pct)) continue;
            return { device: parts[0], percent: Math.max(0, Math.min(100, pct)) };
        }
        return null;
    }

    function refresh() {
        if (root._probing) return;
        root._probing = true;
        root._probeSettled = false;
        root._probeExit = -1;
        root._probeTextReady = false;
        root._probeText = "";
        probe.exec(["sh", "-c", root.probeScript]);
    }

    // Process exit and stream end have no guaranteed order: wait for both.
    function _settleProbe() {
        if (root._probeSettled || root._probeExit < 0 || !root._probeTextReady) return;
        root._probeSettled = true;
        root._probing = false;
        root.checking = false;
        var exitCode = root._probeExit;
        if (exitCode === 127) {
            root.available = false;
            root.unavailableReason = "brightnessctl is not installed.";
            return;
        }
        if (exitCode !== 0) {
            root.available = false;
            root.unavailableReason = "No controllable internal backlight was found.";
            return;
        }
        var parsed = root._parse(root._probeText);
        if (!parsed) {
            root.available = false;
            root.unavailableReason = "No controllable internal backlight was found.";
            return;
        }
        root.device = parsed.device;
        root.percent = parsed.percent;
        root.available = true;
        root.unavailableReason = "";
    }

    function setPercent(value) {
        if (!root.available) return;
        var p = Math.round(Math.max(0, Math.min(100, Number(value) || 0)));
        root.percent = p;
        OsdService.showBrightness(p);
        applyDebounce.restart();
    }

    function step(delta) {
        if (!root.available) return;
        root.setPercent(root.percent + delta);
    }

    function _apply() {
        if (!root.available || root.device.length === 0) return;
        root.lastError = "";
        setter.exec(["brightnessctl", "-q", "-d", root.device, "set", root.percent + "%"]);
    }

    Component.onCompleted: root.refresh()

    Process {
        id: probe
        stdout: StdioCollector {
            id: probeOut
            onStreamFinished: {
                root._probeText = probeOut.text;
                root._probeTextReady = true;
                root._settleProbe();
            }
        }
        onExited: (exitCode, exitStatus) => {
            root._probeExit = exitCode;
            root._settleProbe();
        }
    }

    Process {
        id: setter
        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0) {
                root.lastError = "Could not change brightness. Check brightnessctl permissions and the device.";
            }
        }
    }

    Timer {
        id: applyDebounce
        interval: 60
        repeat: false
        onTriggered: root._apply()
    }
}
