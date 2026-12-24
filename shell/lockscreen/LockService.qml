pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pam
import "../core"
import "../core/lib/PamMachine.js" as PamMachine

// Shared lock state for every WlSessionLockSurface. One draft, one PAM
// conversation, one state machine. Only PamResult.Success can release the lock.
// No IPC function other than requestLock() exists, and nothing unlocks on exit.
Singleton {
    id: root

    property bool locked: false
    property bool sessionSecure: false
    property var model: PamMachine.initial()
    property string draft: ""
    property var pam: null
    property int generation: 0
    property bool _pamStartIssued: false

    readonly property string state: root.model ? root.model.state : "Starting"
    readonly property bool inputEnabled: root.sessionSecure && PamMachine.inputEnabled(root.model)
    readonly property bool authenticating: root.state === "Authenticating"
    readonly property bool promptVisible: root.model ? !!root.model.promptVisible : false
    readonly property string promptText: (root.model && root.model.prompt && root.model.prompt.length > 0) ? root.model.prompt : "Enter password"
    readonly property bool hasError: !!(root.model && root.model.errorText && root.model.errorText.length > 0)
    readonly property string statusText: PamMachine.statusLine(root.model)
    readonly property bool showRetry: root.state === "LockedOut" || root.state === "Unavailable"
    readonly property bool canSubmit: root.inputEnabled && root.draft.length > 0 && !root.authenticating

    function _resolvePath(path) {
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

    // The locker reads the cached palette for its lock wallpaper instead of
    // quantizing a large image while locking. Cold cache falls back to Frost.
    function _applyLockAccent() {
        if (Config.appearance.accentMode !== "dynamic") {
            Config.setDynamicAccent(null);
            return;
        }
        var lockCfg = Config.lock;
        var wallpaper = (lockCfg.wallpaperSource === "custom" && lockCfg.wallpaper && lockCfg.wallpaper.length > 0)
            ? lockCfg.wallpaper
            : ((Config.appearance.wallpaper && Config.appearance.wallpaper.length > 0)
                ? Config.appearance.wallpaper
                : "assets/wallpaper/aether-default.png");
        var resolved = root._resolvePath(wallpaper);
        var palette = null;
        try {
            root.cacheReader.path = "";
            root.cacheReader.path = Config.cacheDir + "/palette.json";
            var text = root.cacheReader.text();
            if (text && text.length > 0) {
                var parsed = JSON.parse(text);
                var key = parsed && parsed.pathIndex ? parsed.pathIndex[resolved] : "";
                if (key && parsed.wallpapers && Object.prototype.hasOwnProperty.call(parsed.wallpapers, key)) {
                    palette = parsed.wallpapers[key];
                }
            }
        } catch (e) {
            palette = null;
        }
        Config.setDynamicAccent(palette && palette.primary ? palette : null);
    }

    // IPC entry point. Idempotent while locked; never restarts PAM or clears draft.
    function requestLock() {
        if (root.locked) return true;
        try {
            Config.reloadReadOnly();
        } catch (e) {
            // Keep the last loaded configuration; never block locking.
        }
        try {
            root._applyLockAccent();
        } catch (e) {
            Config.setDynamicAccent(null);
        }
        root.model = PamMachine.initial();
        root.draft = "";
        root.sessionSecure = false;
        root._pamStartIssued = false;
        root._invalidatePam(false);
        root.locked = true;
        return true;
    }

    function setSecure(value) {
        if (!root.locked) return;
        root.sessionSecure = !!value;
        if (root.sessionSecure && !root._pamStartIssued && root.state === "Starting") {
            root._pamStartIssued = true;
            var res = PamMachine.transition(root.model, { type: "secure" });
            root._applyResult(res);
        }
    }

    function _applyResult(result) {
        root.model = result.model;
        if (result.effects.clearDraft) root.draft = "";
        if (result.effects.startPam) {
            root._startConversation();
        } else if (result.effects.releaseLock) {
            root._releaseLock();
        } else if (result.effects.abortPam) {
            root._invalidatePam(true);
        }
    }

    function _applyEvent(event) {
        var result = PamMachine.transition(root.model, event);
        root._applyResult(result);
        return result;
    }

    function _startConversation() {
        root.generation += 1;
        var gen = root.generation;
        var previous = root.pam;
        root.pam = null;
        if (previous) {
            try {
                if (previous.active) previous.abort();
            } catch (e) {
                // Context may already be inactive.
            }
            Qt.callLater(function () {
                try {
                    previous.destroy();
                } catch (e) {
                    // Already destroyed.
                }
            });
        }
        var ctx = pamComponent.createObject(root);
        if (!ctx) {
            root._applyEvent({ type: "startFailed" });
            return;
        }
        root.pam = ctx;
        ctx.pamMessage.connect(function () {
            if (root.generation === gen && root.pam === ctx) root._onPamMessage(ctx);
        });
        ctx.completed.connect(function (result) {
            if (root.generation === gen && root.pam === ctx) root._onPamCompleted(ctx, result);
        });
        ctx.error.connect(function (error) {
            if (root.generation === gen && root.pam === ctx) root._onPamError(ctx, error);
        });
        var started = false;
        try {
            started = ctx.start();
        } catch (e) {
            started = false;
        }
        if (!started) {
            if (root.generation === gen && root.pam === ctx) {
                root._applyEvent({ type: "startFailed" });
                root._invalidatePam(false);
            }
        }
    }

    function _invalidatePam(abort) {
        root.generation += 1;
        var old = root.pam;
        root.pam = null;
        if (old) {
            if (abort) {
                try {
                    if (old.active) old.abort();
                } catch (e) {
                    // Already inactive.
                }
            }
            Qt.callLater(function () {
                try {
                    old.destroy();
                } catch (e) {
                    // Already destroyed.
                }
            });
        }
    }

    function _resultName(result) {
        if (result === PamResult.Success) return "Success";
        if (result === PamResult.Failed) return "Failed";
        if (result === PamResult.MaxTries) return "MaxTries";
        return "Error";
    }

    function _onPamMessage(ctx) {
        if (!ctx) return;
        var result = PamMachine.transition(root.model, {
            type: "pamMessage",
            text: ctx.message || "",
            required: !!ctx.responseRequired,
            visible: !!ctx.responseVisible,
            isError: !!ctx.messageIsError
        });
        root._applyResult(result);
    }

    function _onPamCompleted(ctx, result) {
        var name = root._resultName(result);
        if (name === "Success") {
            root._applyResult(PamMachine.transition(root.model, { type: "completed", result: "Success" }));
            return;
        }
        if (name === "Failed") {
            // Reducer starts a fresh conversation while keeping the error visible.
            root._applyResult(PamMachine.transition(root.model, { type: "completed", result: "Failed" }));
            return;
        }
        if (name === "MaxTries") {
            root._applyResult(PamMachine.transition(root.model, { type: "completed", result: "MaxTries" }));
            root._invalidatePam(false);
            return;
        }
        root._applyResult(PamMachine.transition(root.model, { type: "completed", result: "Error" }));
        root._invalidatePam(false);
    }

    function _onPamError(ctx, error) {
        // Log only the enum category, never credentials or PAM text.
        console.warn("Aether lock: PAM error category " + String(error));
        root._applyResult(PamMachine.transition(root.model, { type: "pamError" }));
        root._invalidatePam(false);
    }

    function setDraft(text) {
        if (!root.sessionSecure) return;
        if (!PamMachine.inputEnabled(root.model)) return;
        var value = (text === undefined || text === null) ? "" : String(text);
        value = value.slice(0, 1024);
        if (value === root.draft) return;
        root.draft = value;
        if (value.length > 0) {
            root._applyResult(PamMachine.transition(root.model, { type: "typing", nonEmpty: true }));
        }
    }

    function submit() {
        if (!root.sessionSecure) return;
        if (root.state === "Authenticating") return;
        if (!PamMachine.inputEnabled(root.model)) return;
        if (root.draft.length === 0) {
            root._applyResult(PamMachine.transition(root.model, { type: "emptySubmit" }));
            return;
        }
        var ctx = root.pam;
        if (!ctx || !ctx.responseRequired) return;
        var value = root.draft;
        root._applyResult(PamMachine.transition(root.model, { type: "submit", nonEmpty: true }));
        try {
            if (ctx.responseRequired) ctx.respond(value);
        } catch (e) {
            root._applyEvent({ type: "pamError" });
            root._invalidatePam(false);
        } finally {
            value = "";
        }
    }

    function escape() {
        if (!root.sessionSecure) return;
        root._applyResult(PamMachine.transition(root.model, { type: "escape" }));
    }

    function retry() {
        if (!root.sessionSecure) return;
        if (root.state !== "Unavailable" && root.state !== "LockedOut") return;
        root._applyResult(PamMachine.transition(root.model, { type: "retry" }));
    }

    function _releaseLock() {
        if (!root.locked) return;
        // Release immediately: no animation delay on successful authentication.
        root.locked = false;
        root.sessionSecure = false;
        root.draft = "";
        root._invalidatePam(false);
        try {
            Quickshell.execDetached(["loginctl", "unlock-session"]);
        } catch (e) {
            // Best-effort logind hint; the lock protocol does not depend on it.
        }
    }

    Component {
        id: pamComponent
        PamContext {
            config: "aether-lock"
        }
    }

    FileView {
        id: cacheReader
        blockAllReads: true
        blockLoading: true
        printErrors: false
    }
}
