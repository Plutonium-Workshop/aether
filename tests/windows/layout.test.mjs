import { test } from "node:test";
import assert from "node:assert/strict";
import { createRequire } from "node:module";

const require = createRequire(import.meta.url);
const Layout = require("../../shell/core/lib/Layout.js");

test("lock metrics match the documented reference sizes", () => {
    const m = Layout.lockMetrics({ width: 1920, height: 1080, typeScale: 1, clockScale: 1, dateText: "Tuesday, 23 December" });
    assert.equal(m.margin, 64);
    assert.equal(m.groupTop, 324);
    assert.equal(m.clockSize, 157);
    assert.equal(m.authWidth, 380);
    assert.equal(m.uniformVeil, false);
    assert.ok(m.plateauContained);

    const r = Layout.lockMetrics({ width: 800, height: 600, typeScale: 1, clockScale: 1, dateText: "Tuesday, 23 December" });
    assert.equal(r.margin, 40);
    assert.equal(r.clockSize, 76);
    assert.equal(r.groupTop, 180);
    assert.equal(r.uniformVeil, false);

    const w600 = Layout.lockMetrics({ width: 600, height: 800, typeScale: 1, clockScale: 1, dateText: "Tuesday, 23 December" });
    assert.equal(w600.compact, false);
    assert.equal(w600.margin, 40);
    assert.equal(w600.uniformVeil, false, "600px regular keeps the fade when the plateau fits below 80%");
});

test("compact and portrait screens use the uniform veil", () => {
    for (const [width, height] of [[360, 800], [599, 900], [480, 854]]) {
        const m = Layout.lockMetrics({ width, height, typeScale: 1.25, clockScale: 1.15, dateText: "Tuesday, 23 December" });
        assert.equal(m.compact, true);
        assert.equal(m.margin, 24);
        assert.equal(m.uniformVeil, true);
        assert.equal(m.plateauWidth, width);
        assert.ok(m.authWidth <= width - 2 * m.margin);
        assert.ok(m.clockSize >= 24);
    }
});

test("plateau always contains every essential element at maximum scales", () => {
    const widths = [360, 480, 600, 768, 800, 1024, 1200, 1366, 1920, 2560, 3840];
    for (const width of widths) {
        for (const scale of [0.85, 1.0, 1.25]) {
            for (const clockScale of [0.85, 1.0, 1.15]) {
                const m = Layout.lockMetrics({
                    width,
                    height: 1080,
                    typeScale: scale,
                    clockScale,
                    dateText: "Wednesday, 23 September",
                    showSeconds: true,
                    use24Hour: false
                });
                assert.ok(m.plateauContained, `plateau containment at ${width}px, type ${scale}, clock ${clockScale}`);
                if (!m.uniformVeil) {
                    assert.ok(m.margin + m.essentialWidth + 24 <= m.plateauWidth + 0.001);
                    assert.ok(m.plateauWidth < width * 0.80);
                }
                assert.ok(m.authWidth + 2 * m.margin <= width + 0.001);
                assert.ok(m.clockSize <= 176 * 1.15 + 1);
            }
        }
    }
});

test("clock shrinks before crossing 58% of a narrow screen", () => {
    const m = Layout.lockMetrics({
        width: 360,
        height: 800,
        typeScale: 1.25,
        clockScale: 1.15,
        dateText: "Tuesday, 23 December",
        use24Hour: false,
        showSeconds: true
    });
    const approxWidth = 4 * m.clockSize * 0.62 + 12 + m.clockSize * 0.20 * 2.2 + 16 + 2 * m.secondsSize * 0.66;
    assert.ok(approxWidth <= 360 * 0.58 + 1.5, `clock row ${approxWidth} > 58%`);
    assert.equal(m.compact, true);
});

test("veil gradients hit the documented endpoints", () => {
    assert.ok(Math.abs(Layout.baseScrimAlpha(0) - 0.30) < 1e-9);
    assert.ok(Math.abs(Layout.baseScrimAlpha(0.5) - 0.26) < 1e-9);
    assert.ok(Math.abs(Layout.baseScrimAlpha(1) - 0.56) < 1e-9);
    assert.ok(Layout.baseScrimAlpha(0.25) >= 0.26 && Layout.baseScrimAlpha(0.75) <= 0.56);
    assert.equal(Layout.readingVeilAlpha(0, 400, 1200), 0.62);
    assert.equal(Layout.readingVeilAlpha(400, 400, 1200), 0.62);
    assert.equal(Layout.readingVeilAlpha(1200, 400, 1200), 0);
    assert.ok(Math.abs(Layout.readingVeilAlpha(800, 400, 1200) - 0.31) < 1e-9);
    assert.equal(Layout.readingVeilAlpha(100, 1200, 1200), 0.62);
});
