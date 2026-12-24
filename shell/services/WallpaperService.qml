pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../core"
import "../core/lib/Palette.js" as PaletteLib

// Wallpaper selection, palette caching and dynamic accent derivation.
// ColorQuantizer runs once per new wallpaper at rescaleSize 64 / depth 3.
Singleton {
    id: root

    readonly property string fallbackWallpaper: "assets/wallpaper/aether-default.png"
    readonly property string configuredPath: (Config.appearance.wallpaper && Config.appearance.wallpaper.length > 0)
        ? Config.appearance.wallpaper
        : fallbackWallpaper
    readonly property string resolvedPath: resolvePath(configuredPath)
    readonly property string wallpaperUrl: fileUrl(resolvedPath)
    readonly property string fit: Config.appearance.wallpaperFit || "fill"

    // Cache status: static | analyzing | cached | dynamic | fallback | error
    property string cacheStatus: "static"
    property string error: ""
    property var gallery: []
    property bool scanningGallery: false
    property var cache: ({ version: 1, wallpapers: {}, pathIndex: {} })

    property string _lastAnalyzedPath: ""
    property string _lastMode: ""
    property string _analysisPath: ""
    property string _pendingKey: ""
    property string _quantSource: ""
    property bool _analyzing: false
    property int _statExit: -1
    property bool _statTextReady: false
    property bool _statSettled: true
    property string _statText: ""
    property int _galleryExit: -1
    property bool _galleryStreamDone: false
    property bool _gallerySettled: true
    property string _galleryText: ""

    readonly property string cachePath: Config.cacheDir + "/palette.json"

    function resolvePath(path) {
        if (!path) return "";
        var p = String(path);
        if (p.indexOf("file://") === 0) {
            try {
                return decodeURIComponent(p.slice(7));
            } catch (e) {
                return p.slice(7);
            }
        }
        if (p.charAt(0) === "/") return p;
        try {
            return Quickshell.shellPath(p);
        } catch (e) {
            return p;
        }
    }

    function fileUrl(path) {
        if (!path) return "";
        var parts = String(path).split("/");
        for (var i = 0; i < parts.length; i++) parts[i] = encodeURIComponent(parts[i]);
        return "file://" + parts.join("/");
    }

    function _colorHex(c) {
        if (c === null || c === undefined) return "";
        if (typeof c === "string") {
            var s = c.trim();
            if (/^#[0-9a-fA-F]{8}$/.test(s)) return "#" + s.slice(3);
            if (/^#[0-9a-fA-F]{6}$/.test(s)) return s;
            return "";
        }
        if (typeof c === "object" && c.r !== undefined && c.g !== undefined && c.b !== undefined) {
            return PaletteLib.rgbToHex({ r: Number(c.r), g: Number(c.g), b: Number(c.b) });
        }
        return "";
    }

    function _loadCache() {
        if (!cacheFile.loaded) return;
        try {
            var parsed = JSON.parse(cacheFile.text());
            if (parsed && typeof parsed === "object") {
                root.cache = {
                    version: 1,
                    wallpapers: (parsed.wallpapers && typeof parsed.wallpapers === "object") ? parsed.wallpapers : {},
                    pathIndex: (parsed.pathIndex && typeof parsed.pathIndex === "object") ? parsed.pathIndex : {}
                };
            }
        } catch (e) {
            root.cache = { version: 1, wallpapers: {}, pathIndex: {} };
        }
    }

    function _saveCache() {
        cacheWriter.exec(["sh", "-c", root.cacheScript, "aether-cache", Config.cacheDir, root.cachePath, JSON.stringify(root.cache)]);
    }

    readonly property string cacheScript: "umask 077; mkdir -p \"$1\" || exit 1; tmp=\"$2.tmp\"; printf '%s' \"$3\" > \"$tmp\" && mv -f \"$tmp\" \"$2\""

    function _abortAnalysis() {
        quantizeTimeout.stop();
        quantizerLoader.active = false;
        root._analyzing = false;
        root._pendingKey = "";
        root._analysisPath = "";
    }

    function _onConfigChanged() {
        var mode = Config.appearance.accentMode;
        if (mode === "dynamic") {
            if (root._lastMode !== "dynamic" || root._lastAnalyzedPath !== root.resolvedPath) {
                root.analyzeCurrent();
            }
        } else {
            if (root._analyzing) root._abortAnalysis();
            root._lastAnalyzedPath = "";
            root.cacheStatus = "static";
            if (Config.dynamicAccent !== null) Config.setDynamicAccent(null);
        }
        root._lastMode = mode;
    }

    function analyzeCurrent() {
        var mode = Config.appearance.accentMode;
        if (mode !== "dynamic") return;
        if (!root.resolvedPath) {
            root.error = "Wallpaper path is empty.";
            root.cacheStatus = "error";
            Config.setDynamicAccent(null);
            return;
        }
        root._abortAnalysis();
        root._analyzing = true;
        root._analysisPath = root.resolvedPath;
        root.error = "";
        root.cacheStatus = "analyzing";
        root._statSettled = false;
        root._statExit = -1;
        root._statTextReady = false;
        root._statText = "";
        statProc.exec(["stat", "-c", "%s:%Y", "--", root.resolvedPath]);
    }

    // Process exit and stream end have no guaranteed order: wait for both.
    function _settleStat() {
        if (root._statSettled || root._statExit < 0 || !root._statTextReady) return;
        root._statSettled = true;
        root._onStat(root._statExit, root._statText);
    }

    function _settleGallery() {
        if (root._gallerySettled || root._galleryExit < 0 || !root._galleryStreamDone) return;
        root._gallerySettled = true;
        root._onGallery(root._galleryExit, root._galleryText);
    }

    function _onStat(exitCode, text) {
        if (!root._analyzing || root._analysisPath !== root.resolvedPath) return;
        if (Config.appearance.accentMode !== "dynamic") {
            root._abortAnalysis();
            return;
        }
        if (exitCode !== 0 || !text || text.trim().length === 0) {
            root.error = "Wallpaper file was not found or cannot be read.";
            root.cacheStatus = "error";
            root._lastAnalyzedPath = root._analysisPath;
            root._analyzing = false;
            root._pendingKey = "";
            Config.setDynamicAccent(null);
            return;
        }
        var key = root._analysisPath + "|" + text.trim();
        if (Object.prototype.hasOwnProperty.call(root.cache.wallpapers, key)) {
            var cached = root.cache.wallpapers[key];
            if (root.cache.pathIndex[root._analysisPath] !== key) {
                root.cache.pathIndex[root._analysisPath] = key;
                root._saveCache();
            }
            Config.setDynamicAccent(cached);
            root.cacheStatus = cached ? "cached" : "fallback";
            root._lastAnalyzedPath = root._analysisPath;
            root._analyzing = false;
            root._pendingKey = "";
            return;
        }
        root._pendingKey = key;
        root._quantSource = root.fileUrl(root._analysisPath);
        Qt.callLater(function () {
            if (!root._analyzing || root._pendingKey.length === 0) return;
            quantizerLoader.active = true;
            quantizeTimeout.restart();
        });
    }

    function _onColors(colors) {
        if (!root._analyzing || root._pendingKey.length === 0) return;
        var list = colors || [];
        var hexes = [];
        for (var i = 0; i < list.length; i++) {
            var h = root._colorHex(list[i]);
            if (h) hexes.push(h);
        }
        quantizeTimeout.stop();
        var key = root._pendingKey;
        root._pendingKey = "";
        var palette = hexes.length > 0 ? PaletteLib.buildDynamicAccent(hexes) : null;
        Config.setDynamicAccent(palette);
        root.cache.wallpapers[key] = palette;
        root.cache.pathIndex[root._analysisPath] = key;
        root.cacheStatus = palette ? "dynamic" : "fallback";
        root.error = "";
        root._lastAnalyzedPath = root._analysisPath;
        root._analyzing = false;
        root._saveCache();
    }

    function refreshGallery() {
        root.scanningGallery = true;
        root._gallerySettled = false;
        root._galleryExit = -1;
        root._galleryStreamDone = false;
        root._galleryText = "";
        galleryProc.exec([
            "sh", "-c", root.galleryScript, "aether-wallpapers",
            Quickshell.shellPath("assets/wallpaper"),
            Config.home + "/Pictures",
            Config.home + "/Wallpapers",
            Config.configDir + "/wallpapers"
        ]);
    }

    readonly property string galleryScript: "for d in \"$@\"; do if [ -d \"$d\" ]; then find \"$d\" -maxdepth 2 -type f \\( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' \\) 2>/dev/null; fi; done | head -n 200"

    function _onGallery(exitCode, text) {
        root.scanningGallery = false;
        if (exitCode !== 0) {
            root.gallery = [];
            return;
        }
        var bundledDir = Quickshell.shellPath("assets/wallpaper");
        var seen = {};
        var out = [];
        var lines = String(text || "").split(/\r?\n/);
        for (var i = 0; i < lines.length; i++) {
            var p = lines[i].trim();
            if (!p || seen[p]) continue;
            seen[p] = true;
            var base = p.split("/").pop();
            var isBundled = p === bundledDir + "/" + base;
            var name = base.replace(/\.[^.]+$/, "").replace(/[-_]+/g, " ");
            if (name.length > 0) name = name.charAt(0).toUpperCase() + name.slice(1);
            out.push({
                path: p,
                url: root.fileUrl(p),
                name: name.length > 0 ? name : base,
                configValue: isBundled ? "assets/wallpaper/" + base : p,
                isBundled: isBundled
            });
        }
        out.sort(function (a, b) {
            if (a.isBundled !== b.isBundled) return a.isBundled ? -1 : 1;
            return a.name.localeCompare(b.name);
        });
        root.gallery = out;
    }

    function applyWallpaper(configValue, fitMode) {
        if (!configValue || configValue.length === 0) return false;
        Config.update("appearance.wallpaper", configValue);
        if (fitMode && (fitMode === "fill" || fitMode === "fit" || fitMode === "center")) {
            Config.update("appearance.wallpaperFit", fitMode);
        }
        return true;
    }

    function setFit(fitMode) {
        if (fitMode === "fill" || fitMode === "fit" || fitMode === "center") {
            Config.update("appearance.wallpaperFit", fitMode);
        }
    }

    function isCurrent(entry) {
        if (!entry) return false;
        return root.resolvePath(entry.configValue) === root.resolvedPath;
    }

    function clearCache() {
        root.cache = { version: 1, wallpapers: {}, pathIndex: {} };
        root._saveCache();
        root._lastAnalyzedPath = "";
        if (Config.appearance.accentMode === "dynamic") root.analyzeCurrent();
    }

    Component.onCompleted: {
        root._loadCache();
        root._onConfigChanged();
    }

    Connections {
        target: Config
        function onChanged() {
            root._onConfigChanged();
        }
    }

    FileView {
        id: cacheFile
        path: root.cachePath
        blockLoading: true
        printErrors: false
    }

    Process {
        id: cacheWriter
    }

    Process {
        id: statProc
        stdout: StdioCollector {
            id: statOut
            onStreamFinished: {
                root._statText = statOut.text;
                root._statTextReady = true;
                root._settleStat();
            }
        }
        onExited: (exitCode, exitStatus) => {
            root._statExit = exitCode;
            root._settleStat();
        }
    }

    Process {
        id: galleryProc
        stdout: StdioCollector {
            id: galleryOut
            onStreamFinished: {
                root._galleryText = galleryOut.text;
                root._galleryStreamDone = true;
                root._settleGallery();
            }
        }
        onExited: (exitCode, exitStatus) => {
            root._galleryExit = exitCode;
            root._settleGallery();
        }
    }

    Loader {
        id: quantizerLoader
        active: false
        sourceComponent: quantizerComponent
    }

    Component {
        id: quantizerComponent
        ColorQuantizer {
            source: root._quantSource
            depth: 3
            rescaleSize: 64
            onColorsChanged: root._onColors(colors)
        }
    }

    Timer {
        id: quantizeTimeout
        interval: 3000
        repeat: false
        onTriggered: {
            if (!root._analyzing || root._pendingKey.length === 0) return;
            var key = root._pendingKey;
            root._pendingKey = "";
            root.cache.wallpapers[key] = null;
            root.cache.pathIndex[root._analysisPath] = key;
            root.cacheStatus = "fallback";
            root._lastAnalyzedPath = root._analysisPath;
            root._analyzing = false;
            Config.setDynamicAccent(null);
            root._saveCache();
        }
    }
}
