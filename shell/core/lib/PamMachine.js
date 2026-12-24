// Pure lock-screen PAM conversation state machine.
// LockService applies these transitions and performs the returned effects.
// No credential value is ever passed into this module.

var GENERIC_FAIL = "Incorrect password. Try again.";
var UNAVAILABLE = "Authentication is unavailable. Check the PAM configuration.";
var MAXTRIES = "Too many attempts. Authentication is locked by PAM policy.";
var EMPTY_PASSWORD = "Enter your password.";

function initial() {
    return {
        state: "Starting",
        prompt: "Enter password",
        promptVisible: false,
        promptReady: false,
        errorText: "",
        infoText: "",
        lastPamError: ""
    };
}

function copyModel(m) {
    return {
        state: m.state,
        prompt: m.prompt,
        promptVisible: !!m.promptVisible,
        promptReady: !!m.promptReady,
        errorText: m.errorText || "",
        infoText: m.infoText || "",
        lastPamError: m.lastPamError || ""
    };
}

function stripTrailingColon(text) {
    return String(text || "").trim().replace(/:\s*$/, "").trim();
}

function statusLine(m) {
    if (m.errorText) return m.errorText;
    if (m.state === "Authenticating") return m.infoText || "Checking…";
    if (m.state === "LockedOut" || m.state === "Unavailable") return m.errorText;
    return m.infoText || "Locked";
}

function inputEnabled(m) {
    return m.promptReady && (m.state === "WaitingForInput" || m.state === "Failed");
}

function transition(model, event) {
    var m = copyModel(model || initial());
    var effects = { clearDraft: false, startPam: false, abortPam: false, releaseLock: false };
    var type = event && event.type ? event.type : "";

    if (type === "secure") {
        if (m.state === "Starting") effects.startPam = true;
        return { model: m, effects: effects };
    }

    if (type === "startFailed") {
        m.state = "Unavailable";
        m.promptReady = false;
        m.errorText = UNAVAILABLE;
        m.infoText = "";
        m.lastPamError = "";
        effects.clearDraft = true;
        return { model: m, effects: effects };
    }

    if (type === "pamMessage") {
        var text = String(event.text || "").trim();
        if (event.isError && text) m.lastPamError = text;
        if (event.required) {
            var prompt = stripTrailingColon(text);
            if (prompt) m.prompt = prompt;
            m.promptVisible = !!event.visible;
            m.promptReady = true;
            if (m.state === "Starting" || m.state === "Authenticating") {
                m.state = "WaitingForInput";
                if (m.state === "WaitingForInput" && m.errorText === EMPTY_PASSWORD) m.errorText = "";
            }
            // Failed keeps its error text until the user types.
            return { model: m, effects: effects };
        }
        if (text) {
            m.infoText = text;
            if (event.isError) m.errorText = text;
        }
        return { model: m, effects: effects };
    }

    if (type === "typing") {
        if (!event.nonEmpty) return { model: m, effects: effects };
        if (m.state === "Failed") {
            m.state = "WaitingForInput";
            m.errorText = "";
        } else if (m.state === "WaitingForInput" && m.errorText) {
            m.errorText = "";
        }
        return { model: m, effects: effects };
    }

    if (type === "submit") {
        if (!event.nonEmpty) return { model: m, effects: effects };
        if (!m.promptReady || (m.state !== "WaitingForInput" && m.state !== "Failed")) {
            return { model: m, effects: effects };
        }
        m.state = "Authenticating";
        m.promptReady = false;
        m.errorText = "";
        m.infoText = "";
        effects.clearDraft = true;
        return { model: m, effects: effects };
    }

    if (type === "emptySubmit") {
        if (m.promptReady && (m.state === "WaitingForInput" || m.state === "Failed")) {
            m.errorText = m.promptVisible ? "" : EMPTY_PASSWORD;
        }
        return { model: m, effects: effects };
    }

    if (type === "completed") {
        var result = String(event.result || "");
        if (result === "Error") {
            // error() is always followed by completed(Error); ignore the pair once unavail.
            if (m.state === "Unavailable") return { model: m, effects: effects };
            m.state = "Unavailable";
            m.promptReady = false;
            m.errorText = UNAVAILABLE;
            m.infoText = "";
            m.lastPamError = "";
            effects.clearDraft = true;
            return { model: m, effects: effects };
        }
        // Success, Failed and MaxTries are only valid for a response in flight.
        if (m.state !== "Authenticating") return { model: m, effects: effects };
        if (result === "Success") {
            m.state = "Success";
            m.promptReady = false;
            m.errorText = "";
            m.infoText = "";
            effects.clearDraft = true;
            effects.releaseLock = true;
            return { model: m, effects: effects };
        }
        if (result === "Failed") {
            m.state = "Failed";
            m.promptReady = false;
            m.errorText = m.lastPamError || GENERIC_FAIL;
            m.lastPamError = "";
            m.infoText = "";
            effects.clearDraft = true;
            effects.startPam = true;
            return { model: m, effects: effects };
        }
        if (result === "MaxTries") {
            m.state = "LockedOut";
            m.promptReady = false;
            m.errorText = m.lastPamError || MAXTRIES;
            m.lastPamError = "";
            m.infoText = "";
            effects.clearDraft = true;
            return { model: m, effects: effects };
        }
        return { model: m, effects: effects };
    }

    if (type === "pamError") {
        m.state = "Unavailable";
        m.promptReady = false;
        m.errorText = UNAVAILABLE;
        m.infoText = "";
        m.lastPamError = "";
        effects.clearDraft = true;
        return { model: m, effects: effects };
    }

    if (type === "escape") {
        if (m.state === "Authenticating") {
            m.state = "Starting";
            m.promptReady = false;
            m.errorText = "";
            m.infoText = "";
            m.lastPamError = "";
            effects.clearDraft = true;
            effects.abortPam = true;
            effects.startPam = true;
            return { model: m, effects: effects };
        }
        effects.clearDraft = true;
        return { model: m, effects: effects };
    }

    if (type === "retry") {
        if (m.state === "Unavailable" || m.state === "LockedOut") {
            m.state = "Starting";
            m.promptReady = false;
            m.errorText = "";
            m.infoText = "";
            m.lastPamError = "";
            effects.clearDraft = true;
            effects.startPam = true;
        }
        return { model: m, effects: effects };
    }

    return { model: m, effects: effects };
}

if (typeof module !== "undefined" && module.exports) {
    module.exports = {
        GENERIC_FAIL: GENERIC_FAIL,
        UNAVAILABLE: UNAVAILABLE,
        MAXTRIES: MAXTRIES,
        EMPTY_PASSWORD: EMPTY_PASSWORD,
        initial: initial,
        transition: transition,
        statusLine: statusLine,
        inputEnabled: inputEnabled
    };
}
