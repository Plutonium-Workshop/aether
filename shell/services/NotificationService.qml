pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import "../core"

// Freedesktop notification server. Bodies stay in memory only; the lock screen
// never shows notification content. Toasts are separate from the tracked rail.
Singleton {
    id: root

    readonly property bool dnd: Config.system.doNotDisturb
    readonly property bool previews: Config.system.notificationPreviews

    readonly property var tracked: server.trackedNotifications ? server.trackedNotifications.values : []
    readonly property int count: tracked.length

    // Toast entries: { key, notification, receivedAt, expiresAt }
    property var toasts: []
    property int _toastSeq: 1

    property bool ownershipConflict: false
    property bool ownershipChecked: false
    property string diagnostic: ""
    property int ownPid: 0
    property int _ownerExit: -1
    property bool _ownerStreamDone: false
    property bool _ownerSettled: true
    property string _ownerText: ""

    readonly property string serverStatus: {
        if (root.ownershipConflict) return "Ownership conflict";
        if (root.ownershipChecked) return "Active";
        return "Unverified";
    }

    function appNameFor(n) {
        if (!n) return "Application";
        if (n.appName && n.appName.length > 0) return n.appName;
        if (n.desktopEntry && n.desktopEntry.length > 0) return n.desktopEntry;
        return "Application";
    }

    function actionsFor(n) {
        if (!n || !n.actions) return [];
        return n.actions;
    }

    // Quickshell exposes the D-Bus expire_timeout value in milliseconds
    // (Notification.expireTimeout is copied straight from Notify in 0.3.2).
    function _toastTtl(notification) {
        var timeoutMs = Number(notification && notification.expireTimeout);
        if (isFinite(timeoutMs) && timeoutMs > 0) {
            return Math.max(2000, Math.min(12000, Math.round(timeoutMs)));
        }
        return 6000;
    }

    function _onNotification(n) {
        if (!n) return;
        n.tracked = true;
        if (root.ownershipConflict) {
            root.ownershipConflict = false;
            root.diagnostic = "";
        }
        if (n.lastGeneration) return; // carried over on reload: keep in rail, no new toast
        if (root.dnd) return;
        var key = "t" + root._toastSeq;
        root._toastSeq += 1;
        var now = Date.now();
        var list = root.toasts.slice();
        list.push({ key: key, notification: n, receivedAt: now, expiresAt: now + root._toastTtl(n) });
        if (list.length > 6) list = list.slice(list.length - 6);
        root.toasts = list;
    }

    function _removeToastsFor(notification) {
        var list = [];
        for (var i = 0; i < root.toasts.length; i++) {
            if (root.toasts[i].notification !== notification) list.push(root.toasts[i]);
        }
        if (list.length !== root.toasts.length) root.toasts = list;
    }

    function removeToast(key) {
        var list = [];
        for (var i = 0; i < root.toasts.length; i++) {
            if (root.toasts[i].key !== key) list.push(root.toasts[i]);
        }
        root.toasts = list;
    }

    // Auto-hide only; the notification stays in the rail.
    function expireToast(key) {
        root.removeToast(key);
    }

    // User closed the toast: also close the notification.
    function dismissToast(key) {
        var target = null;
        var list = [];
        for (var i = 0; i < root.toasts.length; i++) {
            if (root.toasts[i].key === key) target = root.toasts[i].notification;
            else list.push(root.toasts[i]);
        }
        root.toasts = list;
        if (target) root.dismissNotification(target);
    }

    function dismissNotification(n) {
        if (!n) return;
        root._removeToastsFor(n);
        try {
            n.dismiss();
        } catch (e) {
            // Notification may already be closed.
        }
    }

    function clearAll() {
        root.toasts = [];
        var list = root.tracked.slice();
        for (var i = 0; i < list.length; i++) {
            try {
                list[i].dismiss();
            } catch (e) {
                // Already closed.
            }
        }
    }

    function invokeAction(n, identifier) {
        if (!n) return;
        var actions = root.actionsFor(n);
        for (var i = 0; i < actions.length; i++) {
            if (actions[i] && actions[i].identifier === identifier) {
                try {
                    actions[i].invoke();
                } catch (e) {
                    // Player/app may have vanished.
                }
                if (!n.resident) root.dismissNotification(n);
                return;
            }
        }
    }

    function _isDnd(value) {
        Config.update("system.doNotDisturb", !!value);
        if (value) root.toasts = [];
    }

    function setDnd(value) {
        root._isDnd(value);
    }

    function toggleDnd() {
        root._isDnd(!root.dnd);
    }

    function setPreviews(value) {
        Config.update("system.notificationPreviews", !!value);
    }

    // One-shot ownership check using busctl and /proc/self/stat. If the owner PID
    // differs from this Quickshell process, another daemon owns the bus name.
    function checkOwnership() {
        try {
            var stat = selfStat.text();
            var m = /^(\d+)/.exec(stat);
            root.ownPid = m ? parseInt(m[1], 10) : 0;
        } catch (e) {
            root.ownPid = 0;
        }
        root._ownerExit = -1;
        root._ownerStreamDone = false;
        root._ownerSettled = false;
        root._ownerText = "";
        ownerProbe.exec(["busctl", "--user", "--no-pager", "status", "org.freedesktop.Notifications"]);
    }

    // Process exit and stream end have no guaranteed order: wait for both.
    function _settleOwnerProbe() {
        if (root._ownerSettled || root._ownerExit < 0 || !root._ownerStreamDone) return;
        root._ownerSettled = true;
        root._onOwnerProbe(root._ownerExit, root._ownerText);
    }

    function _onOwnerProbe(exitCode, text) {
        if (exitCode !== 0) return;
        var m = /\bPID=(\d+)/.exec(String(text || ""));
        if (!m) return;
        var ownerPid = parseInt(m[1], 10);
        root.ownershipChecked = true;
        if (root.ownPid > 0 && ownerPid > 0 && ownerPid !== root.ownPid) {
            if (!root.ownershipConflict) {
                console.warn("Aether notifications: org.freedesktop.Notifications is owned by PID " + ownerPid + " (this shell is PID " + root.ownPid + ").");
            }
            root.ownershipConflict = true;
            root.diagnostic = "Another process (PID " + ownerPid + ") owns org.freedesktop.Notifications. Aether runs its own server without a rival daemon, but other applications' notifications are handled elsewhere.";
        } else {
            root.ownershipConflict = false;
            root.diagnostic = "";
        }
    }

    Component.onCompleted: {
        ownershipTimer.start();
    }

    Timer {
        id: ownershipTimer
        interval: 1500
        repeat: false
        onTriggered: root.checkOwnership()
    }

    FileView {
        id: selfStat
        path: "/proc/self/stat"
        blockLoading: true
        printErrors: false
    }

    Process {
        id: ownerProbe
        stdout: StdioCollector {
            id: ownerOut
            onStreamFinished: {
                root._ownerText = ownerOut.text;
                root._ownerStreamDone = true;
                root._settleOwnerProbe();
            }
        }
        onExited: (exitCode, exitStatus) => {
            root._ownerExit = exitCode;
            root._settleOwnerProbe();
        }
    }

    NotificationServer {
        id: server
        actionsSupported: true
        bodySupported: true
        bodyMarkupSupported: false
        imageSupported: true
        inlineReplySupported: false
        persistenceSupported: false
        keepOnReload: true
        onNotification: (n) => root._onNotification(n)
    }
}
