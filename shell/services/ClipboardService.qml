pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../core"
import "../core/lib/Clipboard.js" as ClipboardLib

// Clipboard history through cliphist + wl-clipboard. Content is never logged.
// Selecting an entry restores it to the clipboard and closes the picker; v1 does
// not synthesize paste keystrokes.
Singleton {
    id: root

    property bool available: false
    property bool checked: false
    property bool paused: false
    property var items: []
    property bool loading: false
    property string lastError: ""
    property int _pendingRestoreId: -1

    readonly property bool enabled: Config.system.clipboardEnabled
    readonly property int limit: Config.system.clipboardLimit
    readonly property string unavailableReason: (checked && !available)
        ? "Clipboard history needs cliphist and wl-clipboard (wl-paste, wl-copy)."
        : ""
    readonly property string statusText: {
        if (!root.available) return "Unavailable";
        if (!root.enabled) return "Disabled";
        if (root.paused) return "Paused";
        return "Capturing";
    }

    signal restored(int id)
    signal cleared()
    signal refreshed()

    function clearError() {
        root.lastError = "";
    }

    function refresh() {
        if (!root.available) return;
        root.loading = true;
        root.lastError = "";
        listProc.exec(["cliphist", "list"]);
    }

    function _onList(text) {
        if (!root.loading) return;
        root.loading = false;
        var parsed = ClipboardLib.parseList(text);
        var lim = root.limit;
        if (parsed.length > lim) {
            root.items = parsed.slice(0, lim);
            root._trim(lim);
        } else {
            root.items = parsed;
        }
        root.refreshed();
    }

    function _trim(lim) {
        trimProc.exec(["sh", "-c", "cliphist list | tail -n +\"$(( $1 + 1 ))\" | cliphist delete", "aether-clipboard", String(lim)]);
    }

    function mimeFor(item) {
        var preview = String(item && item.preview ? item.preview : "").toLowerCase();
        if (preview.indexOf("png") >= 0) return "image/png";
        if (preview.indexOf("jpeg") >= 0 || preview.indexOf("jpg") >= 0) return "image/jpeg";
        if (preview.indexOf("webp") >= 0) return "image/webp";
        if (preview.indexOf("gif") >= 0) return "image/gif";
        if (preview.indexOf("bmp") >= 0) return "image/bmp";
        if (preview.indexOf("tiff") >= 0) return "image/tiff";
        if (item && item.isImage) return "image/png";
        return "application/octet-stream";
    }

    function restore(item) {
        if (!root.available || !item) return false;
        var id = Number(item.id);
        if (!isFinite(id) || id < 0) return false;
        root.lastError = "";
        root._pendingRestoreId = id;
        if (item.isBinary) {
            var mime = root.mimeFor(item);
            restoreProc.exec(["sh", "-c", "cliphist decode \"$1\" | wl-copy --type \"$2\"", "aether-clipboard", String(id), mime]);
        } else {
            restoreProc.exec(["sh", "-c", "cliphist decode \"$1\" | wl-copy", "aether-clipboard", String(id)]);
        }
        return true;
    }

    function deleteItem(item) {
        if (!root.available || !item) return;
        var id = Number(item.id);
        if (!isFinite(id) || id < 0) return;
        root.lastError = "";
        deleteProc.exec(["sh", "-c", "cliphist list | grep -m1 \"^$1[[:space:]]\" | cliphist delete", "aether-clipboard", String(id)]);
    }

    function clearAll() {
        if (!root.available) return;
        root.lastError = "";
        wipeProc.exec(["cliphist", "wipe"]);
    }

    function setEnabled(value) {
        Config.update("system.clipboardEnabled", !!value);
    }

    function setPaused(value) {
        root.paused = !!value;
    }

    function togglePaused() {
        root.setPaused(!root.paused);
    }

    onLimitChanged: {
        if (root.available && root.enabled) root.refresh();
    }

    Component.onCompleted: {
        toolProbe.running = true;
    }

    Process {
        id: toolProbe
        command: ["sh", "-c", "command -v cliphist >/dev/null 2>&1 && command -v wl-paste >/dev/null 2>&1 && command -v wl-copy >/dev/null 2>&1"]
        onExited: (exitCode, exitStatus) => {
            root.checked = true;
            root.available = exitCode === 0;
            if (root.available && root.enabled) root.refresh();
        }
    }

    // Capture watchers. They stop when disabled or paused and resume automatically.
    Process {
        id: textWatcher
        running: root.available && root.enabled && !root.paused
        command: ["wl-paste", "--type", "text", "--watch", "cliphist", "store"]
    }

    Process {
        id: imageWatcher
        running: root.available && root.enabled && !root.paused
        command: ["wl-paste", "--type", "image", "--watch", "cliphist", "store"]
    }

    Process {
        id: listProc
        stdout: StdioCollector {
            id: listOut
            onStreamFinished: root._onList(listOut.text)
        }
        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0) {
                root.loading = false;
                root.lastError = "Could not read clipboard history.";
                root.items = [];
            }
        }
    }

    Process {
        id: trimProc
    }

    Process {
        id: restoreProc
        onExited: (exitCode, exitStatus) => {
            var id = root._pendingRestoreId;
            root._pendingRestoreId = -1;
            if (exitCode === 0 && id >= 0) {
                root.lastError = "";
                root.restored(id);
            } else {
                root.lastError = "Could not restore this clipboard entry.";
            }
        }
    }

    Process {
        id: deleteProc
        onExited: (exitCode, exitStatus) => {
            if (exitCode === 0) {
                root.refresh();
            } else {
                root.lastError = "Could not delete this clipboard entry.";
            }
        }
    }

    Process {
        id: wipeProc
        onExited: (exitCode, exitStatus) => {
            if (exitCode === 0) {
                root.items = [];
                root.lastError = "";
                root.cleared();
            } else {
                root.lastError = "Could not clear clipboard history.";
            }
        }
    }
}
