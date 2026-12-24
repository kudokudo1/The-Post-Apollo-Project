const assert=require('node:assert/strict'),fs=require('node:fs'),vm=require('node:vm'),path=require('node:path');
const source=fs.readFileSync(path.join(__dirname,'../../widgets/MediaDeckW.qml'),'utf8');
const slice=(from,to)=>source.slice(source.indexOf(from),source.indexOf(to,source.indexOf(from)));
const capture={menuOpen:true,px7Detached:false,rightSidePanelOpen:true,rightSidePanel:{item:{transport:{}}},recorderOrbFeature:true,
    recorderInputPickerOpen:true,recorderOutputPickerOpen:false,recorderOrbInputRequested:true,recorderOrbInputForce:true,
    recorderOrbOutputRequested:false,recorderTakeBrowserOpen:false,recorderOutputDeviceId:'exact',recorderMixerMuted:false};
vm.runInNewContext(slice('    function toggleRecorderOutputPicker()', '    function chooseRecorderOutput('),capture);
assert.equal(capture.toggleRecorderOutputPicker(),true);
assert.equal(capture.recorderOrbOutputRequested,true);
assert.equal(capture.recorderOrbInputRequested,false);
assert.equal(capture.recorderOrbInputForce,false);
assert.equal(capture.recorderTakeBrowserOpen,true);
// When the lid is raised/presentation busy no consumer has cleared the
// request yet. Another actual toggle must cancel it, not leave a stale latch.
assert.equal(capture.toggleRecorderOutputPicker(),true);
assert.equal(capture.recorderOrbOutputRequested,false);
assert.equal(capture.recorderTakeBrowserOpen,true);
assert.equal(capture.recorderOutputDeviceId,'exact');
assert.equal(capture.recorderMixerMuted,false);
assert.equal(capture.toggleRecorderOutputPicker(),true);
assert.equal(capture.recorderOrbOutputRequested,true);
const accept=slice('                function acceptOrbOutputRequest()', '                property real orbReturnProgress:');
const calls=[], deck={recorderTakeBrowserOpen:true,recorderOrbOutputRequested:true};
const menu={orbOutputReady:true,deck,orbOutputMode:false,orbMediaFace:'tape',targetOrbFace:face=>calls.push(face)};
vm.runInNewContext(accept,menu);
menu.acceptOrbOutputRequest();assert.deepEqual(calls,['output']);assert.equal(deck.recorderOrbOutputRequested,false);
deck.recorderOrbOutputRequested=true;menu.orbOutputMode=true;menu.acceptOrbOutputRequest();assert.deepEqual(calls,['output','tape']);
menu.orbOutputReady=false;deck.recorderOrbOutputRequested=true;menu.acceptOrbOutputRequest();assert.equal(deck.recorderOrbOutputRequested,true);
assert.match(source,/const allowed=maySwitch && !sideRecorderCapture.busy && !sideRecorderCapture.recording\s*&& !sideRecorderCapture.capturedVoiceOGraphBlank/);
capture.recorderOrbFeature=false;capture.recorderOutputPickerOpen=false;
assert.equal(capture.toggleRecorderOutputPicker(),true);
assert.equal(capture.recorderOutputPickerOpen,true);assert.equal(capture.recorderTakeBrowserOpen,false);
assert.equal(capture.toggleRecorderOutputPicker(),true);assert.equal(capture.recorderOutputPickerOpen,false);
console.log('PX7_SPEAKER_ORB_TOGGLE_PASS');
