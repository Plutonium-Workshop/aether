import { test } from "node:test";
import assert from "node:assert/strict";
import { createRequire } from "node:module";

const require = createRequire(import.meta.url);
const Pam = require("../../shell/core/lib/PamMachine.js");

function run(state, events) {
    let model = state;
    let effects = null;
    for (const event of events) {
        const res = Pam.transition(model, event);
        model = res.model;
        effects = res.effects;
    }
    return { model, effects };
}

function ready(state = Pam.initial(), prompt = "Password:", visible = false) {
    return run(state, [
        { type: "secure" },
        { type: "pamMessage", text: prompt, required: true, visible, isError: false }
    ]);
}

test("initial state is Starting and secure starts one PAM conversation", () => {
    const initial = Pam.initial();
    assert.equal(initial.state, "Starting");
    assert.equal(Pam.inputEnabled(initial), false);
    const res = Pam.transition(initial, { type: "secure" });
    assert.equal(res.effects.startPam, true);
    assert.equal(Pam.statusLine(initial), "Locked");
});

test("password prompt enters WaitingForInput and strips a trailing colon", () => {
    const res = ready();
    assert.equal(res.model.state, "WaitingForInput");
    assert.equal(res.model.prompt, "Password");
    assert.equal(res.model.promptReady, true);
    assert.equal(res.model.promptVisible, false);
    assert.equal(Pam.inputEnabled(res.model), true);
    assert.equal(Pam.statusLine(res.model), "Locked");
});

test("submit transitions to Authenticating, clears the draft and blocks input", () => {
    const start = ready().model;
    const res = run(start, [{ type: "typing", nonEmpty: true }, { type: "submit", nonEmpty: true }]);
    assert.equal(res.model.state, "Authenticating");
    assert.equal(res.effects.clearDraft, true);
    assert.equal(res.model.promptReady, false);
    assert.equal(Pam.inputEnabled(res.model), false);
    assert.equal(Pam.statusLine(res.model), "Checking…");
});

test("empty submit never calls respond and shows a password hint", () => {
    const start = ready().model;
    const res = run(start, [{ type: "emptySubmit" }]);
    assert.equal(res.model.state, "WaitingForInput");
    assert.equal(res.model.errorText, "Enter your password.");
    assert.equal(Pam.statusLine(res.model), "Enter your password.");
    const typing = run(res.model, [{ type: "typing", nonEmpty: true }]);
    assert.equal(typing.model.errorText, "");
    const visible = ready(Pam.initial(), "One-time code:", true).model;
    const resVisible = run(visible, [{ type: "emptySubmit" }]);
    assert.equal(resVisible.model.errorText, "");
});

test("Success sets the release latch immediately", () => {
    const authed = run(ready().model, [{ type: "submit", nonEmpty: true }]).model;
    const res = run(authed, [{ type: "completed", result: "Success" }]);
    assert.equal(res.model.state, "Success");
    assert.equal(res.effects.releaseLock, true);
    assert.equal(res.effects.clearDraft, true);
});

test("Failed keeps PAM's message, clears draft and immediately starts a fresh conversation", () => {
    const authed = run(ready().model, [{ type: "submit", nonEmpty: true }]).model;
    const notice = run(authed, [
        { type: "pamMessage", text: "The account is locked due to 3 failed logins", required: false, visible: false, isError: true }
    ]);
    assert.equal(notice.model.lastPamError, "The account is locked due to 3 failed logins");
    const res = run(notice.model, [{ type: "completed", result: "Failed" }]);
    assert.equal(res.model.state, "Failed");
    assert.equal(res.model.errorText, "The account is locked due to 3 failed logins");
    assert.equal(res.effects.startPam, true);
    assert.equal(res.effects.clearDraft, true);
    assert.equal(res.effects.releaseLock, false);
    assert.equal(Pam.statusLine(res.model), "The account is locked due to 3 failed logins");

    // Fresh prompt arrives; the old error stays until the user types.
    const fresh = run(res.model, [{ type: "pamMessage", text: "Password:", required: true, visible: false, isError: false }]);
    assert.equal(fresh.model.state, "Failed");
    assert.equal(fresh.model.promptReady, true);
    assert.equal(fresh.model.errorText, "The account is locked due to 3 failed logins");
    assert.equal(Pam.inputEnabled(fresh.model), true);

    const typed = run(fresh.model, [{ type: "typing", nonEmpty: true }]);
    assert.equal(typed.model.state, "WaitingForInput");
    assert.equal(typed.model.errorText, "");
    assert.equal(Pam.statusLine(typed.model), "Locked");
});

test("Failed without a PAM message shows the generic line", () => {
    const authed = run(ready().model, [{ type: "submit", nonEmpty: true }]).model;
    const res = run(authed, [{ type: "completed", result: "Failed" }]);
    assert.equal(res.model.errorText, Pam.GENERIC_FAIL);
    assert.equal(res.model.state, "Failed");
    assert.equal(res.effects.startPam, true);
});

