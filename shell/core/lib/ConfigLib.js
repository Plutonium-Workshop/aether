// Pure configuration merge, migration and validation. Node-testable; no Qt imports.

var CURRENT_SCHEMA_VERSION = 1;

function isPlainObject(v) {
    return v !== null && typeof v === "object" && !Array.isArray(v);
}

function clone(v) {
    if (v === undefined) return undefined;
    return JSON.parse(JSON.stringify(v));
}

var PATH_RULES = {
    "appearance.theme": { type: "string", minLength: 1, maxLength: 80 },
    "appearance.wallpaper": { type: "string" },
    "appearance.wallpaperFit": { enum: ["fill", "fit", "center"] },
    "appearance.surfaceOpacity": { type: "number", min: 0.85, max: 1.0 },
    "typography.uiFamily": { type: "string", minLength: 1, maxLength: 80 },
    "typography.monoFamily": { type: "string", minLength: 1, maxLength: 80 },
    "typography.displayFamily": { type: "string", minLength: 1, maxLength: 80 },
    "typography.scale": { type: "number", min: 0.85, max: 1.25 },
    "desktop.barModules": { type: "moduleArray" },
    "desktop.showSeconds": { type: "boolean" },
    "desktop.launcherRecentCount": { type: "integer", min: 0, max: 20 },
    "desktop.launcherFavorites": { type: "stringArray", maxItems: 40 },
    "lock.use24Hour": { type: "boolean" },
    "lock.showSeconds": { type: "boolean" },
    "lock.dateFormat": { type: "string", minLength: 1, maxLength: 60 },
    "lock.clockScale": { type: "number", min: 0.85, max: 1.15 },
    "lock.wallpaperSource": { enum: ["theme", "custom"] },
    "lock.wallpaper": { type: "string" },
    "lock.dim": { type: "number", min: 0.0, max: 0.3 },
    "lock.optionalInfo.battery": { type: "boolean" },
    "system.notificationPreviews": { type: "boolean" },
    "system.doNotDisturb": { type: "boolean" },
    "system.clipboardEnabled": { type: "boolean" },
    "system.clipboardLimit": { type: "integer", min: 5, max: 500 },
    "system.clipboardClearOnLogout": { type: "boolean" },
    "system.nightLightTemperature": { type: "integer", min: 2500, max: 6500 }
};
var ACCENT_MODES = ["frost", "signal", "dynamic"];

function validateValue(path, value, rule) {
    if (!rule) return { ok: true, value: value };
    if (rule.enum) {
        return rule.enum.indexOf(value) >= 0 ? { ok: true, value: value } : { ok: false };
    }
    if (rule.type === "string") {
        if (typeof value !== "string") return { ok: false };
        if (rule.minLength !== undefined && value.length < rule.minLength) return { ok: false };
        if (rule.maxLength !== undefined && value.length > rule.maxLength) return { ok: false };
        return { ok: true, value: value };
    }
    if (rule.type === "boolean") {
        return typeof value === "boolean" ? { ok: true, value: value } : { ok: false };
    }
    if (rule.type === "number" || rule.type === "integer") {
        if (typeof value !== "number" || !isFinite(value)) return { ok: false };
        if (rule.type === "integer" && Math.floor(value) !== value) return { ok: false };
        if (rule.min !== undefined && value < rule.min) return { ok: false };
        if (rule.max !== undefined && value > rule.max) return { ok: false };
        return { ok: true, value: value };
    }
    if (rule.type === "moduleArray") {
        if (!Array.isArray(value)) return { ok: false };
        var allowed = ["workspaces", "clock", "status"];
        var out = [];
        for (var i = 0; i < value.length; i++) {
            if (typeof value[i] === "string" && allowed.indexOf(value[i]) >= 0 && out.indexOf(value[i]) < 0) out.push(value[i]);
        }
        return { ok: true, value: out };
    }
    if (rule.type === "stringArray") {
        if (!Array.isArray(value)) return { ok: false };
        var items = [];
        for (var j = 0; j < value.length; j++) {
            if (typeof value[j] === "string" && value[j].length >= 1 && value[j].length <= 200) items.push(value[j]);
            if (rule.maxItems && items.length >= rule.maxItems) break;
        }
        return { ok: true, value: items };
    }
    return { ok: true, value: value };
}

function validateGroup(path, defaults, raw, warnings, allowUnknown) {
    var out = {};
    if (allowUnknown && isPlainObject(raw)) {
        for (var uk in raw) {
            if (!(uk in defaults)) out[uk] = clone(raw[uk]);
        }
    }
    for (var key in defaults) {
        var subPath = path ? path + "." + key : key;
        var defVal = defaults[key];
        if (isPlainObject(defVal)) {
            if (isPlainObject(raw) && isPlainObject(raw[key])) {
                out[key] = validateGroup(subPath, defVal, raw[key], warnings, true);
            } else if (isPlainObject(raw) && raw[key] !== undefined) {
                warnings.push(subPath + " must be an object; using defaults for this section.");
                out[key] = clone(defVal);
            } else {
                out[key] = clone(defVal);
            }
            continue;
        }
        if (!isPlainObject(raw) || raw[key] === undefined) {
            out[key] = clone(defVal);
            continue;
        }
        var rule = PATH_RULES[subPath];
        if (subPath === "appearance.accentMode") rule = { enum: ACCENT_MODES };
        if (!rule) {
            // Known group with a new key in defaults: accept same-type values.
            if (typeof raw[key] === typeof defVal) out[key] = clone(raw[key]);
            else out[key] = clone(defVal);
            continue;
        }
        var res = validateValue(subPath, raw[key], rule);
        if (res.ok) {
            out[key] = res.value;
        } else {
            warnings.push(subPath + " has an invalid value; using the default.");
            out[key] = clone(defVal);
        }
    }
    return out;
}

function migrate(raw) {
    var warnings = [];
    var out = isPlainObject(raw) ? clone(raw) : {};
    var version = isPlainObject(out) && Number.isInteger(out.schemaVersion) ? out.schemaVersion : 0;
    if (!isPlainObject(raw)) {
        warnings.push("Configuration root is not an object; using defaults.");
    }
    if (version > CURRENT_SCHEMA_VERSION) {
        warnings.push("Configuration was written by a newer Aether version; unknown keys are preserved.");
        return { config: out, warnings: warnings, valid: false, future: true };
    }
    if (version < 1) {
        // Version 0 was the unversioned first-run shape. No key renames yet.
        if (isPlainObject(out)) out.schemaVersion = 1;
    }
    return { config: out, warnings: warnings, valid: isPlainObject(raw), future: false };
}

// Returns a normalized configuration plus visible warnings.
// Unknown keys inside known groups and at the root are preserved.
function validateConfig(defaults, raw) {
    var migrated = migrate(raw);
    var warnings = migrated.warnings.slice();
    if (migrated.future) {
        // Do not rewrite a future config; use defaults in memory with a warning.
        return { config: clone(defaults), warnings: warnings, valid: false, future: true };
    }
    var source = migrated.config;
    var out = validateGroup("", defaults, source, warnings, true);
    out.schemaVersion = CURRENT_SCHEMA_VERSION;
    return { config: out, warnings: warnings, valid: warnings.length === 0, future: false };
}

function stringify(config) {
    return JSON.stringify(config, null, 2) + "\n";
}

if (typeof module !== "undefined" && module.exports) {
    module.exports = {
        CURRENT_SCHEMA_VERSION: CURRENT_SCHEMA_VERSION,
        validateConfig: validateConfig,
        migrate: migrate,
        validateValue: validateValue,
        stringify: stringify,
        clone: clone
    };
}
