import { test } from "node:test";
import assert from "node:assert/strict";
import { createRequire } from "node:module";

const require = createRequire(import.meta.url);
const ConfigLib = require("../../shell/core/lib/ConfigLib.js");
const defaults = require("../../config/defaults/config.json");

test("defaults validate with no warnings", () => {
    const result = ConfigLib.validateConfig(defaults, defaults);
    assert.deepEqual(result.warnings, []);
    assert.deepEqual(result.config, defaults);
    assert.equal(result.valid, true);
});

test("missing keys fill from defaults and unknown keys are preserved", () => {
    const raw = {
        schemaVersion: 1,
        appearance: { accentMode: "signal", futureKey: { keep: true } },
        futureTopLevel: [1, 2, 3]
    };
    const result = ConfigLib.validateConfig(defaults, raw);
    assert.equal(result.config.appearance.accentMode, "signal");
    assert.equal(result.config.appearance.wallpaperFit, "fill");
    assert.deepEqual(result.config.appearance.futureKey, { keep: true });
    assert.deepEqual(result.config.futureTopLevel, [1, 2, 3]);
    assert.deepEqual(result.warnings, []);
});

test("invalid types and ranges fall back with visible warnings", () => {
    const raw = JSON.parse(JSON.stringify(defaults));
    raw.appearance.accentMode = "neon";
    raw.appearance.surfaceOpacity = 0.2;
    raw.typography.scale = "big";
    raw.lock.clockScale = 2;
    raw.lock.dim = 0.9;
    raw.system.clipboardLimit = 3.5;
    raw.desktop.showSeconds = "yes";
    const result = ConfigLib.validateConfig(defaults, raw);
    assert.equal(result.config.appearance.accentMode, "frost");
    assert.equal(result.config.appearance.surfaceOpacity, 1.0);
    assert.equal(result.config.typography.scale, 1.0);
    assert.equal(result.config.lock.clockScale, 1.0);
    assert.equal(result.config.lock.dim, 0.0);
    assert.equal(result.config.system.clipboardLimit, 50);
    assert.equal(result.config.desktop.showSeconds, false);
    assert.equal(result.warnings.length, 7);
    assert.equal(result.valid, false);
});

test("bar modules are filtered to the supported set without duplicates", () => {
    const raw = JSON.parse(JSON.stringify(defaults));
    raw.desktop.barModules = ["clock", "bogus", "clock", "status"];
    const result = ConfigLib.validateConfig(defaults, raw);
    assert.deepEqual(result.config.desktop.barModules, ["clock", "status"]);
});

test("schema migration versions the unversioned config", () => {
    const migrated = ConfigLib.migrate({ appearance: { accentMode: "frost" } });
    assert.equal(migrated.config.schemaVersion, 1);
    assert.equal(migrated.valid, true);
    const future = ConfigLib.migrate({ schemaVersion: 99, appearance: { accentMode: "signal" } });
    assert.equal(future.future, true);
    const result = ConfigLib.validateConfig(defaults, { schemaVersion: 99 });
    assert.equal(result.future, true);
    assert.equal(result.config.appearance.accentMode, "frost");
    assert.ok(result.warnings.length > 0);
});

test("non-object roots and malformed input never crash", () => {
    for (const bad of [null, "hello", 42, []]) {
        const result = ConfigLib.validateConfig(defaults, bad);
        assert.deepEqual(result.config, defaults);
        assert.ok(result.warnings.length >= 1);
    }
});

test("serialized config ends with one newline and parses back", () => {
    const text = ConfigLib.stringify(defaults);
    assert.ok(text.endsWith("}\n"));
    assert.deepEqual(JSON.parse(text), defaults);
});
