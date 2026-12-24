const assert = require("node:assert/strict");
const fs = require("node:fs");
const vm = require("node:vm");
const path = require("node:path");
const stack = fs.readFileSync(path.join(__dirname,"../../components/Px7DiscStack.js"),"utf8");
const disc = kind => Object.freeze({kind,identity:"fixture-"+kind});
const dom = vm.runInNewContext(stack.replace(/^\.pragma library/,"")+"\n({top,append,cycleExact,domeRecordBlock,domeTopOwnsRecord})");
const src = fs.readFileSync(path.join(__dirname, "../../widgets/MediaDeckTakeCapture.qml"),"utf8");
function extract(a,b) { return src.slice(src.indexOf("    function "+a+"("),src.indexOf(b)); }
const shared = extract("startCapture","    function startMemo(")
    + extract("stopCapture","    onPanelOpenChanged:");
function make({format="", conflicted=false, both=false, inDome=(format==="opus"), top}={}) {
    const voiceDisc = disc("voice-o-graph");
    const voice=Object.freeze({kind:"blank-voice-o-graph",id:"stock:voice-o-graph",disc:voiceDisc});
    const mini=Object.freeze({kind:"blank-minidisc",id:"fixture-mini"});
    const data=Object.freeze({kind:"blank-dataplay",id:"px7-stock:blank-dataplay"});
    const ctx=vm.createContext({voice,mini,data,commands:[],writes:[],signals:[],captureSourceReady:true,capBand:"",
        domeRecordMode:inDome,domeRecordTop:top===undefined?(inDome && format==="opus"?voiceDisc:null):top,
        specialMediaConflict:conflicted, seatedVoiceOGraphBlank:both||format==="opus"?voice:null,
        seatedMiniDiscBlank:both||format==="atrac1"?mini:null,
        capturedVoiceOGraphBlank:null,capturedMiniDiscBlank:null,capturedOggBlank:null,seatedOggBlank:null,capturedEncodedBlank:null,seatedEncodedBlank:null,capturedDataPlayBlank:null,seatedDataPlayBlank:format==="aac"?data:null,
        recordSource:"hi-fi",sourceSerial:"23",patchTicket:"",capturedPatch:"",capturedSerial:"",
        captureKind:"",errorText:"",phase:"idle",takesDirectory:"/private/hi-fi-takes",panelOpen:true,busy:true,
        Quickshell:{shellPath:x=>x}});
    vm.runInContext(`this.worker={exec:c=>commands.push(c),write:c=>writes.push(c),signal:c=>signals.push(c)};
        Object.defineProperties(this,{
            typedCaptureActive:{get:()=>!!capturedVoiceOGraphBlank||!!capturedMiniDiscBlank||!!capturedDataPlayBlank},
            canRecord:{get:()=> captureSourceReady && !domeRecordMode && !seatedVoiceOGraphBlank && !seatedMiniDiscBlank && !seatedDataPlayBlank},
            canVoiceOGraphRecord:{get:()=>domeRecordMode && !specialMediaConflict&&!!seatedVoiceOGraphBlank&&!seatedMiniDiscBlank},
            canMiniDiscRecord:{get:()=>!domeRecordMode && !specialMediaConflict&&!!seatedMiniDiscBlank&&!seatedVoiceOGraphBlank&&!seatedDataPlayBlank},
            canDataPlayRecord:{get:()=>!domeRecordMode&&!specialMediaConflict&&!!seatedDataPlayBlank&&!seatedMiniDiscBlank&&!seatedVoiceOGraphBlank}
        });`+shared,ctx);
    return ctx;
}
const wav=make();
assert.equal(wav.startCapture(),true);
assert.equal(wav.commands[0].includes("--format"),false);
const both=make({both:true,conflicted:true});
assert.equal(both.startVoiceOGraphCapture(both.voice),false);
assert.equal(both.startMiniDiscCapture(both.mini),false);
assert.equal(both.startCapture(),false);
assert.equal(both.commands.length,0);
for (const format of ["opus","atrac1"]) {
    const c=make({format}), isOpus=format==="opus";
    const blank=isOpus?c.voice:c.mini, start=isOpus?c.startVoiceOGraphCapture:c.startMiniDiscCapture;
    const stop=isOpus?c.stopVoiceOGraphCapture:c.stopMiniDiscCapture;
    const wrongStop=isOpus?c.stopMiniDiscCapture:c.stopVoiceOGraphCapture;
    assert.equal(c.startCapture(),false);
    assert.equal(start({...blank}),false);
    assert.equal(start(blank),true);
    assert.equal(c.commands.length,1);
    assert.equal(c.commands[0].slice(-2).join(" "),"--format "+format);
    assert.equal(wrongStop(blank),false);
    assert.equal(stop({...blank}),false);
    assert.equal(c.writes.length,0);
    assert.equal(stop(blank),true);
    assert.equal(c.writes.join(""),"stop\n");
    const d=make({format});
    (isOpus?d.startVoiceOGraphCapture:d.startMiniDiscCapture)(isOpus?d.voice:d.mini);
    assert.equal(d.stopCapture(),true);
    assert.equal(d.writes.join(""),"cancel\n");
    const e=make({format});
    (isOpus?e.startVoiceOGraphCapture:e.startMiniDiscCapture)(isOpus?e.voice:e.mini);
    e.sourceSerial="24";
    assert.equal((isOpus?e.stopVoiceOGraphCapture:e.stopMiniDiscCapture)(isOpus?e.voice:e.mini),false);
    assert.equal(e.writes.join(""),"cancel\n");
}
for (const kind of [null,"take","mini-cdr","data-cdr","px7-flac-example","px7-mp3-example","px7-ogg-example","voice-o-graph-opus"]) {
    const top = kind?disc(kind):null;
    const c = make({inDome:true,top});
    assert.ok(dom.domeRecordBlock(top,null));
    assert.equal(c.startCapture(),false);
    assert.equal(c.startCaptureForBlank(null,""),false);
    assert.equal(c.commands.length,0);
}
const c=make({format:"opus"});
const beneath=disc("take"), original=dom.append(dom.append([],beneath),c.voice.disc);
assert.equal(dom.domeRecordBlock(dom.top(original),c.voice),"");
assert.equal(dom.domeTopOwnsRecord(true,c.voice,{hasCart:true}),true);
assert.equal(dom.domeTopOwnsRecord(false,c.voice,{hasCart:true}),false);
assert.equal(dom.domeTopOwnsRecord(true,null,{hasCart:true}),false);
for (const busy of ["playing","paused","recording","pending"])
    assert.equal(dom.domeTopOwnsRecord(true,c.voice,{hasCart:true,[busy]:true}),false);
