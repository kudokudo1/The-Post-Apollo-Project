const {test} = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");
const root = path.join(__dirname,"../..");
const read = p => fs.readFileSync(path.join(root,p),"utf8");
const formats = vm.createContext({});
vm.runInContext(read("components/MediaFormatArtwork.js"),formats);
test("file formats have separate mini and physical art", () => {
    for (const [name, kind] of [["x.MP3","cd"],["x.flac","cd"],["take.wav","mini-cd"],
        ["x.ogg","cd"],["x.oga","cd"],["x.mp4","dvd"],["x.mkv","blu-ray"],
        ["x.m4a",""],["x.opus",""]]) {
        const format = formats.formatFor(name);
        const art = formats.artworkName(format);
        assert.equal(formats.spindleKind(format),kind);
        assert.match(read("assets/icons/"+art+"-mini.svg"), /<svg/);
        const full = read("assets/media/"+art+".svg");
        if (kind) {
            assert.match(full, /fill-rule="evenodd"/);
            assert.match(full, new RegExp('width="'+(kind==="mini-cd"?80:120)+'"'));
        }
        assert.equal(formats.audioSeatAllowed(name),["cd","mini-cd"].includes(kind));
    }
    assert.equal(formats.formatFor("file.txt"),"");
    assert.equal(formats.audioSeatAllowed("audio.wav.txt"),false);
});
test("loaded disc art and spindle phase share the exact playing lease", () => {
    const deck = read("widgets/MediaDeckW.qml");
    const spindle = read("widgets/MediaDeckOpticalSpindle.qml");
    assert.match(deck,/discArtwork: opticalTransport\.seat \? seatedOpticalArtwork/);
    assert.match(deck,/opticalTransport\.activeSeat && opticalMpd\.playbackState === "play"/);
    assert.match(spindle,/rotation: bay\.displayedAngle/g);
    assert.match(spindle,/running: bay\.spinning && discPlane\.active && bay\.visible/);
});
