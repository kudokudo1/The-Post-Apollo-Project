import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot {
 id: witness
 property int phase: 0
 property int ticks: 0
 property bool dispatching: false
 property var keys
 property real originalKeyX
 property real originalChassis
 property real openX
 property var firstHost
 TestEvent { id: pointer }
 MediaDeckW {
  id: deck; menuOpen: true; selectedOutput: Quickshell.screens[0]
  panelWidth: Number(Quickshell.env("PA_CONTEXT_WIDTH"))
  panelLeftMargin: Number(Quickshell.env("PA_CONTEXT_MARGIN") || "200")
  splitHifiPlayers: false; opticalOpen: true
  anchors.top: true; anchors.left: true
 }
 function find(parent,name) {
  if (!parent) return null;
  if (parent.objectName === name) return parent;
  for (const c of parent.children ?? []) { const here = find(c,name); if (here) return here; }
  return null;
 }
 function n(name) { return find(deck.contentItem,name); }
 function click(item,button=Qt.LeftButton) {
  if (!item?.visible) return false;
  dispatching=true;
  try { return pointer.mouseClick(item,Math.max(1,item.width/2-2),item.height/2,button,Qt.NoModifier,0); }
  finally { dispatching=false; }
 }
 function fail(m) { console.error("CONTEXT_TRAY_FAIL", phase, m); Qt.exit(1); }
 Timer {
  running: true; repeat: true; interval: 145
  onTriggered: {
   if(witness.dispatching)return;
   const tray=witness.n("mediaDeckContextTray");
   const soul=witness.n("managedSoulInformation");
   const prism=witness.n("managedPrismInformation");
   const tess=witness.n("tesseractMenu");
   const frame=witness.n("mediaDeckHousingFrame");
   const shown=[soul,prism,tess].filter(m=>m?.visible);
   const external = deck.panelLeftMargin >= 175;
   if(++witness.ticks>120) return witness.fail(JSON.stringify([tray?.x,tray?.width,shown.map(x=>x.objectName)]));
   switch(witness.phase) {
    case 0:
     witness.keys = ["mediaDeckRightPanelKey","mediaDeckSideMixerKey","mediaDeckReceiverBayKey"].map(witness.n);
     if (!tray || witness.keys.some(x=>!x?.visible)) return;
     witness.originalKeyX=witness.keys[0].x;
     witness.originalChassis=frame.x+deck.margins.left;
     if (tray.width!==0) return witness.fail("opened without requested menu");
     if (witness.click(witness.n("managedHeaderCube"),Qt.MiddleButton)) witness.phase++;
     return;
    case 1:
     if(!tess?.visible || !tray.enabled) return;
     if(shown.length!==1 || !tess.incrementalReady || !tess.dimensionEnabled || tray.width < 160)
         return witness.fail("lost existing Tesseract dimension controls");
     if(external && (!(tray.x+tray.width===frame.x) || !witness.keys.every(x=>x.x===witness.originalKeyX-tray.width))
         || !external && (tray.x<=frame.x || witness.keys.some(x=>x.x!==witness.originalKeyX)))
         return witness.fail("left tray or real actuator alignment");
     if(frame.x+deck.margins.left!==witness.originalChassis) return witness.fail("chassis shifted");
     witness.firstHost=tess.parent;
     if(witness.click(witness.n("managedHeaderPrism"))) witness.phase++;
     return;
    case 2:
     if(!prism?.visible) return;
     if(shown.length!==1||prism.parent!==witness.firstHost||!prism.prismContextSurface)
         return witness.fail("Prism did not reuse tray");
     if(witness.click(witness.n("managedHeaderPrism"))) witness.phase++;
     return;
    case 3:
     if(tray.width!==0) return;
     if(witness.click(witness.n("managedHeaderSoul"))) witness.phase++;
     return;
    case 4:
     if(!soul?.visible || !tray.enabled) return;
     if(shown.length!==1||soul.parent!==witness.firstHost||!soul.title.includes("SOUL"))
         return witness.fail("Soul did not reuse tray");
     if (witness.click(witness.keys[1])) witness.phase++;
     return;
    case 5:
     if(!deck.sideMixerOpen) return;
     if (witness.click(witness.keys[2])) witness.phase++;
     return;
    case 6:
     if(deck.receiverBayOpen) return;
     if (witness.click(witness.keys[0])) witness.phase++;
     return;
    case 7:
     if(!deck.rightSidePanelOpen) return;
     console.info("CONTEXT_TRAY_PASS",deck.panelWidth,external?"outside":"inside", "shared menu + independent hardware");
     Qt.exit(0);
   }
  }
 }
}
