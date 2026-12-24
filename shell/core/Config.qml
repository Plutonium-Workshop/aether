pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "lib/ConfigLib.js" as ConfigLib

// Read/write owner of ~/.config/aether/config.json.
// Defaults come from the bundled config/defaults/config.json. Writes are
// validated first, keep a .bak of the previous file, and replace atomically.
Singleton {
    id: root

    readonly property string home: {
        var v = Quickshell.env("HOME");
        return v ? v : "";
    }
    readonly property string configDir: {
        var x = Quickshell.env("XDG_CONFIG_HOME");
        var base = (x && x.length > 0) ? x : (home + "/.config");
        return base + "/aether";
    }
    readonly property string configPath: configDir + "/config.json"
    readonly property string stateDir: {
        var x = Quickshell.env("XDG_STATE_HOME");
        var base = (x && x.length > 0) ? x : (home + "/.local/state");
        return base + "/aether";
    }
    readonly property string cacheDir: {
        var x = Quickshell.env("XDG_CACHE_HOME");
        var base = (x && x.length > 0) ? x : (home + "/.cache");
        return base + "/aether";
    }

    readonly property var fallback: ({
        schemaVersion: 1,
        appearance: {
            theme: "midnight",
            accentMode: "frost",
            wallpaper: "assets/wallpaper/aether-default.png",
            wallpaperFit: "fill",
            surfaceOpacity: 1.0,
            reducedMotion: false
        },
        typography: {
            uiFamily: "Inter",
            monoFamily: "JetBrains Mono",
            displayFamily: "Doto",
            scale: 1.0
        },
        animations: { enabled: true },
        desktop: {
            barModules: ["workspaces", "clock", "status"],
            showSeconds: false,
            launcherRecentCount: 8,
            launcherFavorites: []
        },
        lock: {
            use24Hour: true,
            showSeconds: true,
            dateFormat: "dddd, d MMMM",
            clockScale: 1.0,
            wallpaperSource: "theme",
            wallpaper: "",
            dim: 0.0,
            optionalInfo: { battery: false }
        },
        system: {
            notificationPreviews: true,
            doNotDisturb: false,
            clipboardEnabled: true,
            clipboardLimit: 50,
            clipboardClearOnLogout: true,
            nightLightTemperature: 4000
        }
    })

    property var defaults: fallback
    property var data: fallback
    property bool loaded: false
    property bool usingBackup: false
    property bool corrupted: false
    property bool readOnlyConfig: false
    // Writes stay off until the main shell calls enableWrites(). The locker
    // process never calls it, so it cannot change the user's config file.
    property bool writeEnabled: false
    property bool _firstRun: false
    property string loadWarning: ""
    property string saveError: ""
    property var warnings: []
    property var dynamicAccent: null
    property double lastSavedAt: 0

    readonly property var appearance: (data && data.appearance) ? data.appearance : fallback.appearance
    readonly property var typography: (data && data.typography) ? data.typography : fallback.typography
    readonly property var animations: (data && data.animations) ? data.animations : fallback.animations
    readonly property var desktop: (data && data.desktop) ? data.desktop : fallback.desktop
    readonly property var lock: (data && data.lock) ? data.lock : fallback.lock
    readonly property var system: (data && data.system) ? data.system : fallback.system

    signal changed()
    signal warningRaised(string message)

    function _logOnce(message) {
        console.warn("Aether config: " + message);
        root.warningRaised(message);
    }

    function _applyRaw(raw) {
        var result = ConfigLib.validateConfig(root.defaults, raw);
        root.data = result.config;
        root.warnings = result.warnings || [];
        root.readOnlyConfig = !!result.future;
        return result;
    }

    function _bootstrap() {
        var def = null;
        try {
            def = JSON.parse(defaultsFile.text());
        } catch (e) {
            def = null;
        }
        if (!def || typeof def !== "object") {
            def = ConfigLib.clone(root.fallback);
            root.loadWarning = "Bundled defaults are missing or invalid; using built-in defaults.";
            root._logOnce(root.loadWarning);
        }
        root.defaults = def;

        var hadUserFile = userFile.loaded;
        var parsed = null;
        var parseError = "";
        if (hadUserFile) {
            var userText = userFile.text();
            if (userText && userText.trim().length > 0) {
                try {
                    parsed = JSON.parse(userText);
                } catch (e) {
                    parsed = null;
                    parseError = "Configuration file is not valid JSON.";
                }
            } else {
                parseError = "Configuration file is empty.";
            }
        }

        if (parsed !== null) {
            var result = _applyRaw(parsed);
            root.loaded = true;
            if (result.future) {
                root.loadWarning = "Configuration was written by a newer Aether version; using defaults read-only.";
                root._logOnce(root.loadWarning);
            } else if (root.warnings.length > 0) {
                root.loadWarning = root.warnings[0];
                root._logOnce(root.warnings.join(" "));
            }
            return;
        }

        if (hadUserFile) {
            // Corrupt user config: try the previous good backup, never overwrite yet.
            root.corrupted = true;
            var backup = null;
            if (backupFile.loaded) {
                try {
                    backup = JSON.parse(backupFile.text());
                } catch (e) {
                    backup = null;
                }
            }
            if (backup !== null) {
                var restored = _applyRaw(backup);
                root.usingBackup = true;
                root.loadWarning = parseError + " Loaded the previous backup; the current file was left unchanged.";
                root.loaded = true;
                root._logOnce(root.loadWarning);
                if (restored.future) root.readOnlyConfig = true;
                return;
            }
            var fallbackResult = _applyRaw(root.defaults);
            root.data = fallbackResult.config;
            root.loadWarning = parseError + " Using defaults; the existing file was left unchanged.";
            root.loaded = true;
            root._logOnce(root.loadWarning);
            return;
        }

        // First run: validate defaults. The main shell creates the user file
        // after enableWrites(); the locker process never writes.
        var fresh = _applyRaw(root.defaults);
        root.data = fresh.config;
        root.loaded = true;
        root._firstRun = true;
    }

    // Called only by the main shell (shell.qml). The locker never calls this.
    function enableWrites() {
        root.writeEnabled = true;
        if (root._firstRun && !root.readOnlyConfig && !root.corrupted) {
            root._firstRun = false;
            root._write();
        }
    }

    function _write() {
        if (!root.writeEnabled) {
            root.saveError = "Saving is disabled in this process.";
            return false;
        }
        if (root.readOnlyConfig) {
            root.saveError = "This configuration is read-only because it was written by a newer Aether version.";
            return false;
        }
        var payload = ConfigLib.stringify(root.data);
        root.saveError = "";
        writer.exec(["sh", "-c", root.saveScript, "aether-config", root.configDir, root.configPath, payload]);
        return true;
    }

    // Update one known path with validation. Unknown keys in data are preserved.
    function update(path, value) {
        if (!root.writeEnabled) {
            root.saveError = "Saving is disabled in this process.";
            return false;
        }
        if (root.readOnlyConfig) {
            root.saveError = "This configuration is read-only because it was written by a newer Aether version.";
            return false;
        }
        var next = ConfigLib.clone(root.data);
        var parts = String(path).split(".");
        var target = next;
        for (var i = 0; i < parts.length - 1; i++) {
            if (!target[parts[i]] || typeof target[parts[i]] !== "object" || Array.isArray(target[parts[i]])) {
                target[parts[i]] = {};
            }
            target = target[parts[i]];
        }
        target[parts[parts.length - 1]] = value;
        var before = JSON.stringify(root.data);
        var result = ConfigLib.validateConfig(root.defaults, next);
        if (result.future) {
            root.saveError = "Refusing to overwrite a configuration from a newer Aether version.";
            return false;
        }
        root.data = result.config;
        root.warnings = result.warnings || [];
        if (JSON.stringify(root.data) === before) return true;
        root.changed();
        return root._write();
    }

    // Replace a whole section with its defaults (or reset everything).
    function resetSection(section) {
        if (!root.writeEnabled) return false;
        if (root.readOnlyConfig) return false;
        var next = ConfigLib.clone(root.data);
        if (!section) {
            next = ConfigLib.clone(root.defaults);
        } else if (section in root.defaults) {
            next[section] = ConfigLib.clone(root.defaults[section]);
        } else {
            return false;
        }
        var result = ConfigLib.validateConfig(root.defaults, next);
        if (result.future) return false;
        root.data = result.config;
        root.warnings = result.warnings || [];
        root.changed();
        return root._write();
    }

    function setDynamicAccent(palette) {
        root.dynamicAccent = palette && palette.primary ? palette : null;
    }

    // Locker-safe read-only refresh when entering the lock state. Never writes.
    function reloadReadOnly() {
        try {
            rereadFile.path = "";
            rereadFile.path = root.configPath;
            var text = rereadFile.text();
            if (!text || text.trim().length === 0) return false;
            var parsed = JSON.parse(text);
            var result = ConfigLib.validateConfig(root.defaults, parsed);
            if (result.future) return false;
            root.data = result.config;
            root.warnings = result.warnings || [];
            root.changed();
            return true;
        } catch (e) {
            return false;
        }
    }

    readonly property string saveScript: "umask 077; mkdir -p \"$1\" || exit 1; if [ -f \"$2\" ]; then cp -f \"$2\" \"$2.bak\" || exit 2; fi; tmp=\"$2.tmp\"; printf '%s' \"$3\" > \"$tmp\" || exit 3; mv -f \"$tmp\" \"$2\" || exit 4"

    FileView {
        id: defaultsFile
        path: Qt.resolvedUrl("../config/defaults/config.json")
        blockLoading: true
        printErrors: false
    }

    FileView {
        id: userFile
        path: root.configPath
        blockLoading: true
        printErrors: false
    }

    FileView {
        id: backupFile
        path: root.configPath + ".bak"
        blockLoading: true
        printErrors: false
    }

    FileView {
        id: rereadFile
        blockAllReads: true
        blockLoading: true
        printErrors: false
    }

    Process {
        id: writer
        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0) {
                root.saveError = "Could not save configuration (exit code " + exitCode + ").";
                root._logOnce(root.saveError);
            } else {
                root.saveError = "";
                root.lastSavedAt = Date.now();
            }
        }
    }

    Component.onCompleted: root._bootstrap()
}
