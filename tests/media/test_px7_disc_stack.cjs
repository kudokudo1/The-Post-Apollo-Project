const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");
const root = path.resolve(__dirname, "../..");
const read = file => fs.readFileSync(path.join(root, file), "utf8");
const deck = read("widgets/MediaDeckW.qml");
const state = read("components/Px7DiscStack.js").replace(/^\.pragma library/m, "");
const actual = deck.slice(deck.indexOf("    function liftPx7Top("),
    deck.indexOf("    property var px7LowerDiscHover:"));
const recorder = read("widgets/MediaDeckRecorderTransport.qml");
const context = vm.createContext({assert});
vm.runInContext(state + actual + `
const Px7DiscStack={append,popExact};
const screen={};
const voice=Object.freeze({kind:"voice-o-graph", identity:"stock:voice-o-graph",diameter:152.4});
const mini=Object.freeze({kind:"mini-cdr", identity:"stock:mini-cdr",diameter:80});
const wav=Object.freeze({kind:"take", identity:"1:2:3:4:5",diameter:80,ref:"file:///tmp/take.wav"});
const sameWav=Object.freeze({...wav});
const px7TopSettle={stop(){}};
const px7TopMenu={takePort:{browserSelection:"hidden", chooseTakeFromBrowser(){throw Error("No autoplay/selection from seating")}}};
let px7SeatedDiscs=Object.freeze([voice]), px7TopLanding=null, px7TopHover=null, px7TopReady=true, idle=true;
Object.defineProperty(this,"px7TopSeat",{get:()=>top(px7SeatedDiscs)});
function px7TopIdle(){return idle}
function px7TopFits(disc){return disc===voice || disc===mini || disc===wav || disc===sameWav}
function px7TopMountedGrip(source){const receipt=top(px7SeatedDiscs);return {receipt,ticket:receipt.identity}}
function offer(disc, accepts=true) {
    const source={disc,inDiscTransfer:true,retireExact(exact){
        if (!accepts || this.disc!==exact) return false;
        this.disc=null;
        this.inDiscTransfer=false;
        return true;
    }};
    px7TopLanding={source,disc,output:screen,stack:px7SeatedDiscs};
    return source;
}
const miniSource=offer(mini);
seatPx7Top();
assert(top(px7SeatedDiscs)===mini && px7SeatedDiscs[0]===voice && !miniSource.disc);
assert.strictEqual(wavForTop(top(px7SeatedDiscs),[wav.ref],{[wav.ref]:wav.identity}),"");
const wavSource=offer(wav);
seatPx7Top();
assert(top(px7SeatedDiscs)===wav && !wavSource.disc && px7SeatedDiscs.length===3);
assert.strictEqual(wavForTop(top(px7SeatedDiscs),[wav.ref],{[wav.ref]:wav.identity}),wav.ref);
assert.strictEqual(wavForTop(top(px7SeatedDiscs),[wav.ref],{[wav.ref]:"other"}),"");
const prior=px7SeatedDiscs;
const duplicate=offer(sameWav);
seatPx7Top();
assert(px7SeatedDiscs===prior && duplicate.disc===sameWav && !duplicate.inDiscTransfer);
const failed=offer(mini,false);
px7TopLanding.stack=Object.freeze([voice]);
seatPx7Top();
assert(px7SeatedDiscs===prior && failed.disc===mini);
const oversized=offer(Object.freeze({kind:"data-cdr",identity:"oversized",diameter:300}));
seatPx7Top();
assert(px7SeatedDiscs===prior && oversized.disc.identity==="oversized");
const busy=offer(Object.freeze({...mini,identity:"while-busy"}));
idle=false;
seatPx7Top();
assert(px7SeatedDiscs===prior && busy.disc.identity==="while-busy");
idle=true;
const hand={resolveLift(){return false}};
assert(!liftPx7Top(hand,wav.identity,wav) && px7SeatedDiscs===prior);
hand.resolveLift=receipt=>{hand.disc=receipt; return true;};
assert(!liftPx7Top(hand,wav.identity,sameWav) && px7SeatedDiscs===prior);
assert(liftPx7Top(hand,wav.identity,wav) && top(px7SeatedDiscs)===mini && hand.disc===wav);
assert(liftPx7Top(hand,mini.identity,mini) && top(px7SeatedDiscs)===voice && hand.disc===mini);
assert(liftPx7Top(hand,voice.identity,voice) && top(px7SeatedDiscs)===null
    && px7SeatedDiscs.length===0 && Object.isFrozen(px7SeatedDiscs) && hand.disc===voice);
let unlimited=Object.freeze([]);
for (let i=0;i<40;i++) unlimited=append(unlimited,Object.freeze({...wav,identity:"disc-"+i}));
assert(unlimited.length===40 && Object.isFrozen(unlimited));
`, context);
assert.match(recorder,/typedDiscMode \? "" : physicalTop \? physicalWav/);
assert.match(recorder,/if \(physicalTop \|\| !panelOpen/);
assert.match(recorder,/return !physicalTop && panelOpen/);
assert.match(deck,/physicalTop: deck.px7TopSeat/);
assert.match(deck,/popExact\(deck.px7SeatedDiscs,receipt\)/);
console.log("PX7_DISC_STACK pass");
