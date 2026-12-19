const assert = require("node:assert/strict");
const {readFileSync} = require("node:fs");
const {runInNewContext} = require("node:vm");

const S = {};
runInNewContext(readFileSync("services/media/MprisExactStreamSelection.js", "utf8"), S);
const graphEpoch = {};
const a = {id: 31, ready: true, audio: {}};
const b = {id: 32, ready: true, audio: {}};
const base = {
    graphEpoch, session: {uniqueOwner: ":1.4", selection: "media#1", pid: 450, startTicks: "10200", directAttribution: true},
    nodes: [
        {node: a, kind: "audio-out-stream", serial: "9007199254740993", client: {direct: true, secPid: 450, startTicks: "10200"}},
        {node: b, kind: "audio-out-stream", serial: "9007199254740994", client: {direct: true, secPid: 700, startTicks: "10500"}}
    ]
};
const direct = S.chooseDirect(base);
assert.equal(direct.node, a);
assert.equal(S.revalidate(base, direct), a);
const both = {...base, nodes: [base.nodes[0], {...base.nodes[1], client: base.nodes[0].client}]};
assert.equal(S.chooseDirect(both), null);
assert.equal(S.revalidate(both, direct), null);
const secondNotReady = {...both, nodes: [both.nodes[0], {...both.nodes[1], node: null, serial: ""}]};
assert.equal(S.chooseDirect(secondNotReady), null);
const broker = {...base, nodes: base.nodes.map(row => ({...row,
    applicationProcessId: 450, client: {direct: false, secPid: 155, startTicks: "20"}
}))};
assert.equal(S.chooseDirect(broker), null);
const manual = S.chooseExplicit(broker, b);
assert.equal(S.revalidate(broker, manual), b);
assert.equal(S.revalidate({...broker, nodes: [broker.nodes[0]]}, manual), null);
const reused = {id: b.id, ready: true, audio: {}};
assert.equal(S.revalidate({...broker, nodes: [broker.nodes[0], {
    ...broker.nodes[1], serial: "9007199254740996", node: reused}]}, manual), null);
assert.equal(S.revalidate({...broker, graphEpoch: {}}, manual), null);
assert.equal(S.revalidate({...broker, session: {...broker.session, selection: "media#2"}}, manual), null);
assert.equal(S.revalidate({...broker, session: {...broker.session, uniqueOwner: ":1.5"}}, manual), null);
assert.equal(S.chooseDirect({...base, session: {...base.session, startTicks: "10201"}}), null);
assert.equal(S.chooseDirect({...base, session: {...base.session, directAttribution: false}}), null);
assert.equal(S.chooseExplicit({...broker, nodes: [broker.nodes[0], {...broker.nodes[1], serial: broker.nodes[0].serial}]}, b), null);
const retainedAudio = b.audio;
b.audio = {};
assert.equal(S.revalidate(broker, manual), null);
b.audio = retainedAudio;
assert.equal(S.serial(9007199254740994), "");
assert.equal(S.serial("18446744073709551616"), "");
const audioSnapshot = {graphEpoch, nodes: base.nodes};
const audioOnly = S.chooseAudioOnly(audioSnapshot, b);
assert.equal(audioOnly.mode, "AUDIO_ONLY");
assert.equal(S.revalidateAudioOnly(audioSnapshot, audioOnly), b);
assert.equal(S.revalidate(audioSnapshot, audioOnly), null);
assert.equal(S.revalidateAudioOnly(audioSnapshot, manual), null);
assert.equal(S.revalidateAudioOnly({...audioSnapshot, graphEpoch: {}}, audioOnly), null);
assert.equal(S.revalidateAudioOnly({...audioSnapshot, nodes: [base.nodes[0]]}, audioOnly), null);
assert.equal(S.revalidateAudioOnly({...audioSnapshot, nodes: [base.nodes[0], {...base.nodes[1], node: reused}]}, audioOnly), null);
assert.equal(S.chooseAudioOnly({...audioSnapshot, nodes: [base.nodes[0], {...base.nodes[1], serial: base.nodes[0].serial}]}, b), null);
console.info("MPRIS_EXACT_STREAM_POLICY_PASS");
