const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");
const root = path.resolve(__dirname, "../..");
const read = file => fs.readFileSync(path.join(root, file), "utf8");
const deckCode = read("widgets/MediaDeckW.qml");
const stackCode = read("components/Px7DiscStack.js").replace(/^\.pragma library/m, "");
const controls = deckCode.slice(deckCode.indexOf("                function seatedTarget("),
    deckCode.indexOf("                function browseTarget("));
vm.runInContext(stackCode + controls + `
const Px7DiscStack={adjacent,cycleExact};
const voice=Object.freeze({kind:"voice-o-graph",identity:"stock:voice-o-graph"});
const mini=Object.freeze({kind:"mini-cdr",identity:"stock:mini-cdr"});
const wav=Object.freeze({kind:"take",ref:"file:///tmp/take.wav",identity:"exact",caption:"Original take"});
const original=Object.freeze([voice,mini,wav]);
const takeMenu={};
const deck={px7TopMenu:takeMenu,px7SeatedDiscs:original};
Object.defineProperty(deck,"px7TopSeat",{get(){return top(this.px7SeatedDiscs);}});
const takePort={browserSelection:"unseated",issue(){throw Error("must not issue playback");}};
const ejectedTakeDisc={notice:""};
let canCycleSeated=true;
let exchanges=[];function animateDiscExchange(from,delta){exchanges.push({from,delta});}
assert.strictEqual(seatedCaption(deck.px7TopSeat),"Original take");
assert.strictEqual(seatedTarget(1),voice);
assert.strictEqual(seatedTarget(-1),mini);
assert(cycleSeated(1,original,wav,voice));
assert.strictEqual(deck.px7TopSeat,voice);
assert.strictEqual(exchanges[0].from,wav);assert.strictEqual(exchanges[0].delta,1);
assert.strictEqual(wavForTop(deck.px7TopSeat,[wav.ref],{[wav.ref]:wav.identity}),"");
assert.strictEqual(seatedCaption(deck.px7TopSeat),"BLANK VOICE-O-GRAPH");
assert.deepEqual(Array.from(deck.px7SeatedDiscs),[mini,wav,voice]);
assert.strictEqual(takePort.browserSelection,"");
assert(Object.isFrozen(deck.px7SeatedDiscs));
assert(!cycleSeated(1,original,wav,voice));
const afterPlus=deck.px7SeatedDiscs;
assert(cycleSeated(-1,afterPlus,voice,wav));
assert.strictEqual(wavForTop(deck.px7TopSeat,[wav.ref],{[wav.ref]:wav.identity}),wav.ref);
assert.deepEqual(Array.from(deck.px7SeatedDiscs),[voice,mini,wav]);
const current=deck.px7SeatedDiscs;
assert(!cycleSeated(-1,current,wav,Object.freeze({...mini})));
assert.strictEqual(deck.px7SeatedDiscs,current);
canCycleSeated=false;
assert(!seatedTarget(1) && !cycleSeated(1,current,wav,voice));
canCycleSeated=true;
deck.px7TopMenu={};
assert(!cycleSeated(1,current,wav,voice));
assert.strictEqual(deck.px7SeatedDiscs,current);
assert.strictEqual(seatedCaption(null),"");
assert.strictEqual(adjacent(Object.freeze([voice]),1),null);
assert.strictEqual(adjacent(current,0),null);
`,vm.createContext({assert}));
const gates=deckCode.slice(deckCode.indexOf("readonly property bool canCycleSeated:"),
    deckCode.indexOf("function seatedTarget("));
for (const gate of ["glassSettled","closeStackPending","tapeReelBusy()","px7TapeRackView","px7TopHover",
    "px7TopLanding","heldMount","px7VoicePendingFill","px7MiniDiscPendingFill","px7TopIdle()"])
    assert(gates.includes(gate),gate);
assert.match(deckCode,/takeSkip[\s\S]+browser\.cycleSeated\(modelData,context\.stack,context\.from,context\.to\)/);
assert.match(deckCode,/Px7DiscStack\.seatedCaption\(deck\.px7TopSeat\)/);
assert.match(deckCode,/readonly property string targetTake: deck\.px7TopSeat \? ""/);
console.log("PX7_SEATED_CYCLE pass");
