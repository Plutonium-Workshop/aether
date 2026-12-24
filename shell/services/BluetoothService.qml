pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Bluetooth
import "../core"

// BlueZ state via native Quickshell Bluetooth. Battery values are 0..1.
Singleton {
    id: root

    function toList(model) {
        if (!model) return [];
        if (model.values !== undefined) return model.values;
        if (Array.isArray(model)) return model;
        return [];
    }

    readonly property var adapters: root.toList(Bluetooth.adapters)
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool available: adapter !== null && adapter !== undefined
    readonly property string unavailableReason: available ? "" : "No Bluetooth adapter is available or BlueZ is not running."
    readonly property bool enabled: available ? !!adapter.enabled : false
    readonly property bool discovering: available ? !!adapter.discovering : false

    readonly property var devices: {
        if (!root.adapter) return [];
        return root.toList(root.adapter.devices);
    }

    readonly property var sortedDevices: {
        var list = root.devices.slice();
        list.sort(function (a, b) {
            if (!!a.connected !== !!b.connected) return a.connected ? -1 : 1;
            if (!!a.paired !== !!b.paired) return a.paired ? -1 : 1;
            var na = String(a.name || a.deviceName || a.address || "");
            var nb = String(b.name || b.deviceName || b.address || "");
            return na.localeCompare(nb);
        });
        return list;
    }

    readonly property var connectedDevices: {
        var out = [];
        for (var i = 0; i < root.devices.length; i++) {
            if (root.devices[i] && root.devices[i].connected) out.push(root.devices[i]);
        }
        return out;
    }
    readonly property int connectedCount: connectedDevices.length

    readonly property string iconName: {
        if (!root.available) return "bluetooth-off";
        if (!root.enabled) return "bluetooth-off";
        if (root.discovering) return "bluetooth-searching";
        return "bluetooth";
    }
    readonly property string statusText: {
        if (!root.available) return "Unavailable";
        if (!root.enabled) return "Off";
        if (root.discovering) return "Scanning…";
        if (root.connectedCount > 0) return root.connectedCount + " connected";
        return "On";
    }

    property string lastError: ""
    property var pairingTarget: null
    property bool _pairWasActive: false

    function clearError() {
        root.lastError = "";
        root._pairWasActive = false;
    }

    function setEnabled(value) {
        if (!root.adapter) return;
        root.clearError();
        try {
            root.adapter.enabled = !!value;
        } catch (e) {
            root.lastError = "Could not change the Bluetooth adapter state.";
        }
    }

    function setDiscovering(value) {
        if (!root.adapter) return;
        root.clearError();
        try {
            root.adapter.discovering = !!value;
        } catch (e) {
            root.lastError = "Could not start Bluetooth discovery.";
        }
    }

    function togglePairing() {
        if (!root.adapter) return;
        root.setDiscovering(!root.discovering);
    }

    function deviceName(device) {
        if (!device) return "";
        if (device.name && device.name.length > 0) return device.name;
        if (device.deviceName && device.deviceName.length > 0) return device.deviceName;
        return device.address || "Bluetooth device";
    }

    function batteryText(device) {
        if (!device || !device.batteryAvailable) return "";
        var value = Number(device.battery);
        if (!isFinite(value)) return "";
        return Math.round(Math.max(0, Math.min(1, value)) * 100) + "%";
    }

    function connectDevice(device) {
        if (!device) return;
        root.clearError();
        try {
            if (device.connected) device.disconnect();
            else device.connect();
        } catch (e) {
            root.lastError = "Could not change the device connection.";
        }
    }

    function pair(device) {
        if (!device) return;
        root.clearError();
        root.pairingTarget = device;
        root._pairWasActive = false;
        try {
            device.pair();
        } catch (e) {
            root.pairingTarget = null;
            root.lastError = "Could not start pairing.";
        }
    }

    function cancelPair(device) {
        if (!device) return;
        try {
            device.cancelPair();
        } catch (e) {
            // Device may already have stopped pairing.
        }
        root.pairingTarget = null;
        root._pairWasActive = false;
    }

    function toggleTrust(device) {
        if (!device) return;
        try {
            device.trusted = !device.trusted;
        } catch (e) {
            root.lastError = "Could not change the trust state.";
        }
    }

    function forget(device) {
        if (!device) return;
        root.clearError();
        try {
            device.forget();
        } catch (e) {
            root.lastError = "Could not remove the device.";
        }
    }

    Connections {
        target: root.pairingTarget
        function onPairingChanged() {
            var device = root.pairingTarget;
            if (!device) return;
            if (device.pairing) {
                root._pairWasActive = true;
                return;
            }
            if (root._pairWasActive) {
                if (!device.paired) root.lastError = "Pairing did not complete.";
                else root.lastError = "";
            }
            root.pairingTarget = null;
            root._pairWasActive = false;
        }
    }
}
