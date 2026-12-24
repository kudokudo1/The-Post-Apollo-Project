import QtQuick
import Quickshell
import "widgets"
import "components/Px7DiscStack.js" as Stack
ShellRoot {
 id: test
 MediaDeckW { id: deck; menuOpen:true; selectedOutput:Quickshell.screens[0]; panelWidth:360; panelLeftMargin:500; splitHifiPlayers:false; recorderMicEnabled:false; rightSidePanelOpen:true; anchors.top:true; anchors.left:true }
 property int ticks:0
 property int phase:0
 property var original:null
 function find(p,n) {if(!p)return null;if(p.objectName===n)return p;for(const c of p.children??[]){const h=find(c,n);if(h)return h;}return null;}
 Timer { id: timer; running:true; repeat:true; interval:200; onTriggered:try {
     if (++test.ticks>120) throw Error("timeout waiting for Ogg stock proof");
     const panel=test.find(deck.contentItem,"mediaDeckRightSidePanel"), mouth=test.find(deck.contentItem,"mediaDeckPx7MiniDisc"), owner=test.find(deck.contentItem,"mediaDeckTakeCapture");
     if (test.ticks%20===0) console.info("PX7_OGG_WITNESS",test.phase,!!panel?.item,!!mouth?.ready,!!owner,deck.px7LowerDiscIntakeReady,!!deck.px7OggRecordClaim,owner?.probedOggBlank,owner?.probingOggBlank);
     if (!panel?.item || !mouth?.ready || !owner || !deck.px7LowerDiscIntakeReady) return;
     const full=panel.item.recorderDiscWellDiameter, slot=mouth.portOnOutput;
     if(slot.x<0){deck.layoutPositionOutput=deck.screen.name;deck.panelLeftMargin=650;return;}
     if(test.phase===0){
       const disc=Stack.makeExample("stock:px7-ogg-example",full,Qt.resolvedUrl("assets/media/px7-ogg-example-blank.svg"));
       const d=disc.diameter, surface={disc,parkedOutput:deck.screen,parkedRect:Qt.rect(0,0,d,d),discGrabOffset:Qt.point(d/2,d/2),retireExact:exact=>{if(surface.disc!==exact)return false;surface.disc=null;return true;}};
       if(!deck.offerPx7LowerDisc(surface,disc,Qt.point(slot.x+slot.width/2,slot.y+d/2),true)) throw Error("actual Ogg blank loading failed");
       test.original=disc;test.phase++;
     } else if(test.phase===1){
       const blank=deck.px7OggRecordClaim;
       if(!blank || owner.probedOggBlank!==blank)return;
       const port=panel.item.transport;
       if(!port.oggDiscMode || port.oggRecordClaim!==blank || port.canAct("record") || owner.canRecord || owner.busy) throw Error("proof or source gate incorrect");
       // Only the transaction is injected in this isolated fixture. The
       // real encoder/lease is verified by test_hifi_ogg_vorbis_record.py.
       const proof={kind:"px7-ogg-vorbis",codec:"vorbis",format:"ogg",uri:"file:///private/silent.ogg",path:"/private/silent.ogg",identity:"1:2:3:4:5",seconds:1};
       if(deck.finishPx7OggRecording(Object.assign({},blank),proof) || !deck.finishPx7OggRecording(blank,proof)
               || deck.px7TopSeat!==test.original || !deck.commitPx7OggRecording()) throw Error("wrong blank/fill custody");
       test.phase++;
     } else {
       const receipt=deck.px7TopSeat, port=panel.item.transport;
       if(receipt!==deck.px7OggRecordedDisc || receipt.identity!==test.original.identity || receipt.codec!=="vorbis"
           || port.oggPlaybackReceipt!==receipt || port.canAct("record") || port.canAct("play")) throw Error("recorded playback gate incorrect");
       if(!deck.ejectPx7LowerDisc(receipt) || deck.px7TopSeat) throw Error("exact Ogg eject failed");
       timer.running=false;console.info("PX7_OGG_NATIVE_PASS");Qt.exit(0);
     }
 }catch(e){timer.running=false;console.error("PX7_OGG_NATIVE_FAIL",String(e));Qt.exit(1);}}
}
