pragma Singleton
import QtQuick
import Quickshell

// Shared overlay state for the main shell. The locker does not import this.
Singleton {
    id: root

    readonly property var overlayNames: [
        "launcher", "controlCenter", "notifications", "media", "calendar",
        "clipboard", "power", "overview", "wallpaper", "settings"
    ]

    property string active: ""
    property var targetScreen: null
    property string returnOverlay: ""

    readonly property bool anyOpen: active !== ""
    readonly property bool settingsOpen: active === "settings"

    signal opened(string name)
    signal closed(string name)

    function isOpen(name) {
        return root.active === name;
    }

    function open(name) {
        if (root.overlayNames.indexOf(name) < 0) return;
        if (root.active === name) return;
        var previous = root.active;
        if (name === "settings") {
            root.returnOverlay = (previous !== "" && previous !== "settings") ? previous : "";
        } else {
            // Opening any other overlay breaks the Settings return path.
            root.returnOverlay = "";
        }
        root.active = name;
        root.opened(name);
    }

    function openFrom(name, returnTo) {
        if (root.overlayNames.indexOf(name) < 0) return;
        var prev = root.active;
        if (name === "settings") {
            var target = "";
            if (returnTo && returnTo !== "settings" && root.overlayNames.indexOf(returnTo) >= 0) target = returnTo;
            else if (prev !== "" && prev !== "settings") target = prev;
            root.returnOverlay = target;
        } else {
            root.returnOverlay = "";
        }
        if (root.active === name) return;
        root.active = name;
        root.opened(name);
    }

    function close() {
        if (root.active === "") return;
        var old = root.active;
        root.active = "";
        root.returnOverlay = "";
        root.closed(old);
    }

    function toggle(name) {
        if (root.active === name) {
            root.close();
        } else {
            root.open(name);
        }
    }

    function backFromSettings() {
        var back = root.returnOverlay;
        if (back && root.overlayNames.indexOf(back) >= 0) {
            root.returnOverlay = "";
            root.active = back;
            root.opened(back);
        } else {
            root.close();
        }
    }

    function closeIf(name) {
        if (root.active === name) root.close();
    }
}
