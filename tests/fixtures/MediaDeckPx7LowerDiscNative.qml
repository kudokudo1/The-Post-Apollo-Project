import QtQuick
import Quickshell
import Quickshell.Wayland
import "widgets"
ShellRoot {
 id: test
 MediaDeckW { id: deck; menuOpen:true; selectedOutput:Quickshell.screens[0]; panelWidth:360; panelLeftMargin:500; splitHifiPlayers:false; rightSidePanelOpen:false; anchors.top:true; anchors.left:true }
 property int ticks:0
 property int phase:0
 property bool opened:false
 property rect tuckedSlot
 property var looseOwner:null
 property var firstSurface:null
 property var firstReceipt:null
 property var secondSurface:null
 property var secondReceipt:null
 property point mouthPoint
 property point lastToken
 property int motionSamples:0
 property var edgeReceipt:null
 property rect edgeRect
 MediaDeckEjectedTakeDisc {id: edgeSurface;output:deck.screen;workingMode:true}
 PanelWindow {
    id: neighbor
    screen: deck.screen
    visible: test.phase>0
    anchors.top:true; anchors.left:true
    margins.left:Math.max(0,test.mouthPoint.x-90)
    margins.top:Math.max(0,test.mouthPoint.y+12)
    implicitWidth:180; implicitHeight:180
    color:"#668877"
    WlrLayershell.layer:WlrLayer.Top
    exclusionMode:ExclusionMode.Ignore
 }
 function findOwner(node,seen) {
    if(!node||seen.has(node))return null; seen.add(node);
    if(node.objectName==="mediaDeckLooseDiscOwner")return node;
    for(const child of Array.from(node.children??[]).concat(Array.from(node.data??[]))) {
        const hit=findOwner(child,seen);if(hit)return hit;
    }
    return null;
 }
 function overlap(a,b){return a.x<b.x+b.width&&a.x+a.width>b.x&&a.y<b.y+b.height&&a.y+a.height>b.y;}

 function find(p,n) {if(!p)return null;if(p.objectName===n)return p;for(const c of p.children??[]){const h=find(c,n);if(h)return h;}return null;}
 Timer { id: timer; running:true; repeat:true; interval:40; onTriggered:try {
     if (++test.ticks>600) throw Error("timeout waiting for lower mouth");
     if(test.phase===1){
        const s=test.firstSurface, token=test.find(s.contentItem,"mediaDeckDesktopTakeToken");
        if(!s||!token||s.disc!==test.firstReceipt||s.parkedOutput!==deck.screen)throw Error("first exact portable owner lost");
        if(Math.abs(token.x+token.width/2-test.mouthPoint.x)>.1||s.portableLayer!=="overlay")throw Error("fall diverted or behind neighbor");
        if(s.recorderFallActive){
            if(token.y+.1<test.lastToken.y)throw Error("fall reversed");
            test.lastToken=Qt.point(token.x,token.y);test.motionSamples++;return;
        }
        if(test.motionSamples<1||!test.overlap(s.parkedRect,Qt.rect(neighbor.margins.left,neighbor.margins.top,180,180)))throw Error("actual vertical motion/neighbor overlap missing: "+test.motionSamples+" disc="+JSON.stringify(s.parkedRect)+" neighbor="+JSON.stringify(Qt.rect(neighbor.margins.left,neighbor.margins.top,180,180)));
        // Existing unrelated parked disc: simulate a prior user's drag out
        // of its pile without talking to any external app/service.
        s.ejectPile="";
        if(!deck.ejectPx7LowerDisc(test.secondReceipt))throw Error("overlapping loose receipt blocked direct eject");
        test.secondSurface=test.looseOwner.windows.find(w=>w.disc===test.secondReceipt);
        if(!test.secondSurface||deck.px7TopSeat||!test.overlap(s.parkedRect,test.secondSurface.parkedRect))throw Error("second exact disc was diverted or retained in stack");
        test.phase=2;return;
     }
     if(test.phase===2){
        const s=test.secondSurface;
        if(s.recorderFallActive)return;
        if(s.disc!==test.secondReceipt||test.firstSurface.disc!==test.firstReceipt||s.portableLayer!=="overlay"||s.downwardMouthY!==0||!s.pilePickable)throw Error("loose exact custody or accessible landing lost");
        const edge=s.planRecorderFall(Qt.point(deck.screen.width-3,deck.screen.height-3),test.firstReceipt.diameter);
        if(!edge?.edge||edge.rect.x<4||edge.rect.y<4||edge.rect.x+edge.rect.width>deck.screen.width-4||edge.rect.y+edge.rect.height>deck.screen.height-4)throw Error("edge recovery cannot remain reachable");
        console.info("PX7_LOWER_DISC_EJECT",test.motionSamples,JSON.stringify(test.firstSurface.parkedRect),JSON.stringify(s.parkedRect),JSON.stringify(edge.rect));
        test.edgeReceipt=Object.freeze({kind:"data-cdr",identity:"fixture:edge-disc",diameter:test.firstReceipt.diameter,artwork:Qt.resolvedUrl("assets/media/data-cdr-blank.svg")});
        test.edgeRect=edge.rect;
        if(!edgeSurface.launchRecorderReceipt(test.edgeReceipt,Qt.point(deck.screen.width-3,deck.screen.height-3),null,true))throw Error("native edge launch refused");
        test.phase=3;return;
     }
     if(test.phase===3){
        if(edgeSurface.recorderFallActive)return;
        const r=edgeSurface.parkedRect;
        if(edgeSurface.disc!==test.edgeReceipt||Math.abs(r.x-test.edgeRect.x)>.1||Math.abs(r.y-test.edgeRect.y)>.1||edgeSurface.downwardMouthY!==0||edgeSurface.portableLayer!=="overlay")throw Error("native screen edge landing disagrees");
        timer.running=false;console.info("PX7_LOWER_DISC_NATIVE_PASS");Qt.exit(0);return;
     }
     const panel=test.find(deck.contentItem,"mediaDeckRightSidePanel"), mouth=test.find(deck.contentItem,"mediaDeckPx7MiniDisc");
     if (!panel?.item || !mouth || !deck.screen) return;
     if (!test.opened) {
         if (test.ticks<15) return;
         test.tuckedSlot=mouth.portOnOutput;
         deck.rightSidePanelOpen=true; test.opened=true; return;
     }
     if (!mouth.ready || !deck.px7LowerDiscIntakeReady) return;
     const actual=mouth.mapToItem(deck.contentItem,0,0);
     const live=Qt.point(actual.x+deck.margins.left,actual.y+deck.dragScreenTop);
     console.info("PX7_MOUTH_POSE",test.tuckedSlot,mouth.portOnOutput,live);
     if (Math.abs(live.x-mouth.portOnOutput.x)>.01 || Math.abs(live.y-mouth.portOnOutput.y)>.01) throw Error("stale PX7 mouth target after opening");
     const full=panel.item.recorderDiscWellDiameter, slot=mouth.portOnOutput;
     if (slot.x<0) { deck.layoutPositionOutput=deck.screen.name; deck.panelLeftMargin=650; return; }
     const owner=test.findOwner(deck,new Set())??test.findOwner(deck.contentItem,new Set());
     if(!owner) throw Error("native loose owner unavailable");
     test.looseOwner=owner;
     console.info("PX7_LOWER_DISC_DIMENSIONS",full,slot.width,deck.physicalDiscFullDiameter,"chassis",deck.rightSidePanelWidth,"speaker",deck.speakerModuleWidth,"rightlimit",deck.recorderTapeRightLimit,"left",deck.recorderTapeLeft,"socket",slot);
     if (!(full>48 && slot.width>32)) throw Error("no physical disc room");
     const mini=Object.freeze({kind:"mini-cdr",identity:"stock:mini-cdr",ref:"",number:0,diameter:full*2/3,artwork:Qt.resolvedUrl("assets/media/mini-cdr-blank.svg")});
     const screen=deck.screen;
     function feed(disc, at) {
       const d=disc.diameter;
       const surface={disc,parkedOutput:screen,parkedRect:Qt.rect(0,0,d,d),discGrabOffset:Qt.point(d/2,d/2),retireExact:exact=>{if(surface.disc!==exact)return false;surface.disc=null;return true;}};
       return deck.offerPx7LowerDisc(surface,disc,at ?? Qt.point(slot.x+slot.width/2,slot.y+d/2),true);
     }
     const ghost=Qt.point(slot.x+slot.width/2+172,slot.y+mini.diameter/2);
     if (feed(mini,ghost) || deck.px7TopSeat) throw Error("accepted disc at ghost location over PX5");
     if (!feed(mini) || deck.px7TopSeat!==mini || deck.recorderTakeBrowserOpen) throw Error("closed dome reciprocal mini loading failed");
     const ordinary=Object.freeze({kind:"data-cdr",identity:"stock:data-cdr",ref:"",number:0,diameter:full,artwork:Qt.resolvedUrl("assets/media/data-cdr-blank.svg")});
     if (slot.width+.01<full || !feed(ordinary) || deck.px7TopSeat!==ordinary) throw Error("full ordinary disc failed at measured throat");
     const tape=test.find(deck.contentItem,"mediaDeckPx7CassetteSlot");
     if (Math.abs(tape.x+tape.tapeWidth/2-(mouth.x+mouth.width/2))>.01 && tape.tapeWidth>0) throw Error("cassette and common throat centers disagree");
     const exit=deck.recorderDiscMouth(null,ordinary); if (Math.abs(exit.x-slot.x-slot.width/2)>.01) throw Error("reciprocal exit center disagrees");
     const voice=Object.freeze({kind:"voice-o-graph",identity:"stock:voice-o-graph",ref:"",number:0,diameter:full*2/3,artwork:"voice"});
     if (feed(voice)) throw Error("voice accepted below");
     if (deck.px7LowerEjectReceipt!==ordinary || mouth.externalMouthReceipt!==ordinary
           || deck.ejectPx7LowerDisc(mini) || !deck.ejectPx7LowerDisc(ordinary)
           || deck.px7TopSeat!==mini || deck.recorderTakeBrowserOpen) throw Error("exact lower-mouth eject refused or wrong stack mutation");
     test.firstReceipt=ordinary;test.secondReceipt=mini;test.mouthPoint=exit;
     test.firstSurface=owner.windows.find(w=>w.disc===ordinary);
     if(!test.firstSurface||!test.firstSurface.recorderFallActive)throw Error("lower fall not started on exact owner");
     test.lastToken=Qt.point(exit.x-full/2,exit.y-full);test.phase=1;
 }catch(e){timer.running=false;console.error("PX7_LOWER_DISC_NATIVE_FAIL",String(e),e.stack);Qt.exit(1);}}
}
