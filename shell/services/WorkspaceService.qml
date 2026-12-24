pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import "../core"

// Hyprland workspace and monitor state. Uses the native Quickshell.Hyprland
// module; no hyprctl calls or polling.
Singleton {
    id: root

    readonly property var rawWorkspaces: Hyprland.workspaces ? Hyprland.workspaces.values : []
    readonly property var focusedWorkspace: Hyprland.focusedWorkspace
    readonly property var focusedMonitor: Hyprland.focusedMonitor

    function _countToplevels(workspace) {
        if (!workspace || !workspace.toplevels) return 0;
        var t = workspace.toplevels;
        if (t.values) return t.values.length;
        if (Array.isArray(t)) return t.length;
        return 0;
    }

    readonly property var workspaces: {
        var list = [];
        var raw = rawWorkspaces;
        if (!raw) return list;
        for (var i = 0; i < raw.length; i++) {
            var w = raw[i];
            if (!w) continue;
            // Special workspaces have negative ids; the bar and overview show real workspaces.
            if (typeof w.id !== "number" || w.id <= 0) continue;
            list.push({
                id: w.id,
                name: w.name && w.name.length > 0 ? w.name : String(w.id),
                active: !!w.active,
                focused: !!w.focused,
                urgent: !!w.urgent,
                occupied: root._countToplevels(w) > 0,
                windowCount: root._countToplevels(w),
                hasFullscreen: !!w.hasFullscreen,
                monitorName: w.monitor ? String(w.monitor.name || "") : "",
                raw: w
            });
        }
        list.sort(function (a, b) { return a.id - b.id; });
        return list;
    }

    readonly property bool available: {
        // Touch reactive properties so availability updates when Hyprland starts.
        var ws = root.workspaces;
        return Hyprland.focusedWorkspace !== null || ws.length > 0;
    }
    readonly property string unavailableReason: available ? "" : "Hyprland IPC is not available."

    readonly property var focusedScreen: {
        var screens = Quickshell.screens;
        if (!screens || screens.length === 0) return null;
        var mon = Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.monitor : Hyprland.focusedMonitor;
        var name = mon ? String(mon.name || "") : "";
        for (var i = 0; i < screens.length; i++) {
            if (name.length > 0 && String(screens[i].name) === name) return screens[i];
        }
        // Fall back by index of the focused monitor when names differ.
        var monitors = Hyprland.monitors ? Hyprland.monitors.values : [];
        for (var m = 0; m < monitors.length; m++) {
            if (monitors[m] === mon && screens[m]) return screens[m];
        }
        return screens[0];
    }

    readonly property string focusedMonitorName: {
        var ws = Hyprland.focusedWorkspace;
        if (ws && ws.monitor && ws.monitor.name) return String(ws.monitor.name);
        if (Hyprland.focusedMonitor && Hyprland.focusedMonitor.name) return String(Hyprland.focusedMonitor.name);
        return "";
    }

    function workspacesForMonitor(monitorName) {
        if (!monitorName) return root.workspaces;
        var out = [];
        for (var i = 0; i < root.workspaces.length; i++) {
            if (root.workspaces[i].monitorName === monitorName) out.push(root.workspaces[i]);
        }
        return out;
    }

    function screenForMonitor(monitorName) {
        var screens = Quickshell.screens;
        if (!screens || screens.length === 0) return null;
        for (var i = 0; i < screens.length; i++) {
            if (String(screens[i].name) === String(monitorName)) return screens[i];
        }
        return screens[0];
    }

    function activate(id) {
        var raw = root.rawWorkspaces;
        if (!raw) return false;
        for (var i = 0; i < raw.length; i++) {
            var w = raw[i];
            if (w && w.id === id) {
                w.activate();
                return true;
            }
        }
        // Workspace does not exist yet: Hyprland 0.57 Lua dispatcher syntax.
        if (typeof id === "number" && id > 0) {
            try {
                Hyprland.dispatch("hl.dsp.focus({ workspace = " + Math.floor(id) + " })");
                return true;
            } catch (e) {
                return false;
            }
        }
        return false;
    }

    function activateNamed(name) {
        if (!name) return false;
        var raw = root.rawWorkspaces;
        if (!raw) return false;
        for (var i = 0; i < raw.length; i++) {
            if (raw[i] && raw[i].name === name) {
                raw[i].activate();
                return true;
            }
        }
        return false;
    }

    function workspaceById(id) {
        for (var i = 0; i < root.workspaces.length; i++) {
            if (root.workspaces[i].id === id) return root.workspaces[i];
        }
        return null;
    }
}
