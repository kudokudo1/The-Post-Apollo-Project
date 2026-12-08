const assert = require("node:assert/strict");
const test = require("node:test");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");
const root = path.resolve(__dirname, "../..");
const read = file => fs.readFileSync(path.join(root, file), "utf8");
const p = vm.createContext({});
vm.runInContext(read("services/tomograph/RuntimeObservation.js"), p);
test("owner lifecycle and bounded health evidence", () => {
    for (const state of ["IDLE","STARTING","SPEAKING","STOPPING","FAILED"]) {
        const busy = ["STARTING","SPEAKING","STOPPING"].includes(state);
        const result = p.voiceObservation(state,busy);
        assert.equal(result.activity,state);
        assert.equal(result.health,state === "FAILED" ? "REQUEST FAILED" : "UNKNOWN");
    }
    assert.equal(p.voiceObservation("SPEAKING",false),null);
    assert.equal(p.voiceObservation("",null),null);
    assert.match(p.describe("kill-store","SPEAKING",true),/UNKNOWN/);
});
test("shell exposes only lifecycle scalars", () => {
    const voice = read("modules/HyperVoice.qml");
    assert.match(voice,/readonly property string tomographVoiceState: speech.state/);
    assert.match(voice,/readonly property bool tomographVoiceBusy: speech.busy/);
    const widget = read("widgets/TomographW.qml");
    assert.doesNotMatch(widget,/pendingText|HyperVoiceService\s*\{|Process\s*\{|Timer\s*\{/);
    const shell = read("shell.qml");
    assert.match(shell,/voiceState: hyperVoiceReader.tomographVoiceState/);
    assert.match(shell,/voiceBusy: hyperVoiceReader.tomographVoiceBusy/);
});

test("shared service observations preserve scope and uncertainty", () => {
    assert.equal(p.sharedObservation("kill-store",true).activity,"COLLECTION ENABLED");
    assert.equal(p.sharedObservation("kill-store",null),null);
    assert.equal(p.sharedObservation("process-telemetry",null,true,false).instance,"PRIMARY SAMPLER ONLY");
    assert.equal(p.sharedObservation("process-telemetry",null,false,false).health,"UNKNOWN");
    assert.equal(p.sharedObservation("cpuplus-diagnostics",null,null,null,true,true,false,true).health,"OWNER REPORTS FAULT");
    assert.equal(p.sharedObservation("memory-operation",null,null,null,null,null,null,null,true,true).activity,"WAITING FOR AUTH AGENT");
    assert.equal(p.sharedObservation("memory-operation",null,null,null,null,null,null,null,false,true),null);
});
