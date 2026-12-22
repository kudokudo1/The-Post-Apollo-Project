const assert=require("node:assert/strict"),fs=require("node:fs"),path=require("node:path"),vm=require("node:vm");
const read=p=>fs.readFileSync(path.join(__dirname,"../..",p),"utf8");
const text=read("widgets/MediaDeckWidgetPatchBay.qml");
const expression=text.match(/readonly property bool stockMicrophoneSeated: ([^]+?)\n    readonly property/)[1];
const evaluate=(microphone,detachedHardware=false)=>vm.runInNewContext(expression,
    {microphone,detachedHardware,widgetId:"cherry"});
const exact={homeRow:{id:"cherry:mic-in"},attached:true,pulled:false};
assert.equal(evaluate(exact),true);
assert.equal(evaluate({...exact,pulled:true}),false);
assert.equal(evaluate({...exact,attached:false}),false);
assert.equal(evaluate({...exact,homeRow:{id:"other:mic-in"}}),false);
assert.equal(evaluate({...exact,homeRow:null}),false);
assert.equal(evaluate(exact,true),false);
const shell=read("shell.qml"), cherry=read("modules/HyperVoice.qml");
assert.match(shell,/microphoneHost: hospitalWindow.cherryMicrophoneBroker\s+microphoneCapsuleSeated: cherryAudioPatch.stockMicrophoneSeated/);
assert.match(cherry,/capturePathSeated: root.microphoneCapsuleSeated/);
assert.match(cherry,/onMicrophoneCapsuleSeatedChanged:[^]+?voiceSession.control\("MUTE",false\)/);
const interaction=vm.runInNewContext(read("services/speech/HyperVoiceInteraction.js")+
    "\n({initialState,step})");
let next=interaction.step(interaction.initialState(),{type:"START",session:"original",tree:"Cherry",authorized:true});
let state=next.state;
next=interaction.step(state,{type:"INPUT_RESULT",token:state.serial,session:state.session,tree:state.tree,
    settled:true,outcome:"COMPLETE",text:"approved"});
state=next.state;
assert.equal(state.phase,"THINKING");
// Mic loss lets already submitted work settle, but does not rearm capture.
state=interaction.step(state,{type:"MUTE"}).state;
const correlation={token:"original-turn"};
state=interaction.step(state,{type:"TURN_ACCEPTED",token:state.serial,session:state.session,tree:state.tree,correlation}).state;
next=interaction.step(state,{type:"TURN_RESULT",token:state.serial,session:state.session,tree:state.tree,
    settled:true,outcome:"COMMITTED",correlation,nextTurnAllowed:true,speakReply:false,text:"answer"});
assert.equal(next.state.phase,"PAUSED");
assert.equal(next.effects.length,0);
console.log("PASS exact Cherry capsule, inherited manual gate and no conversational rearm");
