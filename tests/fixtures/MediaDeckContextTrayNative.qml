import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot {
 id: witness
 TestEvent { id: pointer }
 MediaDeckW {
  id: deck; menuOpen: true; selectedOutput: Quickshell.screens[0]
  panelWidth: Number(Quickshell.env("PA_CONTEXT_WIDTH"))
  panelLeftMargin: Number(Quickshell.env("PA_CONTEXT_MARGIN") || "200")
  splitHifiPlayers: false; opticalOpen: true
  anchors.top: true; anchors.left: true
 }
 property int phase: 0
 property int ticks: 0
 property bool delivering: false
 property bool childEntered: false
 property bool childExited: false
 function find(parent,name) {
  if (!parent) return null;
  if (parent.objectName === name) return parent;
  for (const child of parent.children ?? []) { const item = find(child,name); if (item) return item; }
  return null;
 }
 function n(name) { return find(deck.contentItem,name); }
 function click(item,button=Qt.LeftButton) {
  if (!item?.visible) throw Error("missing/hidden input: " + item);
  delivering = true;
  try { pointer.mouseClick(item,item.width/2,item.height/2,button,Qt.NoModifier,0); }
  finally { delivering = false; }
 }
 function require(ok,why) { if (!ok) throw Error(why); }
 Timer {
  running:true; repeat:true; interval:180
  onTriggered: if (!witness.delivering) try {
   if (++witness.ticks>95) throw Error("timed out");
   const tray=witness.n("mediaDeckContextTray");
   const source=witness.n("mediaDeckContextTraySource");
   const back=witness.n("mediaDeckContextB");
   const compass=witness.n("mediaDeckContextTrayCompass");
   const modes=["HI-FI","HDMI","USB-C","SOUL","TESSERACT","PRISM"];
   const pages=["managedSoulInformation","tesseractMenu","managedPrismInformation"].map(witness.n);
   const shown=pages.filter(page=>page?.visible);
   if (!tray || !source || !back) return;
   const headerClose=witness.n("managedHeaderClose");
   const browserA=witness.n("mediaDeckBrowserSelectKey");
   const browserB=witness.n("mediaDeckBrowserBackKey");
   const openers=["mediaDeckContextTrayOpener","mediaDeckReceiverBayKey","mediaDeckSideMixerKey","mediaDeckRightPanelKey"].map(witness.n);
   const video=witness.n("mediaDeckTinyVideo");
   if(openers.some(item=>!item)) return;
   if (witness.phase===0) {
    const mast=witness.n("mediaDeckTrayWifiAntenna");
    const bypass=witness.n("mediaDeckTrayPictureBypassRocker");
    witness.require(openers[0].y<tray.y+tray.height/2, "Tray opener not in upper half");
    witness.require(bypass && openers.slice(1).every(item=>item.y+item.height<bypass.y),
       "rocker not below three module buttons");
    if (mast && mast.visible)
       witness.require(openers[0].y+openers[0].height<=mast.y
          && mast.y+mast.height<=Math.min(...openers.slice(1).map(item=>item.y)),
           "mast collides with opener bank");
    witness.require(openers.every(item=>item.y>=tray.y+13&&item.y+item.height<=tray.y+tray.height-13), "opener ran into bevel");
    witness.click(openers[0]);
   } else if (witness.phase>=1 && witness.phase<=6) {
    if (!tray.enabled) return;
    const current=witness.phase-1;
    witness.require(deck.contextTraySource===modes[current], "unexpected cycle "+deck.contextTraySource);
    witness.require(shown.length===(current>=3?1:0), "mode surfaces overlapped");
    if(current>=3) witness.require(shown[0]===pages[current-3], "wrong root screen");
    if(current===1 || current===2) witness.require(witness.n("mediaDeckContextTrayIdleLabel").text===modes[current]+" / NO SIGNAL", "fake signal");
    if(current===0) {
     const names=["mediaDeckContextA","mediaDeckContextB","mediaDeckContextX","mediaDeckContextY",
       "mediaDeckContextThumbstick","mediaDeckControlTraySizeTrack"];
     const hardware=names.map(witness.n);
     witness.require(!witness.n("mediaDeckContextTrayRootModes") && source.interactive,"physical Source clearance");
     witness.require(browserA && browserB && headerClose, "main deck cap family wasn't mounted");
     const starA=witness.find(browserA,"mediaDeckSelectStarEngraving");
     const starTray=witness.find(hardware[0],"mediaDeckSelectStarEngraving");
     witness.require(starA?.available && starTray?.available && starA.symbol==="four-point-star"
       && starTray.symbol===starA.symbol && !browserA.showLabel && !hardware[0].showLabel,"A legends are not shared native stars");
     witness.require(browserB.label===headerClose.label&&back.label===headerClose.label
       && browserB.showLabel&&back.showLabel,"B does not share the actual Close dagger");
     witness.require(browserA.label==="A"&&hardware[0].label==="A"
       && browserA.circularMoldedFace&&browserB.circularMoldedFace
       && hardware[0].circularMoldedFace&&back.circularMoldedFace,"existing cap mechanics changed");
     witness.require(hardware.every(item=>item && item.visible),"hardware hidden");
     witness.require(hardware[0].width===54&&hardware[1].width===36&&hardware[5].width===37,"hardware sizing");
     const circle=hardware.slice(0,4);
     witness.require(circle.every(item=>item.circularMoldedFace&&!item.beanMoldedFace&&item.width===item.height),
        "Tray hardware isn't round");
     witness.require(circle[2].width===30&&circle[3].width===32
        && witness.find(circle[2],"mediaDeckBeamPrismArtwork").width===20
        && witness.find(circle[3],"mediaDeckBeamTesseractArtwork").width===22,"Beam marks aren't enlarged");
     for(let i=0;i<circle.length;i++) for(let j=i+1;j<circle.length;j++) {
        const a=circle[i], b=circle[j];
        witness.require(Math.hypot(a.x+a.width/2-b.x-b.width/2,a.y+a.height/2-b.y-b.height/2)
          >= (a.width+b.width)/2,"round cap collision");
     }
     witness.require(circle.every(item=>item.x+item.width < hardware[4].x),"round caps crowd thumbstick");
     const box=source.mapToItem(hardware[0].parent,0,0);
     for(const item of hardware) {
      const w=item.width*item.scale,h=item.height*item.scale;
      witness.require(box.x>=item.x+w || box.x+source.width<=item.x ||
        box.y>=item.y+h || box.y+source.height<=item.y,"Source covers "+item.objectName);
     }
     console.info("CONTEXT_TRAY_GEOMETRY", deck.panelWidth,source.x,source.y,
        hardware[4].width*hardware[4].scale,hardware[4].height*hardware[4].scale,hardware[5].height);
    }
    witness.require(!!video?.adjacentAperture === (current===0 && deck.contextTrayOutside), "video aperture used by wrong source");
    if(current===3) {
      const beam=witness.n("mediaDeckContextX");
      if (!pages[0].prismHelpOpen && beam.available && !witness.childEntered) {
        witness.childEntered = true; witness.click(beam); return;
      }
      if (witness.childEntered && !witness.childExited) {
        witness.require(pages[0].prismHelpOpen, "Beam did not open contextual Prism");
        witness.childExited = true; witness.click(back); return;
      }
      witness.require(witness.childExited && !pages[0].prismHelpOpen,"B did not return to Soul root");
    }
    if(current<5) witness.click(source);
    else witness.click(back);
   } else if(witness.phase===7) {
    witness.require(deck.contextTraySource==="USB-C"&&shown.length===0&&tray.enabled,"B missed previous source");
    deck.chooseContextTrayRoot("prism");
   } else if(witness.phase===8) {
    witness.require(deck.contextTraySource==="PRISM"&&shown[0]===pages[2],"alternate Prism path");
    witness.click(source);
   } else if(witness.phase===9) {
    witness.require(deck.contextTraySource==="HI-FI"&&shown.length===0&&!deck.contextTrayNoSignal,"Hi-Fi video source not restored");
    witness.click(witness.n("mediaDeckContextThumbstick"),Qt.RightButton);
   } else {
    if (witness.phase===10) {
      witness.require(compass?.visible,"alternate picker unavailable");
      const stick=witness.n("mediaDeckContextThumbstick");
      witness.delivering=true;
      try {
        pointer.mousePress(stick,stick.width/2,stick.height/2,Qt.LeftButton,Qt.NoModifier,0);
        witness.require(stick.dragging,"enlarged stick did not grab in its cap");
        pointer.mouseMove(stick,stick.width/2-56,stick.height/2,20,Qt.LeftButton,Qt.NoModifier);
        pointer.mouseRelease(stick,stick.width/2-56,stick.height/2,Qt.LeftButton,Qt.NoModifier,0);
      } finally { witness.delivering=false; }
      witness.require(deck.contextTrayCompassIndex===1,"enlarged stick drag did not navigate the picker");
      witness.click(back);
      witness.require(!compass.visible&&deck.contextTraySource==="HI-FI","B changed source leaving picker");
      witness.click(openers[2]);
    } else if(witness.phase===11) {
      witness.require(deck.sideMixerOpen,"PX6 opener lost its action");
      witness.click(openers[3]);
    } else if(witness.phase===12) {
      witness.require(deck.rightSidePanelOpen,"PX7 opener lost its action");
      witness.click(openers[1]);
    } else if(witness.phase===13) {
      witness.require(!deck.receiverBayOpen,"Receiver opener lost its action");
      witness.click(openers[0]);
    } else {
      witness.require(!deck.contextTrayMenuOpen,"CTL opener did not tuck");
      console.info("CONTEXT_TRAY_PASS",deck.panelWidth,deck.panelLeftMargin);
      Qt.exit(0); return;
    }
   }
   witness.phase++;
  } catch(e) { console.error("CONTEXT_TRAY_FAIL",witness.phase,String(e),e.stack); Qt.exit(1); }
 }
}
