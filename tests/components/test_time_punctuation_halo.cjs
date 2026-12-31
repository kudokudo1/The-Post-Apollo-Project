#!/usr/bin/env node
const assert = require("node:assert/strict");
const fs = require("node:fs");
const vm = require("node:vm");
const path = require("node:path");
const source = fs.readFileSync(path.resolve(__dirname, "../../components/TimePunctuation.js"), "utf8");
const context = vm.createContext({});
vm.runInContext(source.replace(/^\.pragma library\s*/, ""), context);

const white = "#ffffff", cyan = "#00e5ff", magenta = "#ff2bd6";
const palette = {[white]: cyan};
const ink = (value, base = white) => context.glowInk(context.styled(value), base, palette);
const span = (value, tone) => '<font color="' + tone + '">' + value + '</font>';
assert.equal(context.hasColorRuns("CLOCK // DATE"), false);
assert.equal(context.hasColorRuns(span("/", white)), false);
assert.equal(context.hasColorRuns(span("Wed", magenta)), true);

assert.equal(ink("TIME // DATE").mixed, false);
assert.equal(ink("TIME // DATE").solid, cyan);
assert.ok(ink("TIME // DATE").markup.includes(span("//", cyan)));
assert.equal(ink("TIME // DATE", magenta).solid, magenta);
assert.ok(ink("TIME // DATE", magenta).markup.includes(span("//", magenta)));

const visible = context.styled(span("Wed", magenta) + ", 16 " + span("Dec", magenta));
const mixed = context.glowInk(visible, white, palette);
assert.ok(visible.includes(span(",", white)));
assert.equal(mixed.mixed, true);
assert.ok(mixed.markup.includes(span(",", magenta)));
assert.ok(mixed.markup.includes(span("16", cyan)));
assert.ok(mixed.markup.includes(span("Dec", magenta)));
assert.ok(ink("+ " + span("NEXT", magenta)).markup.includes(span("+", magenta)));
assert.ok(ink("DATE &amp; 2026").markup.includes(span("&amp;", cyan)));
const forced=context.glowInk(context.styled("NETWORK // WI-FI"),magenta,palette,cyan);
assert.equal(forced.mixed,true);assert.ok(forced.markup.includes(span("//",cyan)));assert.ok(forced.markup.includes(span("NETWORK",magenta)));
console.log("TimeW contextual punctuation halo and Network explicit white-notation override: PASS");
