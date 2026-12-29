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
        ["x.aac",""],["x.opus",""]]) {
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
    assert.equal(formats.formatFor("x.m4a"),"m4a");
    assert.equal(formats.artworkName("m4a"),"","unverified container cannot imply AAC artwork");
    assert.equal(formats.audioSeatAllowed("x.m4a"),false);
    assert.equal(formats.audioSeatAllowed("audio.wav.txt"),false);
});
test("loaded disc art and spindle phase share the exact playing lease", () => {
    const deck = read("widgets/MediaDeckW.qml");
    const spindle = read("widgets/MediaDeckOpticalSpindle.qml");
    assert.match(deck,/discArtwork: deck\.opticalPassiveDisc \? seatedBlankArtwork : opticalTakePort\.media \? seatedRecordedArtwork\s+: tinyVideo\.selected \|\| opticalTransport\.seat \? seatedOpticalArtwork : deck\.opticalDiscArtwork/);
    assert.match(deck,/motorSeatKey: opticalTakePort\.media \? JSON\.stringify\(opticalTakePort\.ticket\) : tinyVideo\.selected \? tinyVideo\.media\.identity : opticalTransport\.seat\s+\? JSON\.stringify\(\[opticalTransport\.seat\.route, opticalTransport\.seat\.epoch,\s+opticalTransport\.seat\.queueId, opticalTransport\.seat\.ref\.id\]\) : ""/);
    assert.match(deck,/motorMode: opticalTakePort\.media \? opticalTakePort\.state : tinyVideo\.selected \? \(tinyVideo\.playing \? "play" : tinyVideo\.paused \? "pause" : "stop"\)\s+: opticalTransport\.ejecting \? "eject"\s+: opticalTransport\.activeSeat \? opticalMpd\.playbackState : "stop"/);
    assert.match(spindle,/angle: bay\.discKind === "voice-o-graph" \? 0 : bay\.displayedAngle/);
    assert.match(spindle,/rotation: -bay\.displayedAngle/);
    assert.match(spindle,/running: bay\.motorOnscreen && bay\.visible && discPlane\.active && bay\.motorSpeed > 0/);
});

test("reference treatments survive at both icon and carrier sizes", () => {
    for (const [format, marks] of Object.entries({
        wav: ["RECORDABLE", "8 cm", "APOLLO RECORDINGS"],
        ogg: ["AUDIO FILE COLLECTION", "M90 57H96L99 60H110V70H90Z"],
        flac: ["SUPER AUDIO", "HIGH RESOLUTION AUDIO"],
        mp4: ["DIGITAL VIDEO DISC", "url(#dvdspectrum)", "url(#sheen)"],
        bluray: ["PERSONAL COLLECTION", "M29 36Q55 44 82 29"],
        aac: ["DataPlay orange v9", 'id="discClip"', 'id="front-shell"', 'id="disc-print"'],
        opus: ["DATE", "FROM", "PERSONAL VOICE RECORDING"]
    })) {
        const name = formats.artworkName(format);
        for (const art of [read("assets/media/"+name+".svg"), read("assets/icons/"+name+"-mini.svg")]) {
            for (const mark of marks) assert.ok(art.includes(mark), name+": "+mark);
        }
    }
    const wave = formats.artworkName("wav");
    assert.match(read("assets/media/"+wave+".svg"), /viewBox="23\.5 23\.5 81 81"/);
    assert.match(read("assets/icons/"+wave+"-mini.svg"), /viewBox="3\.5 3\.5 121 121"/);
    assert.doesNotMatch(read("assets/media/"+wave+".svg"), /Take 01/i);
    assert.equal(formats.takePrintLabel(1), "Take 01");
    assert.equal(formats.takePrintLabel(42), "Take 42");
    assert.match(read("widgets/MediaDeckRecordedDiscFace.qml"), /text: MediaFormats\.takePrintLabel\(face\.disc\?\.number \?\? 0\)/);
    assert.match(read("widgets/MediaDeckW.qml"), /MediaDeckRecordedDiscFace \{[\s\S]*?objectName: "mediaDeckOpticalSeatedTakeFace"[\s\S]*?disc: opticalTakePort\.media/);
});

test("gold CD-R keeps its dark band and leaves the size to real metadata", () => {
    for (const p of ["assets/media/mp3-apollo-disc.svg", "assets/icons/mp3-apollo-disc-mini.svg"]) {
        const svg = read(p);
        assert.match(svg, /#8C723C/);
        assert.match(svg, /#302921/);
        assert.doesNotMatch(svg, />700 MB</);
    }
    assert.equal(formats.fileSizeLabel(-1), "");
    assert.equal(formats.fileSizeLabel(null), "");
    assert.equal(formats.fileSizeLabel(Infinity), "");
    assert.equal(formats.fileSizeLabel(0), "0 B");
    assert.equal(formats.fileSizeLabel(6_500_000), "6.5 MB");
    assert.equal(formats.fileSizeLabel(999_999_999), "1 GB");
});

test("the optical rotor integrates elapsed frames without a revolution reset", () => {
    const spindle = read("widgets/MediaDeckOpticalSpindle.qml");
    const body = spindle.match(/function advanceRotor\(seconds\) \{([^}]+)\}/)[1];
    const motor = vm.createContext({spinPhase: 359, motorSpeed: 3960, seconds: 1/60});
    vm.runInContext(body, motor);
    assert.equal(motor.spinPhase, 425);
    motor.seconds = .12; // A slow frame still advances by elapsed time.
    vm.runInContext(body, motor);
    assert.ok(Math.abs(motor.spinPhase - 900.2) < .0001);
    assert.match(spindle, /spinUpMs: 2400/);
    assert.match(spindle, /Easing\.InQuad/);
    assert.doesNotMatch(spindle, /onMotorOnscreenChanged: motorStateChanged/);
});
