const assert=require("node:assert/strict"), fs=require("node:fs"), vm=require("node:vm"), path=require("node:path");
const source=fs.readFileSync(path.join(__dirname,"../../widgets/MediaDeckTrayWifiAntenna.qml"),"utf8");
const evaluator=(name,ctx)=>{
    const expression=source.match(new RegExp("readonly property (?:bool|color) "+name+": ([\\s\\S]*?)\\n        [^ ]"))[1];
    return vm.runInNewContext(expression,ctx);
};
const ctx={mastForm:{headY:14},litHardware:false,Colors:{red:"red",magenta:"magenta",orange:"orange",cyan:"cyan"},
    pressed:false,antenna:{workspaceArt:false,internetIntentEnabled:false,ownedAccessReady:false,connected:false}};
const update=()=>{
    ctx.fullyRetracted=evaluator("fullyRetracted",ctx);
    ctx.accessObserved=evaluator("accessObserved",ctx);
};
update();
assert.equal(evaluator("showingStateLight",ctx),true);
assert.equal(evaluator("interactionInk",ctx),"red");
for (const length of [13,1]) {
    ctx.mastForm.headY=length;
    update();
    assert.equal(evaluator("showingStateLight",ctx),false);
    assert.equal(evaluator("interactionInk",ctx),"transparent");
}
ctx.pressed=ctx.litHardware=true;
assert.equal(evaluator("showingStateLight",ctx),false,"grip hover/press is no longer a network/status lamp");
assert.equal(evaluator("interactionInk",ctx),"transparent");
ctx.pressed=ctx.litHardware=false;
ctx.antenna.internetIntentEnabled=ctx.antenna.ownedAccessReady=true;
update();
assert.equal(evaluator("showingStateLight",ctx),false,"an acknowledged lease cannot prove a Wi-Fi link");
ctx.antenna.connected=true;
update();
assert.equal(evaluator("showingStateLight",ctx),true);
assert.equal(evaluator("interactionInk",ctx),"cyan");
ctx.mastForm.headY=14;
update();
assert.equal(evaluator("interactionInk",ctx),"red","mechanical retract takes precedence");
assert.match(source,/internetIntentEnabled: !desktopParked && enforcementReady && attachedToHiFi\s*&& antennaSeated && shaftRaised/);
console.log("PX-3 antenna tip preserves red retraction and observed cyan independently of grip interaction");
