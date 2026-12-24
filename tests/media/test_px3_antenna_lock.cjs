const assert=require("node:assert/strict"),fs=require("node:fs"),vm=require("node:vm"),path=require("node:path");
const source=fs.readFileSync(path.resolve(__dirname,"../../widgets/MediaDeckTrayWifiAntenna.qml"),"utf8");
function method(name) {
 const start=source.indexOf("    function "+name+"(");
 assert.ok(start>=0,name); let left=source.indexOf("{",start),depth=0;
 for(let i=left;i<source.length;i++){if(source[i]==="{")depth++; if(source[i]==="}"&&--depth===0)return source.slice(start,i+1);}
 throw Error("missing method");
}
const c={controlsReady:true,antennaSeated:true,collarLocked:true,desktopParked:false,attachedToHiFi:true,shaftRaised:false,statusOpen:true,workspaceArt:false,socketWorkspaceReady:false,
 bands:["AUTO","2.4 GHz","5 GHz","6 GHz"],bandIndex:0,pitchStops:[0,-24,24,48],elbowSweep:-9,elbowPitch:0,tuningRequested(){events++}, closeStatus(){this.statusOpen=false}};
let events=0;
Object.defineProperties(c,{tuningAllowed:{get:()=>c.controlsReady&&c.antennaSeated&&!c.collarLocked&&!c.desktopParked},preferredBand:{get:()=>c.bands[c.bandIndex]}});
for(const n of ["lockCollar","releaseStep","chooseBand","tiltStep","aimElbow","setShaftRaised","requestHiFiAccess","unplugAntenna"])vm.runInNewContext(method(n),c);
c.setShaftRaised(true);assert.equal(c.shaftRaised,false);
assert.equal(c.chooseBand(2),false);assert.equal(c.elbowPitch,0);
c.aimElbow(40,20);assert.equal(c.elbowSweep,-9);
assert.equal(c.unplugAntenna(),false);assert.equal(c.antennaSeated,true);
assert.equal(c.releaseStep(),true);assert.equal(c.collarLocked,false);assert.equal(c.antennaSeated,true);
c.setShaftRaised(true);assert.equal(c.shaftRaised,true);
assert.equal(c.chooseBand(2),true);assert.equal(c.preferredBand,"5 GHz");assert.equal(c.elbowPitch,24);
assert.equal(c.tiltStep(1),true);assert.equal(c.preferredBand,"6 GHz");assert.equal(c.elbowPitch,48);
c.lockCollar();c.requestHiFiAccess();assert.equal(c.shaftRaised,true);
assert.equal(c.releaseStep(),true,"first right-click only loosens");
assert.equal(c.antennaSeated,true);assert.equal(c.shaftRaised,true);
assert.equal(c.releaseStep(),true,"second explicit release ejects");
assert.equal(c.antennaSeated,false);assert.equal(c.releaseStep(),false);
assert.equal(events,2);
assert.match(source,/antenna.antennaSeated=true;\s*antenna.collarLocked=true;/);
assert.match(source,/onDoubleClicked: mouse => \{ if \(mouse.button===Qt.RightButton\) mouse.accepted=true; \}/);
assert.match(source,/if \(mouse.button===Qt.MiddleButton\) antenna.toggleStatus\(\)/);
assert.doesNotMatch(source,/antenna\.unplugAntenna\(\)/);
assert.doesNotMatch(source,/radio\.wifiEnabled\s*=/);
assert.match(source,/wheel.accepted=antenna.tuningAllowed/);
console.log("PASS locked tuning and access, first loosen preserves seat, second eject, re-seat locks, middle manager, pitch band selection");
