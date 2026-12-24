pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Networking
import "../core"

// NetworkManager state via native Quickshell networking. Passphrases are passed
// straight to NetworkManager and never stored, logged, or put in Aether config.
Singleton {
    id: root

    function toList(model) {
        if (!model) return [];
        if (model.values !== undefined) return model.values;
        if (Array.isArray(model)) return model;
        return [];
    }

    function networksOf(device) {
        if (!device) return [];
        return root.toList(device.networks);
    }

    readonly property var devices: root.toList(Networking.devices)
    readonly property var wifiDevices: {
        var out = [];
        for (var i = 0; i < root.devices.length; i++) {
            var d = root.devices[i];
            if (d && d.type === DeviceType.Wifi) out.push(d);
        }
        return out;
    }
    readonly property var wiredDevices: {
        var out = [];
        for (var i = 0; i < root.devices.length; i++) {
            var d = root.devices[i];
            if (d && d.type === DeviceType.Wired) out.push(d);
        }
        return out;
    }

    readonly property bool available: devices.length > 0
    readonly property string unavailableReason: available ? "" : "NetworkManager is not running or no network devices were found."
    readonly property bool hasWifi: wifiDevices.length > 0
    readonly property bool hasWired: wiredDevices.length > 0

    readonly property bool wifiEnabled: Networking.wifiEnabled
    readonly property bool wifiHardwareEnabled: Networking.wifiHardwareEnabled

    readonly property var wifiNetworks: {
        var out = [];
        for (var i = 0; i < root.wifiDevices.length; i++) {
            var d = root.wifiDevices[i];
            var nets = root.networksOf(d);
            for (var j = 0; j < nets.length; j++) {
                var n = nets[j];
                if (!n || !n.name) continue;
                out.push(n);
            }
        }
        out.sort(function (a, b) {
            if (!!a.connected !== !!b.connected) return a.connected ? -1 : 1;
            if (!!a.known !== !!b.known) return a.known ? -1 : 1;
            var sa = Number(a.signalStrength) || 0;
            var sb = Number(b.signalStrength) || 0;
            if (sa !== sb) return sb - sa;
            return String(a.name).localeCompare(String(b.name));
        });
        return out;
    }

    readonly property var connectedWifi: {
        var list = root.wifiNetworks;
        for (var i = 0; i < list.length; i++) {
            if (list[i] && list[i].connected) return list[i];
        }
        return null;
    }
    readonly property var connectedWired: {
        for (var i = 0; i < root.wiredDevices.length; i++) {
            if (root.wiredDevices[i] && root.wiredDevices[i].connected) return root.wiredDevices[i];
        }
        return null;
    }
    readonly property bool wifiConnected: connectedWifi !== null
    readonly property bool wiredConnected: connectedWired !== null
    readonly property bool connected: wifiConnected || wiredConnected
    readonly property string activeName: {
        if (root.connectedWifi) return String(root.connectedWifi.name);
        if (root.connectedWired) return String(root.connectedWired.name || root.connectedWired.address || "Wired");
        return "";
    }
    readonly property string statusText: {
        if (!root.available) return "Unavailable";
        if (root.connectedWifi) return String(root.connectedWifi.name);
        if (root.connectedWired) return "Wired";
        if (root.hasWifi && !root.wifiEnabled) return "Wi-Fi off";
        return "Disconnected";
    }
    readonly property string iconName: {
        if (!root.available || (root.hasWifi && !root.wifiEnabled && !root.wiredConnected)) return "wifi-off";
        if (root.wifiConnected) {
            var s = Number(root.connectedWifi.signalStrength) || 0;
            if (s > 0.7) return "wifi-high";
            if (s > 0.35) return "wifi";
            return "wifi-low";
        }
        if (root.wiredConnected) return "cable";
        return "wifi";
    }

    property string lastError: ""
    property bool lastFailureNeedsSecrets: false
    property bool _attemptUsedPsk: false

    function clearError() {
        root.lastError = "";
        root.lastFailureNeedsSecrets = false;
    }

    function setWifiEnabled(value) {
        root.clearError();
        try {
            Networking.wifiEnabled = !!value;
        } catch (e) {
            root.lastError = "Could not change the Wi-Fi radio state.";
        }
    }

    function requestScan(enabled) {
        for (var i = 0; i < root.wifiDevices.length; i++) {
            try {
                root.wifiDevices[i].scannerEnabled = !!enabled;
            } catch (e) {
                // Scanning control is best-effort; NetworkManager still updates networks.
            }
        }
    }

    function isOpen(network) {
        if (!network) return false;
        return network.security === WifiSecurityType.Open || network.security === WifiSecurityType.Owe;
    }

    function needsPsk(network) {
        if (!network) return false;
        return network.security === WifiSecurityType.WpaPsk
            || network.security === WifiSecurityType.Wpa2Psk
            || network.security === WifiSecurityType.Sae;
    }

    function requiresPassphrase(network) {
        return !!network && !root.isOpen(network);
    }

    function securityLabel(network) {
        if (!network) return "";
        var s = network.security;
        if (s === WifiSecurityType.Open) return "Open";
        if (s === WifiSecurityType.Owe) return "Enhanced Open";
        if (s === WifiSecurityType.WpaPsk) return "WPA";
        if (s === WifiSecurityType.Wpa2Psk) return "WPA2";
        if (s === WifiSecurityType.Sae) return "WPA3";
        if (s === WifiSecurityType.WpaEap) return "WPA Enterprise";
        if (s === WifiSecurityType.Wpa3SuiteB192) return "WPA3 Enterprise";
        if (s === WifiSecurityType.StaticWep || s === WifiSecurityType.DynamicWep) return "WEP";
        if (s === WifiSecurityType.Leap) return "LEAP";
        return "Secured";
    }

    // Try a saved connection without collecting a passphrase.
    function connectSaved(network) {
        if (!network) return false;
        root._attemptUsedPsk = false;
        root.clearError();
        if (typeof network.connect === "function") {
            try {
                network.connect();
                return true;
            } catch (e) {
                root.lastError = "Could not connect to this network.";
                return false;
            }
        }
        root.lastError = "This network cannot be connected from Aether.";
        return false;
    }

    function connectWithPsk(network, psk) {
        if (!network) return false;
        root._attemptUsedPsk = true;
        root.clearError();
        if (typeof network.connectWithPsk !== "function") {
            root.lastError = "This network cannot be connected from Aether.";
            return false;
        }
        try {
            network.connectWithPsk(psk);
            return true;
        } catch (e) {
            root.lastError = "Could not send the Wi-Fi password to NetworkManager.";
            return false;
        }
    }

    function connectNetwork(network, psk) {
        if (!network) return false;
        if (root.isOpen(network) || (psk === undefined || psk === null || psk.length === 0)) {
            return root.connectSaved(network);
        }
        if (!root.needsPsk(network)) {
            // WEP/Enterprise prompts are handled by NetworkManager agents; no PSK is sent.
            return root.connectSaved(network);
        }
        return root.connectWithPsk(network, psk);
    }

    function disconnect(network) {
        if (!network) return;
        root.clearError();
        try {
            network.disconnect();
        } catch (e) {
            root.lastError = "Could not disconnect this network.";
        }
    }

    function forget(network) {
        if (!network) return;
        root.clearError();
        try {
            network.forget();
        } catch (e) {
            root.lastError = "Could not forget this network.";
        }
    }

    function reportFailure(reason) {
        var name = "";
        try {
            name = String(ConnectionFailReason.toString(reason));
        } catch (e) {
            name = "";
        }
        var lower = name.toLowerCase();
        root.lastFailureNeedsSecrets = lower.indexOf("nosecrets") >= 0 || lower.indexOf("secrets") >= 0;
        if (root.lastFailureNeedsSecrets)
            root.lastError = root._attemptUsedPsk
                ? "Wi-Fi authentication failed. Check the password."
                : "This network needs a password.";
        else if (lower.indexOf("authtimeout") >= 0)
            root.lastError = "Wi-Fi authentication timed out.";
        else if (lower.indexOf("clientfailed") >= 0)
            root.lastError = "Wi-Fi authentication failed. Check the password.";
        else if (lower.indexOf("networklost") >= 0)
            root.lastError = "The network could not be found.";
        else if (lower.indexOf("disconnected") >= 0)
            root.lastError = "The connection was disconnected before it completed.";
        else
            root.lastError = "Could not connect. Check the password and signal strength.";
    }
}
