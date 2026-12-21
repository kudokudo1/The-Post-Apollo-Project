const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");
const root = path.join(__dirname, "../..");
const read = filename => fs.readFileSync(path.join(root, filename), "utf8");
const weather = read("BUILD/assets/weather/w1-candidates/dock/open/night/stars.svg");
const weatherPath = weather.match(/d="(M0 -5 Q[^"]+)"/)?.[1];
assert.ok(weatherPath, "shipped Weather celestial path");
// Collect the exact normalized cubic-free outline from Weather's stock SVG.
const sourceNumbers = weatherPath.match(/-?(?:\d+\.?\d*|\.\d+)/g).map(Number);
const scope = vm.createContext({});
vm.runInContext(read("components/MediaDeckCelestialStar.js").replace(/^\.pragma library\s*/, ""), scope);
const painted = [];
const calls = [];
const context = Object.fromEntries(
    ["save", "translate", "rotate", "beginPath", "moveTo", "quadraticCurveTo", "closePath", "fill", "restore"]
        .map(command => [command, (...args) => {
            calls.push([command, ...args]);
            if (["moveTo", "quadraticCurveTo"].includes(command)) painted.push(...args);
        }]));
scope.fill(context, 16, 12, 5, "#abc123", Math.PI / 4);
assert.deepEqual(painted, sourceNumbers);
assert.deepEqual(calls[1], ["translate", 16, 12]);
assert.deepEqual(calls[2], ["rotate", Math.PI / 4]);
assert.equal(context.fillStyle, "#abc123");
assert.equal(calls.at(-1)[0], "restore");
assert.match(read("components/MediaTransportGlyph.qml"), /CelestialStar\.fill\(ctx, 16, 12, 10, tone\)/);
assert.match(read("widgets/MediaDeckW.qml"), /CelestialStar\.fill\(ctx, c, c, r, markPaint\.ink\)/);
assert.equal(read("widgets/MediaDeckW.qml").match(/CelestialStar\.fill\(ctx, starX,/g)?.length, 2);
// Both physical and mini media art keep their existing center and diameter.
const branded = {
    "mp3-apollo-disc": "35 22:1.2", "ogg-apollo-disc": "35 22:1.2",
    "data-cdr-blank": "35 22:1.2", "flac-apollo-disc": "32 23:1.4",
    "wav-apollo-disc": "47 36:1", "mini-cdr-blank": "47 36:1",
    "mp4-apollo-disc": "28 50:1.4", "bluray-apollo-disc": "39 24:1.4",
    "aac-apollo-minidisc": "187 151:0.6", "opus-apollo-record": "115 188:0.6,185 188:0.6"
};
for (const [stem, entries] of Object.entries(branded)) {
    const targets = [`assets/media/${stem}.svg`];
    if (!stem.endsWith("-blank")) targets.push(`assets/icons/${stem}-mini.svg`);
    for (const target of targets)
        for (const entry of entries.split(",")) {
            const [center, scale] = entry.split(":");
            assert.ok(read(target).includes(`transform="translate(${center}) scale(${scale})" d="${weatherPath}"`), target);
        }
}
console.log("Hi-Fi shares the exact painted Weather celestial contour");