test("MaxTries locks out without auto-restart until explicit retry", () => {
    const authed = run(ready().model, [{ type: "submit", nonEmpty: true }]).model;
    const res = run(authed, [{ type: "completed", result: "MaxTries" }]);
    assert.equal(res.model.state, "LockedOut");
    assert.equal(res.effects.startPam, false);
    assert.equal(res.effects.releaseLock, false);
    assert.equal(res.model.errorText, Pam.MAXTRIES);
    assert.equal(Pam.inputEnabled(res.model), false);
    // Escape does not restart.
    const esc = run(res.model, [{ type: "escape" }]);
    assert.equal(esc.model.state, "LockedOut");
    assert.equal(esc.effects.startPam, false);
    // Retry starts a fresh conversation.
    const retry = run(esc.model, [{ type: "retry" }]);
    assert.equal(retry.model.state, "Starting");
    assert.equal(retry.effects.startPam, true);
    assert.equal(retry.model.errorText, "");
    const prompted = run(retry.model, [{ type: "pamMessage", text: "Password:", required: true, visible: false, isError: false }]);
    assert.equal(prompted.model.state, "WaitingForInput");
});

test("error() then completed(Error) stays Unavailable and never restarts", () => {
    const authed = run(ready().model, [{ type: "submit", nonEmpty: true }]).model;
    const err = run(authed, [{ type: "pamError" }]);
    assert.equal(err.model.state, "Unavailable");
    assert.equal(err.model.errorText, Pam.UNAVAILABLE);
    assert.equal(err.effects.startPam, false);
    const completed = run(err.model, [{ type: "completed", result: "Error" }]);
    assert.equal(completed.model.state, "Unavailable");
    assert.equal(completed.model.errorText, Pam.UNAVAILABLE);
    assert.equal(completed.effects.startPam, false);
    assert.equal(completed.effects.releaseLock, false);
    const late = run(completed.model, [{ type: "completed", result: "Failed" }]);
    // A real conversation cannot complete after Unavailable; only explicit retry is accepted.
    assert.equal(late.effects.startPam, false);
});

test("completed(Error) without a prior error() enters Unavailable", () => {
    const authed = run(ready().model, [{ type: "submit", nonEmpty: true }]).model;
    const res = run(authed, [{ type: "completed", result: "Error" }]);
    assert.equal(res.model.state, "Unavailable");
    assert.equal(res.model.errorText, Pam.UNAVAILABLE);
    assert.equal(res.model.promptReady, false);
});

test("start failure is Unavailable", () => {
    const res = run(Pam.initial(), [{ type: "startFailed" }]);
    assert.equal(res.model.state, "Unavailable");
    assert.equal(res.model.errorText, Pam.UNAVAILABLE);
    assert.equal(Pam.inputEnabled(res.model), false);
});

test("Escape while authenticating aborts and starts a fresh conversation", () => {
    const authed = run(ready().model, [{ type: "submit", nonEmpty: true }]).model;
    const res = run(authed, [{ type: "escape" }]);
    assert.equal(res.model.state, "Starting");
    assert.equal(res.effects.abortPam, true);
    assert.equal(res.effects.startPam, true);
    assert.equal(res.effects.clearDraft, true);
    assert.equal(res.effects.releaseLock, false);
});

test("Escape while waiting or failed only clears the draft; Failed keeps its error", () => {
    const waiting = ready().model;
    const esc = run(waiting, [{ type: "escape" }]);
    assert.equal(esc.model.state, "WaitingForInput");
    assert.equal(esc.effects.clearDraft, true);
    assert.equal(esc.effects.startPam, false);
    assert.equal(esc.effects.abortPam, false);

    const failed = run(run(waiting, [{ type: "submit", nonEmpty: true }]).model, [{ type: "completed", result: "Failed" }]).model;
    const fresh = run(failed, [{ type: "pamMessage", text: "Password:", required: true, visible: false, isError: false }]).model;
    const escFailed = run(fresh, [{ type: "escape" }]);
    assert.equal(escFailed.model.state, "Failed");
    assert.equal(escFailed.model.errorText, Pam.GENERIC_FAIL);
    assert.equal(escFailed.effects.startPam, false);
});

test("non-secret prompts use visible echo and keep the prompt text", () => {
    const res = ready(Pam.initial(), "Verification code:", true);
    assert.equal(res.model.prompt, "Verification code");
    assert.equal(res.model.promptVisible, true);
    assert.equal(res.model.promptReady, true);
});

test("PAM info messages update status without unlocking or enabling input early", () => {
    const start = ready().model;
    const info = run(start, [{ type: "pamMessage", text: "Insert your security key", required: false, visible: false, isError: false }]);
    assert.equal(info.model.state, "WaitingForInput");
    assert.equal(Pam.statusLine(info.model), "Insert your security key");
    assert.equal(info.model.promptReady, true);
});
