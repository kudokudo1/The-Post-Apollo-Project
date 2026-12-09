"use strict";
const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const vm = require("node:vm");
function policy(name) {
    const scope = {};
    vm.runInNewContext(fs.readFileSync("services/weather/"+name+".js","utf8").replace(/^\.pragma library\s*/m,""),scope);
    return scope;
}
const thermal = policy("WeatherThermalArtworkPolicy");
const dock = policy("WeatherDockPolicy");
test("meniscus uses existing temperature scale and clamps extremes", () => {
    for (const [temp,y] of [[-40,30.6],[-20,30.6],[45,16.9],[110,3.2],[130,3.2]])
        assert.ok(Math.abs(thermal.meniscus(dock.temperatureState(temp,true))-y)<1e-9);
});
test("missing or invalid observations produce an empty vessel", () => {
    for (const state of [null,{},dock.temperatureState(70,false),dock.temperatureState(-999,true),{valid:true,level:NaN},{valid:true,level:2}])
        assert.equal(thermal.meniscus(state),30.6);
});
test("recovered geometry preserves inner bulb and tube coordinates", () => {
    assert.match(thermal.fullLiquidPath(),/^M7\.25 3\.2 H9\.75/);
    assert.match(thermal.fullLiquidPath(),/A3\.65 4\.6 0 0 1 8\.5 30\.6/);
});

test("seven live compositions preserve the exact recovered draw order", () => {
    const dir = "BUILD/assets/weather/w1-candidates/";
    const root = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 144 128" width="144" height="128">';
    const prefix = '<g transform="translate(72 58)"><g transform="scale(2.31) translate(-8.5 -17.5)">';
    for (const id of ["thermometer-preview","heat","heat-extreme","cold","cold-extreme","frost","frost-heavy"]) {
        const original = fs.readFileSync(dir+id+".svg","utf8");
        const [before,after] = original.split(/<path id="liquid-fill"[^>]*\/>/);
        assert.equal(fs.readFileSync(dir+"thermal-live/"+id+"-back.svg","utf8"),
            before.replace(/<!-- Static preview[^>]*-->/,"<!-- Recovered background, live liquid supplied separately. -->")+"</g></g></svg>\n");
        assert.equal(fs.readFileSync(dir+"thermal-live/"+id+"-front.svg","utf8"),root+prefix+after);
    }
});
test("renderer uses live geometry and explicit variant selection", () => {
    const qml = fs.readFileSync("widgets/weather/WeatherThermalArtwork.qml","utf8");
    assert.match(qml,/Dock\.temperatureState\(fahrenheit, fresh\)/);
    assert.match(qml,/Thermal\.meniscus\(temperature\)/);
    assert.match(qml,/PathSvg \{ path: Thermal\.fullLiquidPath\(\) \}/);
    assert.match(qml,/clip: true/);
    assert.match(qml,/supported && back\.status === Image\.Ready/);
});
