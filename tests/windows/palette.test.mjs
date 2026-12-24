import { test } from "node:test";
import assert from "node:assert/strict";
import { createRequire } from "node:module";

const require = createRequire(import.meta.url);
const Palette = require("../../shell/core/lib/Palette.js");
const theme = require("../../themes/default/theme.json");
const signal = require("../../themes/presets/signal.json");

test("documented contrast pairs match the design system", () => {
    const pairs = [
        [theme.text.primary, theme.surfaces.base, 15.37],
        [theme.text.primary, theme.surfaces.high, 14.09],
        [theme.text.secondary, theme.surfaces.base, 10.28],
        [theme.text.muted, theme.surfaces.base, 5.84],
        [theme.text.muted, theme.surfaces.high, 5.35],
        [theme.text.muted, theme.surfaces.highest, 4.71],
        [theme.outline.strong, theme.surfaces.base, 3.83],
        [theme.outline.focus, theme.surfaces.base, 12.01],
        [theme.status.error, theme.surfaces.base, 6.98],
        [theme.status.warning, theme.surfaces.base, 10.74],
        [theme.status.success, theme.surfaces.base, 10.13],
        [theme.status.signal, theme.surfaces.base, 5.83],
        ["#A8CEFF", theme.surfaces.base, 10.87],
        ["#0B1B2B", "#A8CEFF", 10.73],
        ["#D6E7FF", "#23364D", 9.81]
    ];
    for (const [fg, bg, expected] of pairs) {
        const actual = Palette.contrastRatio(fg, bg);
        assert.ok(Math.abs(actual - expected) < 0.02, `${fg} on ${bg}: ${actual} vs ${expected}`);
    }
});

test("fixed accent presets pass the contrast guard", () => {
    assert.equal(Palette.verifyAccent(Palette.FROST).ok, true, Palette.verifyAccent(Palette.FROST).failures.join(", "));
    const sig = { ...signal.accent };
    assert.equal(Palette.verifyAccent(sig).ok, true, Palette.verifyAccent(sig).failures.join(", "));
});

test("worst-case lock veil contrast claims stay valid", () => {
    // White wallpaper under 0.26 base scrim + 0.62 reading veil ~= #4D4E50.
    const worst = "#4D4E50";
    assert.ok(Palette.contrastRatio("#F5F2EC", worst) > 7.4);
    assert.ok(Palette.contrastRatio("#D2D5DA", worst) > 5.6);
    assert.ok(Palette.contrastRatio("#FFB4B4", worst) > 4.9);
    assert.ok(Palette.contrastRatio("#A8CEFF", worst) > 5.1);
    const field = "#252628";
    assert.ok(Palette.contrastRatio("#F5F2EC", field) > 13.5);
    assert.ok(Palette.contrastRatio("#D2D5DA", field) > 10.2);
    assert.ok(Palette.contrastRatio("#FFB4B4", field) > 8.9);
});

test("dynamic accent is derived, bounded and contrast-checked", () => {
    const pal = Palette.buildDynamicAccent(["#3A6EA5", "#D9E2EC", "#101010"]);
    assert.ok(pal, "blue wallpaper should yield an accent");
    assert.ok(Palette.verifyAccent(pal).ok, Palette.verifyAccent(pal).failures.join(", "));
    assert.ok(Palette.contrastRatio(pal.primary, "#15191F") >= 4.5);
    assert.ok(Palette.contrastRatio(pal.on, pal.primary) >= 4.5);
    const lch = Palette.rgbToOklch(Palette.hexToRgb(pal.primary));
    assert.ok(lch.l >= 0.77 && lch.l <= 0.85, `lightness ${lch.l}`);
    assert.ok(lch.c >= 0.06 && lch.c <= 0.14, `chroma ${lch.c}`);
    // hue preserved around the source blue
    const sourceHue = Palette.rgbToOklch(Palette.hexToRgb("#3A6EA5")).h;
    assert.ok(Math.abs(lch.h - sourceHue) < 6, `hue ${lch.h} vs ${sourceHue}`);
});

test("dynamic accent rejects monochrome and error-red wallpapers", () => {
    assert.equal(Palette.buildDynamicAccent(["#000000", "#FFFFFF", "#777777", "#101010"]), null);
    assert.equal(Palette.buildDynamicAccent(["#D13B3B", "#FF4A3A", "#8B1E1E"]), null);
    assert.equal(Palette.accentForMode("dynamic", null).primary, Palette.FROST.primary);
    assert.equal(Palette.accentForMode("signal", null).primary, Palette.SIGNAL.primary);
});

test("hex conversion round-trips", () => {
    const rgb = Palette.hexToRgb("#A8CEFF");
    assert.equal(Palette.rgbToHex(rgb), "#A8CEFF");
    assert.equal(Palette.hexToRgb("#GGGGGG"), null);
    assert.equal(Palette.rgbToHex(Palette.hexToRgb("#abc")), "#AABBCC");
});
