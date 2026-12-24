const assert=require("node:assert/strict"), fs=require("node:fs"), vm=require("node:vm");
const path=require("node:path");
const read=name=>fs.readFileSync(path.join(__dirname,"../../widgets",name),"utf8");
const capture=read("MediaDeckTakeCapture.qml"), live=read("MediaDeckPx7Live.qml"), deck=read("MediaDeckW.qml");
function method(source,name) {
    const begin=source.indexOf("    function "+name+"(");
    assert.ok(begin>=0,name);
    let i=source.indexOf("{",begin), depth=0;
    for (;i<source.length;i++) {
        if (source[i]==="{") depth++;
        if (source[i]==="}" && --depth===0) return source.slice(begin,i+1);
    }
    throw Error(name);
}
function binding(source,name) {
    const re=new RegExp("readonly property bool "+name+": ([\\s\\S]+?)\\n    (?:readonly|property|signal|function|//|on)");
    const m=source.match(re); assert.ok(m,name); return new vm.Script(m[1]);
}
const values={panelOpen:true,busy:false,trashBusy:false,phase:"idle",microphoneEnabled:true,
    recordSource:"mic",patchTicket:"patch",sourceSerial:"23"};
for(const name of ["captureIdle","canMemo","captureSourceReady"]) {
    const script=binding(capture,name);
    Object.defineProperty(values,name,{get:()=>script.runInNewContext(values)});
}
assert.equal(values.canMemo,true);
assert.equal(values.captureSourceReady,true);
values.microphoneEnabled=false;
assert.equal(values.canMemo,false);
assert.equal(values.captureSourceReady,false);
for (const source of ["hi-fi","px6"]) {
    values.recordSource=source;
    assert.equal(values.captureSourceReady,true,"disabled mic does not disable other sources");
}
function owner(kind,phase,voice=null,mini=null,ogg=null) {
    const c={captureKind:kind,phase,capturedVoiceOGraphBlank:voice,capturedMiniDiscBlank:mini,capturedOggBlank:ogg,
        calls:[],busy:true,worker:{write(x){c.calls.push(x)}},
        stopVoiceOGraphCapture(blank){c.calls.push(["voice",blank]);return true;},
        stopMiniDiscCapture(blank){c.calls.push(["mini",blank]);return true;},
        stopOggCapture(blank){c.calls.push(["ogg",blank]);return true;}};
    const active=binding(capture,"microphoneCaptureActive");
    Object.defineProperty(c,"microphoneCaptureActive",{get:()=>active.runInNewContext(c)});
    vm.runInNewContext(method(capture,"stopMicrophoneCapture")+"\n"+method(capture,"finalizeCapture"),c);
    return c;
}
for (const kind of ["memo","record-mic"]) for (const phase of ["starting","recording","paused"]) {
    const c=owner(kind,phase); assert.equal(c.stopMicrophoneCapture(),true);
    assert.deepEqual(c.calls,["stop\n"]); assert.equal(c.phase,"stopping");
    assert.equal(c.stopMicrophoneCapture(),false); assert.deepEqual(c.calls,["stop\n"]);
}
for (const kind of ["patch","stream",""]) {
    const c=owner(kind,"recording"); assert.equal(c.stopMicrophoneCapture(),false);
    assert.equal(c.calls.length,0);
}
const exact={id:"seated"};
for (const [a,b,expected] of [[exact,null,"voice"],[null,exact,"mini"]]) {
    const c=owner("record-mic","recording",a,b);
    assert.equal(c.stopMicrophoneCapture(),true);
    assert.equal(c.calls[0][0],expected); assert.equal(c.calls[0][1],exact);
}
const oggOwner=owner("record-mic","recording",null,null,exact);
assert.equal(oggOwner.stopMicrophoneCapture(),true);assert.deepEqual(oggOwner.calls,[["ogg",exact]]);
const f={working:false,allowed:true,microphoneEnabled:false,chosen:{serial:"23"},target:true,recMuted:true,
    calls:[],phase:"off",failure:"",selected:"23",Quickshell:{shellPath:v=>v},
    feed:{exec(x){f.calls.push(x)},write(x){f.calls.push(x)}}};
vm.runInNewContext(method(live,"toggleFeed")+"\n"+method(live,"stop"),f);
f.toggleFeed();assert.equal(f.calls.length,0);
f.microphoneEnabled=true;f.toggleFeed();assert.equal(f.calls.length,1);assert.equal(f.phase,"starting");
f.working=true;f.microphoneEnabled=false;f.stop();assert.equal(f.phase,"stopping");assert.equal(f.calls[1],"stop\n");
f.stop();assert.equal(f.calls.length,2);
assert.match(capture,/onMicrophoneEnabledChanged: if \(!microphoneEnabled\) stopMicrophoneCapture\(\)/);
assert.match(live,/onMicrophoneEnabledChanged: \{\s*if \(microphoneEnabled\) list\(\);\s*else stop\(\);/);
assert.match(deck,/microphoneEnabled: deck.recorderMicEnabled/g);
assert.match(deck,/ink: !deck.recorderMicEnabled \? Colors.red/);
assert.match(deck,/mouse.button === Qt.RightButton\) toggleMicrophone\(\)/);
assert.match(deck,/else if \(mouse.button === Qt.LeftButton\) openRecordSource\(\)/);
assert.doesNotMatch(capture+live,/wpctl.*set-mute|audio\.muted\s*=|set-default/);
console.log("PX7_LOCAL_MIC_GATE_PASS local memo, normal/typed record, live stop, non-mic independence, input state");

// The composed orb presentation consumes the same policy as legacy controls.
const composedLive = fs.readFileSync(path.join(__dirname,"../../widgets/MediaDeckPx7Live.qml"),"utf8");
const orbLive = composedLive.slice(composedLive.indexOf("id: liveFace"));
assert.match(orbLive,/text: live\.liveStatusText/);
assert.match(orbLive,/color: !live\.microphoneEnabled \? Colors\.red/);
assert.match(orbLive,/label: live\.feedActionLabel/);
assert.match(orbLive,/available: live\.feedActionAvailable/);
