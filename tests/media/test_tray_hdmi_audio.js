// Exercise the actual gateway functions, independent of Qt Multimedia's backend.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const vm = require("node:vm");
const src = fs.readFileSync(require("node:path").resolve(__dirname,"../../widgets/MediaDeckVideoScreen.qml"),"utf8");
const deck = fs.readFileSync(require("node:path").resolve(__dirname,"../../widgets/MediaDeckW.qml"),"utf8");
function method(name) {
    const start=src.indexOf("function "+name+"(");
    assert.ok(start>=0,name);
    const body=src.indexOf("{",start);
    let depth=1;
    for (let i=body+1;i<src.length;i++) {
        if (src[i]==="{") depth++;
        if (src[i]==="}" && --depth===0) return src.slice(start,i+1);
    }
    throw Error("method not closed: "+name);
}
const wanted={id:"headphones",description:"Headphones"};
const other={id:"speakers",description:"Speakers",isDefault:true};
const runtime={hdmiMonitorOutputs:[wanted,other],hdmiMonitorChoosing:false,hdmiMonitorCanChoose:false,
    hdmiMonitorDeviceId:"",defaultHdmiMonitorGain:65,hdmiMonitorGain:23,hdmiMonitorMuted:true,hdmiAudio:{device:other}};
vm.createContext(runtime);
for (const name of ["exactHdmiDevice","toggleHdmiMonitorPicker","chooseHdmiMonitor","disconnectHdmiMonitor"])
    vm.runInContext(method(name),runtime);
assert.equal(runtime.chooseHdmiMonitor("headphones"),false,"no selection with HDMI closed");
runtime.hdmiMonitorCanChoose=true;
assert.equal(runtime.chooseHdmiMonitor("headphones"),false,"armed picker requires an explicit gesture");
assert.equal(runtime.toggleHdmiMonitorPicker(),true);
assert.equal(runtime.chooseHdmiMonitor("ghost"),false);
runtime.hdmiMonitorOutputs.push({id:"headphones",description:"Ambiguous"});
assert.equal(runtime.chooseHdmiMonitor("headphones"),false,"duplicate ID rejected");
runtime.hdmiMonitorOutputs.pop();
assert.equal(runtime.chooseHdmiMonitor("headphones"),true);
assert.equal(runtime.hdmiAudio.device,wanted);
assert.equal(runtime.hdmiMonitorChoosing,false);
assert.equal(runtime.hdmiMonitorDeviceId,"headphones");
runtime.hdmiMonitorOutputs=[other];
assert.equal(runtime.exactHdmiDevice("headphones"),null,"do not fall back to default output");
runtime.disconnectHdmiMonitor();
assert.equal(runtime.hdmiMonitorDeviceId,"");
assert.equal(runtime.hdmiMonitorGain,65);
assert.equal(runtime.hdmiAudio.device,wanted,"disarm, never write default/null device to AudioOutput");
assert.match(src,/hdmiMonitorAttached: hdmiMonitorCanChoose && !!hdmiMonitorDevice\s*&& !!media\?\.uri && String\(player\.source\) === media\.uri/);
assert.match(src,/audioOutput: preview\.hdmiMonitorAttached && hdmiAudio\.device\.id === preview\.hdmiMonitorDeviceId\s*\? hdmiAudio : null/);
assert.match(src,/muted: !preview\.hdmiMonitorAttached \|\| !preview\.playing \|\| preview\.hdmiMonitorMuted/);
assert.match(src,/onHdmiMonitorCanChooseChanged: if \(!hdmiMonitorCanChoose\) disconnectHdmiMonitor\(\)/);
assert.match(src,/onTicketChanged: if \(hdmiMonitorDeviceId\) disconnectHdmiMonitor\(\)/);
assert.match(deck,/hdmiMonitorAvailable: deck\.contextTrayHdmiLinked && deck\.contextTrayCanPresentVideo/);
assert.match(deck,/contextTrayHdmiLinked: contextTrayHdmiSelected && digitalCordBank\.opticalHdmiLinked/);
assert.doesNotMatch(src,/defaultAudioOutput/);
console.log("PASS exact HDMI DVD audio picker, selected-device guard, mute and fail-closed detachment");
