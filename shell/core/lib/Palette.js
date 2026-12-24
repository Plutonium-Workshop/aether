// Pure color math shared by the Theme singleton, WallpaperService and Node tests.
// No Qt imports, no side effects at load time.

var SURFACE_BASE = "#15191F";
var SURFACE_HIGH = "#1C2129";
var FROST = {
    primary: "#A8CEFF",
    on: "#0B1B2B",
    container: "#23364D",
    onContainer: "#D6E7FF",
    secondary: "#B9C8D9",
    focus: "#B8D8FF"
};
var SIGNAL = {
    primary: "#FF5C5C",
    on: "#2A0808",
    container: "#4A1F24",
    onContainer: "#FFDADA",
    secondary: "#FFC6C6",
    focus: "#FF5C5C"
};

function clamp(value, min, max) {
    return Math.min(max, Math.max(min, value));
}

function hexToRgb(hex) {
    if (typeof hex !== "string") return null;
    var h = hex.trim().replace(/^#/, "");
    if (h.length === 3) h = h[0] + h[0] + h[1] + h[1] + h[2] + h[2];
    if (!/^[0-9a-fA-F]{6}$/.test(h)) return null;
    return {
        r: parseInt(h.slice(0, 2), 16) / 255,
        g: parseInt(h.slice(2, 4), 16) / 255,
        b: parseInt(h.slice(4, 6), 16) / 255
    };
}

function toHexChannel(v) {
    var n = Math.round(clamp(v, 0, 1) * 255);
    var s = n.toString(16).toUpperCase();
    return s.length < 2 ? "0" + s : s;
}

function rgbToHex(rgb) {
    return "#" + toHexChannel(rgb.r) + toHexChannel(rgb.g) + toHexChannel(rgb.b);
}

function srgbToLinear(c) {
    return c <= 0.04045 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4);
}

function linearToSrgb(c) {
    return c <= 0.0031308 ? 12.92 * c : 1.055 * Math.pow(c, 1 / 2.4) - 0.055;
}

function relativeLuminance(hex) {
    var rgb = typeof hex === "string" ? hexToRgb(hex) : hex;
    if (!rgb) return NaN;
    return 0.2126 * srgbToLinear(rgb.r) + 0.7152 * srgbToLinear(rgb.g) + 0.0722 * srgbToLinear(rgb.b);
}

function contrastRatio(a, b) {
    var la = relativeLuminance(a);
    var lb = relativeLuminance(b);
    if (isNaN(la) || isNaN(lb)) return 0;
    var hi = Math.max(la, lb);
    var lo = Math.min(la, lb);
    return (hi + 0.05) / (lo + 0.05);
}

function rgbToOklch(rgb) {
    var r = srgbToLinear(rgb.r);
    var g = srgbToLinear(rgb.g);
    var b = srgbToLinear(rgb.b);
    var l = 0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b;
    var m = 0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b;
    var s = 0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b;
    var l_ = Math.cbrt(l);
    var m_ = Math.cbrt(m);
    var s_ = Math.cbrt(s);
    var L = 0.2104542553 * l_ + 0.7936177850 * m_ - 0.0040720468 * s_;
    var a = 1.9779984951 * l_ - 2.4285922050 * m_ + 0.4505937099 * s_;
    var b2 = 0.0259040371 * l_ + 0.7827717662 * m_ - 0.8086757660 * s_;
    var C = Math.sqrt(a * a + b2 * b2);
    var h = Math.atan2(b2, a) * 180 / Math.PI;
    if (h < 0) h += 360;
    return { l: L, c: C, h: h };
}

function oklchToLinearRgb(l, c, h) {
    var hr = h * Math.PI / 180;
    var a = c * Math.cos(hr);
    var b = c * Math.sin(hr);
    var l_ = l + 0.3963377774 * a + 0.2158037573 * b;
    var m_ = l - 0.1055613458 * a - 0.0638541728 * b;
    var s_ = l - 0.0894841775 * a - 1.2914855480 * b;
    var l3 = l_ * l_ * l_;
    var m3 = m_ * m_ * m_;
    var s3 = s_ * s_ * s_;
    return {
        r: 4.0767416621 * l3 - 3.3077115913 * m3 + 0.2309699292 * s3,
        g: -1.2684380046 * l3 + 2.6097574011 * m3 - 0.3413193965 * s3,
        b: -0.0041960863 * l3 - 0.7034186147 * m3 + 1.7076147010 * s3
    };
}

function inGamut(lin) {
    var eps = 0.0005;
    return lin.r >= -eps && lin.r <= 1 + eps && lin.g >= -eps && lin.g <= 1 + eps && lin.b >= -eps && lin.b <= 1 + eps;
}

function linearToRgb(lin) {
    return {
        r: clamp(linearToSrgb(clamp(lin.r, 0, 1)), 0, 1),
        g: clamp(linearToSrgb(clamp(lin.g, 0, 1)), 0, 1),
        b: clamp(linearToSrgb(clamp(lin.b, 0, 1)), 0, 1)
    };
}

