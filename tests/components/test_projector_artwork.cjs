const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const read = path => fs.readFileSync(path, "utf8");
const artwork = read("components/ProjectorArtwork.qml");
const button = read("components/ProjectorButton.qml");
const names = ["rear-tape", "supports", "lower-tape", "occlusion", "reels", "lens", "structure", "emblem", "magenta-beam", "cyan-beam", "orange-beam"];
const svg = name => read("assets/prism/projector-p42-" + name + ".svg");
test("P42 planes share one coordinate system and contain no baked halo", () => {
    for (const name of names) {
        const source = svg(name);
        assert.match(source, /viewBox="-12 -17 150 120" width="150" height="120"/);
        assert.doesNotMatch(source, /<(?:filter|mask|clipPath|image|script|linearGradient|radialGradient)\b/);
        assert.doesNotMatch(source, /(?:#[0-9A-Fa-f]{6}|href=)/);
        assert.ok(source.includes("</svg>"));
    }
    assert.deepEqual(Array.from(artwork.matchAll(/name: "([^"]+)"/g), m => m[1]), names.filter(name => name !== "occlusion"));
    assert.match(artwork, /sourceSize: Qt.size\(root.rasterExtent, root.rasterExtent\)/);
    assert.match(artwork, /Math.min\(256, Math.ceil\(extent \* 2\)\)/);
});
test("operator-final geometry and mechanical occlusion are retained", () => {
    assert.match(svg("rear-tape"), /M7 13 L39.5 -1.5/);
    assert.match(svg("rear-tape"), /M3 25 Q-5 42 14 51/);
    assert.match(svg("rear-tape"), /stroke-dasharray="1.5 2" stroke-dashoffset="-2"/);
    assert.match(svg("lower-tape"), /M15 36.5 L49.5 33/);
    const structure = svg("structure");
    for (const [x,y,w,h] of [[7,46.5,11,20.5],[18,38,49,39],[24,49.5,37,21.5],[67,48,10,15],[77,43.5,5,24]]) {
        const fragment = 'x="'+x+'" y="'+y+'" width="'+w+'" height="'+h+'"';
        assert.ok(structure.includes(fragment));
        assert.ok(svg("occlusion").includes(fragment));
    }
    assert.match(structure, /M18 44 H67/);
    assert.match(structure, /stroke-width="2"/);
    assert.match(svg("reels"), /cx="12" cy="24"/);
    assert.match(svg("reels"), /cx="47" cy="15"/);
    assert.match(svg("lens"), /stroke-width="1.25"/);
    assert.match(svg("emblem"), /translate\(50 60\) scale\(0.95\)/);
    for (const name of ["magenta-beam", "cyan-beam", "orange-beam"]) {
        const source = svg(name);
        assert.match(source, /<path d="M[\d.]+ [\d.]+ L[\d.]+ [\d.]+/);
        assert.match(source, /Z" fill="#fff"/);
        assert.doesNotMatch(source, /stroke-width/);
    }
});
test("three independent native glow sources follow the shared palette", () => {
    for (const [property, color] of [["structureColor","white"],["filmColor","magenta"],["opticsColor","cyan"],["emblemColor","orange"]])
        assert.ok(artwork.includes("property color "+property+": Colors."+color));
    assert.equal((artwork.match(/beam: true/g)||[]).length, 3);
    assert.match(artwork, /layer.enabled: isBeam && root.beamGlowEnabled/);
    assert.match(artwork, /mask.status === Image.Ready/);
    assert.match(artwork, /layer.effect: DropShadow/);
    assert.match(artwork, /layer.effect: ColorOverlay/);
    assert.match(artwork, /color: plane.modelData.ink/);
    assert.match(artwork, /radius: Math.max\(0, Math.min\(12, root.beamGlowRadius\)\)/);
    assert.doesNotMatch(artwork, /Timer\s*\{|Process\s*\{|ShaderEffectSource\s*\{/);
    assert.match(button, /ProjectorArtwork\s*\{/);
    assert.match(button, /contentGlowEnabled: false/);
    assert.match(button, /keyboardActivationSignal: "leftClicked"/);
    assert.doesNotMatch(button, /onLeftClicked:|Process\s*\{|FileView\s*\{|XMLHttpRequest/);
    const qmldir = read("components/qmldir");
    assert.match(qmldir, /^ProjectorArtwork 1.0 ProjectorArtwork.qml$/m);
    assert.match(qmldir, /^ProjectorButton 1.0 ProjectorButton.qml$/m);
});

test("P42 cavity subtracts rear alpha instead of painting black", () => {
    assert.doesNotMatch(artwork, /cavityColor|name: "occlusion"|Colors\.black/);
    assert.match(artwork, /id: cavityMask[\s\S]*?projector-p42-occlusion\.svg[\s\S]*?visible: false/);
    assert.match(artwork, /layer\.effect: OpacityMask\s*\{\s*maskSource: cavityMask\s*invert: true/);
    assert.match(artwork, /model: root\.planes\.slice\(0, 3\)/);
    assert.match(artwork, /model: root\.planes\.slice\(3\)/);
});
