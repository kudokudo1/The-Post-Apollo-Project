"use strict";
const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");

const root = path.resolve(__dirname, "../..");
const read = p => fs.readFileSync(path.join(root, p), "utf8");
const ctx = vm.createContext({});
vm.runInContext(read("widgets/weather/StationChassisSizePolicy.js")
    .replace(".pragma library", ""), ctx);
const station = read("widgets/weather/WeatherStationW.qml");

test("Weather chassis has exactly four manually stepped levels", () => {
    const names = ["compact", "medium", "large", "fullscreen"];
    assert.deepEqual(Array.from(ctx.levels), names);
    for (let i = 0; i < names.length; i++) {
        assert.equal(ctx.step(names[i], 1), names[Math.min(i + 1, 3)]);
        assert.equal(ctx.step(names[i], -1), names[Math.max(i - 1, 0)]);
    }
    assert.equal(ctx.step("unexpected", -1), "compact");
});
test("original 1000x700 compact frame stays exact", () => {
    const f = (mode, right) => ({...ctx.frame(mode, 2560, 1440, 9, 8, right)});
    assert.deepEqual(f("compact", 20), {width: 1000, height: 700});
    assert.deepEqual(f("medium", 20), {width: 1200, height: 850});
    assert.deepEqual(f("large", 20), {width: 1500, height: 1030});
    assert.deepEqual(f("fullscreen", 0), {width: 2560, height: 1423});
});
test("smaller outputs clamp all steps safely", () => {
    for (const level of Array.from(ctx.levels)) {
        const r = ctx.frame(level, 1360, 768, 9, 8,
                            level === "fullscreen" ? 0 : 20);
        assert.ok(r.width >= 1 && r.width <= 1360);
        assert.ok(r.height >= 1 && r.height <= 751);
    }
    assert.deepEqual({...ctx.frame("compact", 500, 300, 9, 8, 20)},
                     {width: 480, height: 283});
});
test("header arrows resize the one existing panel and preserve Kitty cutout geometry", () => {
    const required = [
        'property string chassisLevel: "compact"',
        'sizeTicks.find(tick => tick > sizeTick)',
        'sizeTicks.slice().reverse().find(tick => tick < sizeTick)',
        'managed: true',
        'tesseractResizeParent: true',
        'tesseractResizeProgress: weatherStation.sizeTick',
        'onManagedResizeProgressRequested: tick => weatherStation.requestSizeTick(tick)',
        'ResizeCurve.sample(customSizeTick, sizeStops)',
        'if (!menuOpen || !placement.ready || placement.dimensionLocked || !ResizeCurve.validTick(tick) || tick === sizeTick)',
        'currentSize: weatherStation.chassisLevel',
        'sizeOptions: ChassisSize.levels.map',
        'onManagedSizeRequested: level => weatherStation.requestChassisSize(level)',
        'ChassisSize.levels.indexOf(level) < 0',
        'chassisLevel = level;',
        'managedHeaderExtrasItem: headerActions',
        'stationHeaderHeight: header.height',
        'implicitWidth: menuOpen ? frameWidth + socketLeftGutter + rcaRightGutter : 0',
        'x: stationBackground.x + weatherStation.terminalHoleX',
        'implicitHeight: menuOpen ? frameHeight : 0',
        'width: weatherStation.menuOpen ? weatherStation.frameWidth : 0',
        'height: weatherStation.menuOpen ? weatherStation.frameHeight : 0',
        'width: weatherStation.frameWidth',
        'height: weatherStation.frameHeight',
        'stationRightMargin: weatherStation.chassisRightMargin',
        'stationWidth: stationBackground.width',
        'stationHeight: stationBackground.height',
        'id: terminalChassisCutout',
        'id: subjectNavigator',
        'id: terminalView'
    ];
    for (const text of required) assert.ok(station.includes(text), text);
});

test("shared chrome does not replace the terminal viewport geometry", () => {
    assert.match(station, /id: header\s+anchors.top: parent.top\s+anchors.left: parent.left\s+anchors.right: parent.right\s+height: 62/);
    assert.match(station, /id: stationChrome[\s\S]*?fillVisible: false[\s\S]*?borderVisible: false[\s\S]*?managed: true/);
    assert.match(station, /terminalHoleY: header.height \+ terminalView.visibleBayY/);
    assert.equal((station.match(/anchors.top: header.bottom/g) || []).length, 2);
    assert.doesNotMatch(station, /id: weatherResizeCube/);
    assert.doesNotMatch(station, /managedBodyItem:/);
});
