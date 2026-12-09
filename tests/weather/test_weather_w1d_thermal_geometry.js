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
