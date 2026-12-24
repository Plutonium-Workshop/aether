pragma Singleton
import QtQuick
import "../core"

// Single-slot OSD state. New events replace the current OSD instead of stacking.
Singleton {
    id: root

    property string kind: ""
    property string icon: ""
    property string label: ""
    property string valueText: ""
    property real ratio: -1
    property bool osdVisible: false
    property int revision: 0

    function clamp01(v) {
        return Math.max(0, Math.min(1, isFinite(v) ? v : 0));
    }

    function show(kindName, iconName, labelText, value, ratioValue) {
        root.kind = kindName;
        root.icon = iconName;
        root.label = labelText;
        root.valueText = value;
        root.ratio = ratioValue === undefined ? -1 : ratioValue;
        root.revision += 1;
        root.osdVisible = true;
        hideTimer.restart();
    }

    function dismiss() {
        root.osdVisible = false;
        hideTimer.stop();
    }

    function showVolume(value, muted) {
        var pct = Math.round(root.clamp01(value) * 100);
        var iconName = (muted || pct === 0) ? "volume-x" : (pct < 50 ? "volume-1" : "volume-2");
        root.show("volume", iconName, muted ? "Muted" : "Volume", muted ? "Muted" : pct + "%", muted ? 0 : pct / 100);
    }

    function showMic(muted) {
        root.show("mic", muted ? "mic-off" : "mic", "Microphone", muted ? "Muted" : "On", -1);
    }

    function showBrightness(percent) {
        var pct = Math.max(0, Math.min(100, Math.round(percent)));
        root.show("brightness", "sun-medium", "Brightness", pct + "%", pct / 100);
    }

    function showOutput(name) {
        root.show("output", "volume-2", "Output", name && name.length > 0 ? name : "Default", -1);
    }

    function showInput(name) {
        root.show("input", "mic", "Input", name && name.length > 0 ? name : "Default", -1);
    }

    function showBattery(percent, charging) {
        var pct = Math.max(0, Math.min(100, Math.round(percent)));
        root.show("battery", Format.batteryIcon(pct, charging), charging ? "Charging" : "Battery low", pct + "%", pct / 100);
    }

    Timer {
        id: hideTimer
        interval: 1800
        repeat: false
        onTriggered: root.osdVisible = false
    }
}
