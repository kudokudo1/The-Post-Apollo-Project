import QtQuick
import Quickshell
import "widgets"
import "components/Px7DiscStack.js" as Stack
import "components/Px7EncodedDisc.js" as Encoded
import "widgets/MediaDeckWrittenCdrPolicy.js" as Written
ShellRoot {
 id: test
 MediaDeckW { id: deck; menuOpen:true; selectedOutput:Quickshell.screens[0]; panelWidth:360; panelLeftMargin:500; splitHifiPlayers:false; recorderMicEnabled:false; rightSidePanelOpen:true; recorderTakeBrowserOpen:true; anchors.top:true; anchors.left:true }
 property int ticks:0
 property int phase:0
 property int index:0
 property var original:null
 property var first:null
 property var exactFilled:null
 readonly property var proofs:JSON.parse(Quickshell.env("PA_PX7_CD_PROOFS"))
 readonly property var codecs:["data-cdr","mini-cdr"]
 function find(p,n,seen=[]) {
     if(!p||seen.includes(p))return null;seen.push(p);if(p.objectName===n)return p;
     for(const list of [p.children,p.data,p.resources]) {try{for(let i=0;i<(list?.length??0);++i){const h=find(list[i],n,seen);if(h)return h;}}catch(_){}}
     return null;
 }
 function checkPrint(loader,receipt) {
     if (!loader?.item) return false;
     const print=loader.item, m=Written.metadata(receipt);
     if(!m || print.fileName!==receipt.path.split("/").pop() || print.fileSizeBytes!==Number(receipt.fileIdentity.split(":")[2])
         || !print.printMetadata.startsWith("WAV / ")) throw Error("recorded print does not match actual capture identity");
     return true;
 }
 function checkGlobe(receipt) {
     const globe=find(deck.contentItem,"mediaDeckPx7MediaGlobe");
     if (!globe?.visible || globe.disc!==receipt) return false;
     const art=find(globe,"mediaDeckPx7GlobeFrontArtwork");
     if (!art) return false;
     const print=find(art,"mediaDeckPx7GlobeWrittenPrint");
     if (!checkPrint(print,receipt)) return false;
     if(!String(art.source).endsWith(Written.metadata(receipt).art))throw Error("actual globe still uses blank art");
     return true;
 }
 Timer { id: timer; running:true; repeat:true; interval:200; onTriggered:try {
     if (++test.ticks>260) throw Error("timeout waiting for encoded stock proof");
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
       // Test harness supplied the verified actual synthetic worker's
       // capture event via the same owner transaction the UI consumes.
       const proof=test.proofs[test.index];
       if (!proof || proof.kind!==p.filled || Written.metadata(test.original)) throw Error("true blank or proof invalid");
       if(deck.finishPx7EncodedRecording(Object.assign({},blank),proof) || !deck.finishPx7EncodedRecording(blank,proof)
               || deck.px7TopSeat!==test.original || !deck.commitPx7EncodedRecording())throw Error("wrong blank/fill custody: "+codec);
       test.phase++;
     } else if(test.phase===2) {
       const receipt=deck.px7TopSeat,port=panel.item.transport;
       if(receipt!==deck.px7EncodedRecordedDiscs[p.stockId] || receipt.identity!==test.original.identity || receipt.diameter!==test.original.diameter || receipt.codec!==p.codec
           || port.encodedPlaybackReceipt!==receipt || port.canAct("record") || port.canAct("play")
           || deck.px7LowerDiscFits(test.original) || deck.px7LowerDiscFits(Object.freeze(Object.assign({},receipt)))
           || !deck.px7LowerDiscFits(receipt))throw Error("filled receipt or gate incorrect: "+codec);
       if(!test.checkGlobe(receipt))return;
       test.exactFilled=receipt;
       if(!deck.ejectPx7LowerDisc(receipt) || deck.px7TopSeat)throw Error("exact eject failed: "+codec);
       test.phase=3;
     } else if(test.phase===3) {
       const looseOwner=test.find(deck,"mediaDeckLooseDiscOwner");
       const carrier=looseOwner?.windows.find(w=>w.disc===test.exactFilled);
       if (!carrier?.loosePlacementIdle || !carrier.pilePickable) return;
       if (!test.checkPrint(test.find(carrier.contentItem,"mediaDeckWrittenCdrPrint"),test.exactFilled)) return;
       const d=carrier.disc.diameter;
       carrier.discGrabOffset=Qt.point(d/2,d/2);
       if (!deck.offerPx7LowerDisc(carrier,test.exactFilled,Qt.point(slot.x+slot.width/2,slot.y+d/2),true)
           || deck.px7TopSeat!==test.exactFilled || carrier.disc) throw Error("exact filled reseat failed");
       test.phase=4;
     } else {
       const receipt=deck.px7TopSeat;
       if (receipt!==test.exactFilled || !test.checkGlobe(receipt)) return;
       if (!deck.ejectPx7LowerDisc(receipt) || deck.px7TopSeat) throw Error("exact filled re-eject failed");
       if(test.index===0){ test.first=receipt;test.index++;test.phase=0;return; }
       if(!test.first || test.first===receipt || deck.px7EncodedRecordedDiscs[test.first.identity]!==test.first
            || Object.keys(deck.px7EncodedRecordedDiscs).length!==2)throw Error("independent stock owner lost");
       timer.running=false;console.info("PX7_CD_WAV_NATIVE_PASS");Qt.exit(0);
     }
 }catch(e){timer.running=false;console.error("PX7_CD_WAV_NATIVE_FAIL",String(e));Qt.exit(1);}}
}
