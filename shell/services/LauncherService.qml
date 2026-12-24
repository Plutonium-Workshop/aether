pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../core"
import "../core/lib/Search.js" as SearchLib

// Installed desktop applications via DesktopEntries. Recents are persisted in
// ~/.local/state/aether/launcher.json; favorites live in config.json.
Singleton {
    id: root

    readonly property var apps: {
        var model = DesktopEntries.applications;
        var vals = [];
        if (model) {
            if (model.values !== undefined) vals = model.values;
            else if (Array.isArray(model)) vals = model;
        }
        var out = [];
        for (var i = 0; i < vals.length; i++) {
            var e = vals[i];
            if (!e) continue;
            out.push({
                id: e.id || "",
                name: e.name && e.name.length > 0 ? e.name : (e.id || "Application"),
                genericName: e.genericName || "",
                comment: e.comment || "",
                keywords: e.keywords || [],
                icon: e.icon || "",
                categories: e.categories || [],
                noDisplay: !!e.noDisplay,
                entry: e
            });
        }
        return out;
    }

    readonly property var favorites: Config.desktop.launcherFavorites || []
    readonly property int recentLimit: Config.desktop.launcherRecentCount

    property var recents: []
    property string lastError: ""

    function search(query, limit) {
        var maxResults = limit === undefined ? 80 : limit;
        return SearchLib.searchApps(root.apps, query || "", root.favorites, root.recents).slice(0, maxResults);
    }

    function isFavorite(id) {
        return root.favorites.indexOf(id) >= 0;
    }

    function toggleFavorite(id) {
        if (!id) return;
        var next = root.favorites.slice();
        var index = next.indexOf(id);
        if (index >= 0) next.splice(index, 1);
        else next.push(id);
        Config.update("desktop.launcherFavorites", next);
    }

    function recordRecent(id) {
        if (!id) return;
        var list = [];
        for (var i = 0; i < root.recents.length; i++) {
            if (root.recents[i] !== id) list.push(root.recents[i]);
        }
        list.unshift(id);
        var cap = Math.max(0, root.recentLimit);
        if (list.length > cap) list = list.slice(0, cap);
        root.recents = list;
        root._saveRecents();
    }

    function clearRecents() {
        root.recents = [];
        root._saveRecents();
    }

    function launch(app) {
        if (!app || !app.entry) {
            root.lastError = "Application entry is unavailable.";
            return false;
        }
        var entry = app.entry;
        if (typeof entry.execute !== "function") {
            root.lastError = "This application cannot be launched.";
            return false;
        }
        try {
            entry.execute();
        } catch (e) {
            root.lastError = "Could not launch " + (app.name || "the application") + ".";
            return false;
        }
        root.lastError = "";
        root.recordRecent(app.id);
        return true;
    }

    function _saveRecents() {
        var payload = JSON.stringify({ recents: root.recents });
        stateWriter.exec(["sh", "-c", root.saveScript, "aether-launcher", Config.stateDir, Config.stateDir + "/launcher.json", payload]);
    }

    readonly property string saveScript: "umask 077; mkdir -p \"$1\" || exit 1; tmp=\"$2.tmp\"; printf '%s' \"$3\" > \"$tmp\" && mv -f \"$tmp\" \"$2\""

    Component.onCompleted: {
        if (!stateFile.loaded) {
            root.recents = [];
            return;
        }
        try {
            var parsed = JSON.parse(stateFile.text());
            if (parsed && Array.isArray(parsed.recents)) {
                var clean = [];
                for (var i = 0; i < parsed.recents.length; i++) {
                    if (typeof parsed.recents[i] === "string" && clean.indexOf(parsed.recents[i]) < 0) clean.push(parsed.recents[i]);
                }
                root.recents = clean;
            }
        } catch (e) {
            root.recents = [];
        }
    }

    FileView {
        id: stateFile
        path: Config.stateDir + "/launcher.json"
        blockLoading: true
        printErrors: false
    }

    Process {
        id: stateWriter
    }
}
