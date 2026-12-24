import QtQuick
import Quickshell
import "widgets"
import "components/Px7DiscStack.js" as Stack
import "components/Px7EncodedDisc.js" as Encoded
ShellRoot {
 id: test
 MediaDeckW { id: deck; menuOpen:true; selectedOutput:Quickshell.screens[0]; panelWidth:360; panelLeftMargin:500; splitHifiPlayers:false; recorderMicEnabled:false; rightSidePanelOpen:true; anchors.top:true; anchors.left:true }
 property int ticks:0
 property int phase:0
 property int index:0
 property var original:null
 property var first:null
 readonly property var codecs:["data-cdr","mini-cdr"]
 function find(p,n) {if(!p)return null;if(p.objectName===n)return p;for(const c of p.children??[]){const h=find(c,n);if(h)return h;}return null;}
 Timer { id: timer; running:true; repeat:true; interval:200; onTriggered:try {
     if (++test.ticks>120) throw Error("timeout waiting for encoded stock proof");
     const panel=test.find(deck.contentItem,"mediaDeckRightSidePanel"), mouth=test.find(deck.contentItem,"mediaDeckPx7MiniDisc"), owner=test.find(deck.contentItem,"mediaDeckTakeCapture");
     if (!panel?.item || !mouth?.ready || !owner || !deck.px7LowerDiscIntakeReady) return;
     const full=panel.item.recorderDiscWellDiameter,slot=mouth.portOnOutput;
     if(slot.x<0){deck.layoutPositionOutput=deck.screen.name;deck.panelLeftMargin=650;return;}
     const codec=test.codecs[test.index], p=Encoded.profileForKind(codec);
     if(test.phase===0){
       const disc=Object.freeze({kind:p.blank,identity:p.stockId,ref:"",number:0,diameter:Encoded.diameterFor(p,full),artwork:Qt.resolvedUrl("assets/media/"+p.art)});
       const d=disc.diameter,surface={disc,parkedOutput:deck.screen,parkedRect:Qt.rect(0,0,d,d),discGrabOffset:Qt.point(d/2,d/2),retireExact:exact=>{if(surface.disc!==exact)return false;surface.disc=null;return true;}};
       if(!deck.offerPx7LowerDisc(surface,disc,Qt.point(slot.x+slot.width/2,slot.y+d/2),true))throw Error("actual blank loading failed: "+codec);
       test.original=disc;test.phase++;
     } else if(test.phase===1){
       const blank=deck.px7EncodedRecordClaim;
       if(!blank || owner.probedEncodedBlank!==blank)return;
       const port=panel.item.transport;
       if(blank.codec!==p.codec || !port.encodedDiscMode || port.encodedRecordClaim!==blank || port.canAct("record") || owner.canRecord || owner.busy)throw Error("proof or source gate incorrect: "+codec);
       // Encoder/PCM and verified lease exercised by the separate real
       // worker fixture. This native UI uses a controlled transaction only.
       const proof={kind:p.filled,codec:p.codec,format:p.format,uri:"file:///private/silent"+p.extension,path:"/private/silent"+p.extension,identity:"1:2:3:4:5",seconds:1};
       if(deck.finishPx7EncodedRecording(Object.assign({},blank),proof) || !deck.finishPx7EncodedRecording(blank,proof)
               || deck.px7TopSeat!==test.original || !deck.commitPx7EncodedRecording())throw Error("wrong blank/fill custody: "+codec);
       test.phase++;
     } else {
       const receipt=deck.px7TopSeat,port=panel.item.transport;
       if(receipt!==deck.px7EncodedRecordedDiscs[p.stockId] || receipt.identity!==test.original.identity || receipt.diameter!==test.original.diameter || receipt.codec!==p.codec
           || port.encodedPlaybackReceipt!==receipt || port.canAct("record") || port.canAct("play")
           || deck.px7LowerDiscFits(test.original) || deck.px7LowerDiscFits(Object.freeze(Object.assign({},receipt)))
           || !deck.px7LowerDiscFits(receipt))throw Error("filled receipt or gate incorrect: "+codec);
       if(!deck.ejectPx7LowerDisc(receipt) || deck.px7TopSeat)throw Error("exact eject failed: "+codec);
       if(test.index===0){ test.first=receipt;test.index++;test.phase=0;return; }
       if(!test.first || test.first===receipt || deck.px7EncodedRecordedDiscs[test.first.identity]!==test.first
            || Object.keys(deck.px7EncodedRecordedDiscs).length!==2)throw Error("independent stock owner lost");
       timer.running=false;console.info("PX7_CD_WAV_NATIVE_PASS");Qt.exit(0);
     }
 }catch(e){timer.running=false;console.error("PX7_CD_WAV_NATIVE_FAIL",String(e));Qt.exit(1);}}
}
