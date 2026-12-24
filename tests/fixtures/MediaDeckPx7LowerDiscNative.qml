import QtQuick
import Quickshell
import "widgets"
ShellRoot {
 id: test
 MediaDeckW { id: deck; menuOpen:true; selectedOutput:Quickshell.screens[0]; panelWidth:360; panelLeftMargin:500; splitHifiPlayers:false; rightSidePanelOpen:true; anchors.top:true; anchors.left:true }
 property int ticks:0
 function find(p,n) {if(!p)return null;if(p.objectName===n)return p;for(const c of p.children??[]){const h=find(c,n);if(h)return h;}return null;}
 Timer { id: timer; running:true; repeat:true; interval:200; onTriggered:try {
     if (++test.ticks>120) throw Error("timeout waiting for lower mouth");
     const panel=test.find(deck.contentItem,"mediaDeckRightSidePanel"), mouth=test.find(deck.contentItem,"mediaDeckPx7MiniDisc");
     if (!panel?.item || !mouth?.ready || !deck.px7LowerDiscIntakeReady) return;
     const full=panel.item.recorderDiscWellDiameter, slot=mouth.portOnOutput;
     if (slot.x<0) { deck.layoutPositionOutput=deck.screen.name; deck.panelLeftMargin=650; return; }
     console.info("PX7_LOWER_DISC_DIMENSIONS",full,slot.width,deck.physicalDiscFullDiameter,"chassis",deck.rightSidePanelWidth,"speaker",deck.speakerModuleWidth,"rightlimit",deck.recorderTapeRightLimit,"left",deck.recorderTapeLeft,"socket",slot);
     if (!(full>48 && slot.width>32)) throw Error("no physical disc room");
     const mini=Object.freeze({kind:"mini-cdr",identity:"stock:mini-cdr",ref:"",number:0,diameter:full*2/3,artwork:"mini"});
     const screen=deck.screen;
     function feed(disc) {
       const d=disc.diameter;
       const surface={disc,parkedOutput:screen,parkedRect:Qt.rect(0,0,d,d),discGrabOffset:Qt.point(d/2,d/2),retireExact:exact=>{if(surface.disc!==exact)return false;surface.disc=null;return true;}};
       return deck.offerPx7LowerDisc(surface,disc,Qt.point(slot.x+slot.width/2,slot.y+d/2),true);
     }
     if (!feed(mini) || deck.px7TopSeat!==mini || deck.recorderTakeBrowserOpen) throw Error("closed dome reciprocal mini loading failed");
     const ordinary=Object.freeze({kind:"data-cdr",identity:"stock:data-cdr",ref:"",number:0,diameter:full,artwork:"data"});
     if (slot.width+.01<full || !feed(ordinary) || deck.px7TopSeat!==ordinary) throw Error("full ordinary disc failed at measured throat");
     const tape=test.find(deck.contentItem,"mediaDeckPx7CassetteSlot");
     if (Math.abs(tape.x+tape.tapeWidth/2-(mouth.x+mouth.width/2))>.01 && tape.tapeWidth>0) throw Error("cassette and common throat centers disagree");
     const exit=deck.recorderDiscMouth(null,ordinary); if (Math.abs(exit.x-slot.x-slot.width/2)>.01) throw Error("reciprocal exit center disagrees");
     const voice=Object.freeze({kind:"voice-o-graph",identity:"stock:voice-o-graph",ref:"",number:0,diameter:full*2/3,artwork:"voice"});
     if (feed(voice)) throw Error("voice accepted below");
     if (deck.px7LowerEjectReceipt!==ordinary || mouth.externalMouthReceipt!==ordinary
           || deck.ejectPx7LowerDisc(mini) || !deck.ejectPx7LowerDisc(ordinary)
           || deck.px7TopSeat!==mini || deck.recorderTakeBrowserOpen) throw Error("exact lower-mouth eject refused or wrong stack mutation");
     timer.running=false;console.info("PX7_LOWER_DISC_NATIVE_PASS");Qt.exit(0);
 }catch(e){timer.running=false;console.error("PX7_LOWER_DISC_NATIVE_FAIL",String(e));Qt.exit(1);}}
}
