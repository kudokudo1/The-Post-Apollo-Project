import QtQuick
import QtTest
import Quickshell
import "widgets"
import "components/Px7DiscStack.js" as Stack
import "components/Px7EncodedDisc.js" as Encoded
ShellRoot {
 id: test
 TestEvent { id: pointer }
 MediaDeckW { id: deck; menuOpen:true; selectedOutput:Quickshell.screens[0]; panelWidth:360; panelLeftMargin:500; splitHifiPlayers:false; recorderMicEnabled:false; rightSidePanelOpen:true; recorderTakeBrowserOpen:true; anchors.top:true; anchors.left:true }
 property int ticks:0
 property int phase:0
 property int index:0
 property int recordingTicks:0
 property var original:null
 property var receipts:[]
 readonly property var codecs:["aiff","alac","wma2"]
 function find(p,n,seen=[]) {if(!p || seen.includes(p))return null;if(p.objectName===n)return p;seen.push(p);for(const list of [p.children,p.data,p.resources]){try{for(let i=0;i<(list?.length??0);++i){const h=find(list[i],n,seen);if(h)return h;}}catch(_){}}return null;}
 Timer { id: timer; running:true; repeat:true; interval:250; onTriggered:try {
     if (++test.ticks>180) throw Error("timeout provisional stock stage "+test.phase);
     const panel=test.find(deck.contentItem,"mediaDeckRightSidePanel"), mouth=test.find(deck.contentItem,"mediaDeckPx7MiniDisc"), owner=test.find(deck.contentItem,"mediaDeckTakeCapture"), carrier=test.find(deck,"mediaDeckLooseDiscOwner"), menu=deck.px7TopMenu;
     if (!panel?.item || !mouth?.ready || !owner || !carrier || !menu || !deck.screen) return;
     const full=panel.item.recorderDiscWellDiameter,slot=mouth.portOnOutput,port=panel.item.transport;
     if(slot.x<0){deck.layoutPositionOutput=deck.screen.name;deck.panelLeftMargin=650;return;}
     const mode=test.codecs[test.index], p=Encoded.profileForKind("px7-"+mode+"-example");
     if(test.phase===0){
       if(!menu.canBrowse || menu.slide<1 || !menu.availableStock.includes(p.stockId))return;
       owner.recordSource="hi-fi"; owner.sourceSerial="11";
       menu.focusedEntry=p.stockId;
       test.phase=1;
     } else if(test.phase===1){
       if(menu.frontEntry!==p.stockId || !menu.visibleTopReceipt || menu.slide<1)return;
       const disc=menu.visibleTopReceipt;
       if(disc.kind!==p.blank || disc.identity!==p.stockId || disc.ref || Math.abs(disc.diameter-full)>.01 || !String(disc.artwork).endsWith(p.art))throw Error("wrong real stock "+mode);
       if(!menu.ejectFront(p.stockId,disc))throw Error("actual browse set-out failed "+mode);
       test.original=disc;test.phase=2;
     } else if(test.phase===2){
       const source=carrier.windows.find(w=>w.disc===test.original);
       if(!source || source.recorderFallActive || !deck.px7LowerDiscIntakeReady)return;
       const d=test.original.diameter, o=source.discGrabOffset;
       if(!deck.offerPx7LowerDisc(source,test.original,Qt.point(slot.x+slot.width/2-d/2+o.x,slot.y+o.y),true))throw Error("actual lower feed failed "+mode);
       if(deck.px7TopSeat!==test.original || source.disc || menu.availableStock.includes(p.stockId))throw Error("duplicate custody after feed");
       test.phase=3;
     } else if(test.phase===3){
       const blank=deck.px7EncodedRecordClaim;
       if(!blank || owner.probedEncodedBlank!==blank || !port.canAct("record"))return;
       if(blank.mode!==mode || blank.codec!==p.codec || blank.format!==p.format || port.encodedRecordClaim!==blank || owner.canRecord || port.playing)throw Error("wrong profile claim "+mode);
       const key=test.find(panel.item,"mediaDeckRecorderTransport_record");
       if(!key?.visible || !key.available || !key.width)return;
       if(!pointer.mouseClick(key,key.width/2,key.height/2,Qt.LeftButton,Qt.NoModifier,0))throw Error("record pointer failed");
       test.recordingTicks=0;test.phase=4;
     } else if(test.phase===4){
       if (!owner.recording) return;
       if(owner.capturedEncodedBlank?.disc!==test.original || owner.capturedEncodedBlank?.mode!==mode)throw Error("wrong claimed captured identity");
       if(++test.recordingTicks<3)return;
       const key=test.find(panel.item,"mediaDeckRecorderTransport_stop");
       if(!key?.visible || !key.available || !key.width)return;
       if(!pointer.mouseClick(key,key.width/2,key.height/2,Qt.LeftButton,Qt.NoModifier,0))throw Error("stop pointer failed");
       test.phase=5;
     } else {
       if(owner.busy || owner.capturedEncodedBlank || !deck.px7EncodedRecordedDiscs[p.stockId])return;
       const receipt=deck.px7TopSeat;
       if(receipt!==deck.px7EncodedRecordedDiscs[p.stockId] || receipt.identity!==test.original.identity || receipt.diameter!==test.original.diameter
          || receipt.codec!==p.codec || receipt.format!==p.format || !receipt.ref.endsWith(p.extension) || !receipt.fileIdentity
          || port.encodedPlaybackReceipt!==receipt || port.canAct("record") || port.playing || !Encoded.isFilled(receipt)
          || deck.px7LowerDiscFits(test.original) || deck.px7LowerDiscFits(Object.freeze(Object.assign({},receipt))) || !deck.px7LowerDiscFits(receipt))throw Error("real filled receipt invalid "+mode);
       if(!deck.ejectPx7LowerDisc(receipt) || deck.px7TopSeat)throw Error("exact eject failed "+mode);
       test.receipts=test.receipts.concat([receipt]);
       if(++test.index<test.codecs.length){test.phase=0;return;}
       if(new Set(test.receipts.map(d=>d.identity)).size!==3 || Object.keys(deck.px7EncodedRecordedDiscs).length!==3)throw Error("independent stocks lost");
       console.info("PX7_PROVISIONAL_NATIVE_RECEIPTS",JSON.stringify(test.receipts));
       timer.running=false;console.info("PX7_PROVISIONAL_NATIVE_PASS");Qt.exit(0);
     }
 }catch(e){timer.running=false;console.error("PX7_PROVISIONAL_NATIVE_FAIL",String(e));Qt.exit(1);}}
}
