const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");
const qml = fs.readFileSync(path.join(__dirname, "../../widgets/MediaDeckTrayWifiAntenna.qml"), "utf8");
function binding(name) {
    return qml.match(new RegExp("readonly property bool " + name + ": ([\\s\\S]+?)(?=\\n    (?:readonly|property|function|//))"))[1];
}
const near = qml.match(/function pointNearMouth\(p\) \{[^]+?\n    \}/)[0];
const eject = qml.match(/function unplugAntenna\(\) \{[^]+?\n    \}/)[0];
const output = {};
const world = {
    antennaSeated: true, collarLocked: true, visible: true,
    controlsReady: true, attachedToHiFi: true, workScreen: output,
    desktopReleased: false, desktopParked: false, looseScreen: null,
    workMouth: { x: 42, y: 70 }, pocket: { scale: 1 },
    desktopGear: {workOn: screen => screen === output},
    parkOnOutput: (x,y) => ({x,y}), closeStatus() {}
};
for (const name of ["socketWorkspaceReady", "desktopMastWork", "workspaceInputReady"]) {
    const script = new vm.Script(binding(name));
    Object.defineProperty(world,name,{get() {return script.runInNewContext(world);}});
}
const accepts=vm.runInNewContext("("+near+")",world);
assert.equal(accepts({x:39,y:70}),true);
assert.equal(accepts({x:45,y:70}),false,"approach behind mating plane cannot snap through socket");
const unplug = vm.runInNewContext("(" + eject + ")",world);
assert.equal(unplug(),false,"locked mast cannot eject");
world.collarLocked=false;
assert.equal(unplug(),true);
assert.equal(world.looseScreen,output);
assert.equal(world.looseNose.x,26);
assert.equal(world.looseNose.y,70);
assert.equal(world.workspaceInputReady,true);
assert.equal(world.desktopMastWork,false,"mounted workspace owns drag with socket available");
world.controlsReady=false;
assert.equal(world.desktopMastWork,true,"release persists across a temporarily unavailable socket");
assert.equal(world.workspaceInputReady,true,"loose mast retains its input mask");
world.attachedToHiFi=false;
world.visible=false;
assert.equal(world.desktopMastWork,true,"loose mast stays live on a surviving work output");
world.desktopParked=true;
assert.equal(world.desktopMastWork,false,"desktop parking owns input while parked");
world.desktopParked=false;
world.visible=true;
world.controlsReady=true;
world.attachedToHiFi=true;
assert.equal(world.desktopMastWork,false,"docked socket takes back drag/reseat handling");
world.controlsReady=false;
world.desktopGear={workOn: () => false};
assert.equal(world.workspaceInputReady,true,"loose antenna itself survives after workspace closure; hit region remains hardware-only");
console.log("PASS PX-3 physical antenna eject, loose input ownership, and mounted return");