function oklchToRgb(l, c, h) {
    return linearToRgb(oklchToLinearRgb(l, c, h));
}

// Reduce chroma until the color fits the sRGB gamut.
function fitOklchToGamut(l, c, h) {
    var cc = c;
    var lin = oklchToLinearRgb(l, cc, h);
    var guard = 0;
    while (!inGamut(lin) && cc > 0 && guard < 300) {
        cc = Math.max(0, cc - 0.001);
        lin = oklchToLinearRgb(l, cc, h);
        guard += 1;
    }
    return { rgb: linearToRgb(lin), c: cc };
}

function isErrorHue(h) {
    // Red-orange band around the fixed error hue (~25 degrees OKLCH).
    return h >= 12 && h <= 48;
}

var DYNAMIC_L_BAND = [0.80, 0.84];
var DYNAMIC_C_BAND = [0.08, 0.13];

// Build a contrast-guarded accent palette from prevalent wallpaper colors.
// Returns null when no candidate qualifies; the caller then keeps Frost.
function buildDynamicAccent(candidateHexes) {
    if (!Array.isArray(candidateHexes) || candidateHexes.length === 0) return null;
    var best = null;
    for (var i = 0; i < candidateHexes.length; i++) {
        var rgb = hexToRgb(candidateHexes[i]);
        if (!rgb) continue;
        var lch = rgbToOklch(rgb);
        if (lch.l < 0.28 || lch.l > 0.88) continue;      // near-black / near-white
        if (lch.c < 0.035) continue;                      // near-gray
        if (isErrorHue(lch.h)) continue;                  // keep red for error/signal
        var score = lch.c * (1 - Math.abs(lch.l - 0.68) * 1.1);
        if (!best || score > best.score) {
            best = { lch: lch, score: score };
        }
    }
    if (!best) return null;
    var hue = best.lch.h;
    var chroma = clamp(best.lch.c, DYNAMIC_C_BAND[0], DYNAMIC_C_BAND[1]);
    var trials = [DYNAMIC_L_BAND[1], 0.82, DYNAMIC_L_BAND[0], 0.78];
    for (var t = 0; t < trials.length; t++) {
        var L = trials[t];
        var fitted = fitOklchToGamut(L, chroma, hue);
        if (fitted.c < 0.07) continue;
        var primary = rgbToHex(fitted.rgb);
        var on = rgbToHex(oklchToRgb(0.17, Math.min(fitted.c, 0.05), hue));
        var container = rgbToHex(fitOklchToGamut(0.30, Math.min(fitted.c, 0.07), hue).rgb);
        var onContainer = rgbToHex(fitOklchToGamut(0.92, Math.min(fitted.c, 0.045), hue).rgb);
        var secondary = rgbToHex(fitOklchToGamut(0.82, 0.03, hue).rgb);
        if (contrastRatio(primary, SURFACE_BASE) < 4.5) continue;
        if (contrastRatio(on, primary) < 4.5) continue;
        if (contrastRatio(primary, SURFACE_BASE) < 3.0) continue;
        if (contrastRatio(onContainer, container) < 4.5) continue;
        return {
            primary: primary,
            on: on,
            container: container,
            onContainer: onContainer,
            secondary: secondary,
            focus: primary
        };
    }
    return null;
}

function accentForMode(mode, dynamicPalette) {
    if (mode === "signal") return SIGNAL;
    if (mode === "dynamic" && dynamicPalette && dynamicPalette.primary) return dynamicPalette;
    return FROST;
}

// WCAG contrast guard for a palette against the fixed charcoal surfaces.
function verifyAccent(palette) {
    var failures = [];
    if (contrastRatio(palette.primary, SURFACE_BASE) < 4.5) failures.push("accent.primary on surface.base");
    if (contrastRatio(palette.on, palette.primary) < 4.5) failures.push("accent.on on accent.primary");
    if (contrastRatio(palette.secondary, SURFACE_BASE) < 4.5) failures.push("accent.secondary on surface.base");
    if (palette.focus && contrastRatio(palette.focus, SURFACE_HIGH) < 3.0) failures.push("focus on surface.high");
    if (palette.onContainer && palette.container && contrastRatio(palette.onContainer, palette.container) < 4.5) failures.push("accent.onContainer on accent.container");
    return { ok: failures.length === 0, failures: failures };
}

if (typeof module !== "undefined" && module.exports) {
    module.exports = {
        SURFACE_BASE: SURFACE_BASE,
        SURFACE_HIGH: SURFACE_HIGH,
        FROST: FROST,
        SIGNAL: SIGNAL,
        clamp: clamp,
        hexToRgb: hexToRgb,
        rgbToHex: rgbToHex,
        relativeLuminance: relativeLuminance,
        contrastRatio: contrastRatio,
        rgbToOklch: rgbToOklch,
        oklchToRgb: oklchToRgb,
        buildDynamicAccent: buildDynamicAccent,
        accentForMode: accentForMode,
        verifyAccent: verifyAccent
    };
}
