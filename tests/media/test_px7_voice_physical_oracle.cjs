const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");
const base = path.resolve(__dirname, "../..");
const read = file => fs.readFileSync(path.join(base, file), "utf8");
const component = read("components/Px7VoiceOGraph.js");
const deck = read("widgets/MediaDeckW.qml");
const transport = read("widgets/MediaDeckRecorderTransport.qml");
const context = vm.createContext({});
vm.runInContext(component.replace(/^\.pragma library/m, "") + `
const original = Object.freeze({kind:"voice-o-graph", identity:stockId, ref:"", number:0,
                               diameter:152.4, artwork:"fixture"});
const exact = blank(original);
const proof = {kind:"voice-o-graph-opus", codec:"opus", format:"ogg", uri:"file:///tmp/test%20take.opus",
               path:"/tmp/test take.opus", identity:"1:2:3:4:5", seconds:2};
this.good = fill(exact,exact,proof);
this.results = [
  exact.disc===original, Object.isFrozen(exact), isFilled(good), good.identity===original.identity,
  good.diameter===original.diameter, good.artwork===original.artwork, good.ref===proof.uri,
  !blank(good), !blank({...original}), !blank(Object.freeze({...original, identity:"other"})),
  !fill(exact,blank(original),proof), !fill(exact,exact,{...proof, codec:"wav"}),
  !fill(exact,exact,{...proof, uri:"file:///tmp/replaced.opus"}),
  !fill(exact,exact,{...proof, seconds:0}), !fill(exact,exact,{...proof, identity:"same path"})
];`, context);
assert(context.results.every(Boolean), String(context.results));
// These guards belong to the actual mounted object, not a buffered queue or
// browsing fallback. The two transport branches stay independent.
assert.match(deck, /Px7Voice\.blank\(px7TopSeat\)/);
assert.match(deck, /px7VoiceExactSeatFits && !px7VoiceRecordedDisc/);
assert.match(deck, /blank!==exact \|\| exact\.disc!==px7TopSeat/);
assert.match(deck, /receipt === px7VoiceRecordedDisc && Px7Voice\.isFilled/);
assert.match(transport, /return recordPort\.startVoiceOGraphCapture\(voiceRecordClaim\)/);
assert.match(transport, /capturedVoiceClaim===voiceRecordClaim && recordPort\.stopVoiceOGraphCapture/);
assert.match(transport, /if \(capturedVoiceClaim\) recordPort\?\.interruptCapture\(\)/);
assert.match(transport, /recorder\.voiceLeaseUsable \? recorder\.voiceLeaseUri/);
console.log("PX7_VOICE_PHYSICAL_ORACLE pass");