assert.equal(c.startVoiceOGraphCapture(c.voice),true);
const flipped=dom.cycleExact(original,-1,c.voice.disc,beneath);
c.domeRecordTop=dom.top(flipped);
assert.ok(dom.domeRecordBlock(c.domeRecordTop,c.voice));
assert.equal(c.stopVoiceOGraphCapture(c.voice),false);
assert.equal(c.writes.join(""),"cancel\n");
const replacement=make({format:"opus"});
replacement.domeRecordTop=Object.freeze({...replacement.voice.disc});
assert.equal(dom.domeRecordBlock(replacement.domeRecordTop,replacement.voice),"VOICE-O-GRAPH / BLANK NOT READY");
assert.equal(replacement.startVoiceOGraphCapture(replacement.voice),false);
assert.equal(replacement.commands.length,0);
const lower=make({format:"atrac1",inDome:true});
assert.equal(lower.startMiniDiscCapture(lower.mini),false);
assert.equal(lower.commands.length,0);
assert.match(src,/capturedVoiceOGraphBlank.disc === capture.domeRecordTop/);
console.log("PX7_RECORD_FORMATS_PASS default WAV, exact separate owners, ambiguous media, wrong Stop, cancel and route identity");

const aac=make({format:"aac"});
assert.equal(aac.startCapture(),false);
assert.equal(aac.startDataPlayCapture({...aac.data}),false);
assert.equal(aac.startDataPlayCapture(aac.data),true);
assert.equal(aac.commands[0].slice(-2).join(" "),"--format aac");
assert.equal(aac.capturedDataPlayBlank,aac.data);
assert.equal(aac.stopMiniDiscCapture(aac.data),false);
assert.equal(aac.stopDataPlayCapture({...aac.data}),false);
assert.equal(aac.stopDataPlayCapture(aac.data),true);
assert.equal(aac.writes.join(""),"stop\n");
const blocked=make({format:"aac",inDome:true});
assert.equal(blocked.startDataPlayCapture(blocked.data),false);
const lost=make({format:"aac"});
assert.equal(lost.startDataPlayCapture(lost.data),true);
lost.seatedDataPlayBlank=null;
assert.equal(lost.stopDataPlayCapture(lost.data),false);
assert.equal(lost.writes.join(""),"cancel\n");
console.log("PX7_DATAPLAY_CAPTURE_OWNERSHIP_PASS");
