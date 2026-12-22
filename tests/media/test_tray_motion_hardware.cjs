const fs=require("node:fs"),path=require("node:path"),vm=require("node:vm"),assert=require("node:assert/strict");
const read=f=>fs.readFileSync(path.resolve(__dirname,"../../widgets",f),"utf8");
const deck=read("MediaDeckW.qml");
const code=deck.slice(deck.indexOf("    function trayPortRevealed("),deck.indexOf("    readonly property bool trayUsbExposed:"));
const c={trayHardwarePainted:true,contextTray:{width:0},get trayHardwareExposedWidth(){return this.contextTray.width;}};
vm.runInNewContext(code,c);
const g={};vm.runInNewContext(read("MediaDeckTrayHdmiRail.js").replace(/^\.pragma library/,""),g);
for(const full of [191,229,289,325]){
 const rail=g.place(full,9,26.4,30.36,46);
 for(const [x,w] of [[rail.usbX,26.4],[rail.hdmiX,30.36],[rail.micX,26.4]]){
   // Mouth appears when its footprint clears the parent, not on arrival.
   c.contextTray.width=x+w-.5;assert.equal(c.trayPortRevealed(x,w),false);
   c.contextTray.width=x+w+.5;assert.equal(c.trayPortRevealed(x,w),true);
   c.contextTray.width=full;assert.equal(c.trayPortRevealed(x,w),true);
   c.trayHardwarePainted=false;assert.equal(c.trayPortRevealed(x,w),false);c.trayHardwarePainted=true;
 }
}
assert.match(deck,/TrayHdmiRail.place\(contextTrayShellWidth,/);
assert.match(deck,/chassisWidth: deck.contextTrayShellWidth\s+exposedWidth: deck.trayHardwareExposedWidth/);
assert.match(deck,/dataEpoch:trayUsbExposed \? trayUsbEpoch : 0/);
assert.match(deck,/visible:!!actual && trayPatchIn.visible && trayAudio.presented,\s+painted:!!actual && trayPatchIn.visible/);
const a=read("MediaDeckTrayWifiAntenna.qml");
assert.match(a,/visible: antenna.desktopParked \? !!screen\s+: antenna.desktopMastWork \|\| \(antenna.workspaceArt && antenna.visible\)/);
assert.match(a,/mask: antenna.workspaceInputReady \? liveMask : emptyMask/);
assert.match(a,/id: workspaceGrip\s+anchors.fill: parent\s+enabled: antenna.workspaceInputReady/);
const p={};vm.runInNewContext(read("MediaDeckTypedCordPolicy.js").replace(/^\.pragma library/,""),p);
const rows=[{key:"tray:hdmi",visible:true,kind:"hdmi",seat:{x:20,y:30},accepting:false}];
assert.equal(p.admitted(rows,{},"tray:hdmi","hdmi","h"),null);
assert.equal(p.admitted(rows,{"tray:hdmi":"h"},"tray:hdmi","hdmi","h"),rows[0]);
assert.equal(p.nearest(rows,{"tray:hdmi":"h"},{x:20,y:30},"hdmi","h"),null);
rows[0].accepting=true;assert.equal(p.nearest(rows,{},rows[0].seat,"hdmi","h"),rows[0]);
console.log("PX-3 hardware reveal and independent interaction/data gates pass");

assert.match(a,/workspaceInputReady: desktopParked \|\| desktopMastWork \|\| controlsReady/);
assert.match(a,/desktopMastWork: desktopReleased && !antennaSeated && !desktopParked/);
assert.match(a,/readonly property bool internetIntentEnabled: !desktopParked && enforcementReady/);
