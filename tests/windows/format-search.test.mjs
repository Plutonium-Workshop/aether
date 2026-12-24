import { test } from "node:test";
import assert from "node:assert/strict";
import { createRequire } from "node:module";

const require = createRequire(import.meta.url);
const Format = require("../../shell/core/lib/Format.js");
const Search = require("../../shell/core/lib/Search.js");
const Clipboard = require("../../shell/core/lib/Clipboard.js");

test("clock parts handle 24-hour and 12-hour boundaries", () => {
    assert.deepEqual(Format.clockParts(0, 5, true), { time: "00:05", period: "" });
    assert.deepEqual(Format.clockParts(21, 47, true), { time: "21:47", period: "" });
    assert.deepEqual(Format.clockParts(0, 5, false), { time: "12:05", period: "AM" });
    assert.deepEqual(Format.clockParts(12, 0, false), { time: "12:00", period: "PM" });
    assert.deepEqual(Format.clockParts(23, 59, false), { time: "11:59", period: "PM" });
    assert.deepEqual(Format.clockParts(9, 3, false), { time: "9:03", period: "AM" });
});

test("battery, duration and percent formatting", () => {
    assert.equal(Format.formatDuration(0), "0:00");
    assert.equal(Format.formatDuration(65), "1:05");
    assert.equal(Format.formatDuration(3723), "1:02:03");
    assert.equal(Format.formatPercent(0.426), "43%");
    assert.equal(Format.formatPercent(NaN), "");
    assert.equal(Format.lockBatteryLine(96, "Discharging"), "96% battery");
    assert.equal(Format.lockBatteryLine(96, "Charging"), "Charging · 96%");
    assert.equal(Format.lockBatteryLine(null, "Charging"), "");
    assert.equal(Format.batteryIcon(96, false), "battery-full");
    assert.equal(Format.batteryIcon(20, true), "battery-charging");
    assert.equal(Format.batteryIcon(20, false), "battery-low");
    assert.equal(Format.formatMinutes(3660), "1 h 1 min");
    assert.equal(Format.formatMinutes(7200), "2 h");
});

test("fuzzy search ranks exact and prefix matches above loose subsequences", () => {
    assert.ok(Search.scoreText("fire", "Firefox") > Search.scoreText("fire", "Falkon Remote"));
    assert.equal(Search.scoreText("zzz", "Firefox"), -1);
    assert.ok(Search.scoreText("ffx", "Firefox") > 0);
    assert.equal(Search.scoreText("", "anything"), 0);
});

test("launcher search filters, sorts favorites and recents, and copies entries", () => {
    const apps = [
        { id: "firefox.desktop", name: "Firefox", comment: "Web browser", keywords: ["browser", "internet"] },
        { id: "files.desktop", name: "Files", genericName: "File Manager", comment: "Access files" },
        { id: "terminal.desktop", name: "Terminal", comment: "Command line" },
        { id: "hidden.desktop", name: "Hidden", noDisplay: true }
    ];
    const empty = Search.searchApps(apps, "", ["terminal.desktop"], ["firefox.desktop"]);
    assert.deepEqual(empty.map(e => e.id), ["terminal.desktop", "firefox.desktop", "files.desktop"]);
    const term = Search.searchApps(apps, "file", [], []);
    assert.equal(term[0].id, "files.desktop");
    assert.ok(term.every(e => e.id !== "hidden.desktop"));
    assert.ok(term.every(e => !("matchScore" in apps.find(a => a.id === e.id))));
    const web = Search.searchApps(apps, "internet", [], []);
    assert.equal(web[0].id, "firefox.desktop");
});

test("clipboard list parser detects text and binary images", () => {
    const output = [
        "41\t[[ binary data 123 KiB png 1920x1080 ]]",
        "40\thello world",
        "39\tmulti word   text",
        "bad line",
        "38\t[[ binary data 4 bytes ]]"
    ].join("\n");
    const items = Clipboard.parseList(output);
    assert.deepEqual(items.map(i => i.id), [41, 40, 39, 38]);
    assert.equal(items[0].isImage, true);
    assert.equal(items[0].label, "Image");
    assert.equal(items[1].isImage, false);
    assert.equal(items[1].label, "hello world");
    assert.equal(items[3].isBinary, true);
    assert.equal(items[3].isImage, false);
    assert.equal(Clipboard.filterItems(items, "world").length, 1);
    assert.equal(Clipboard.limitItems(items, 2).length, 2);
    assert.equal(Clipboard.oneLine("a".repeat(200), 20).length, 20);
});
