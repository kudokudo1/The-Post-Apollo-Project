import QtQuick
import Quickshell
import "widgets"
import "components"
ShellRoot {
 id: test
 QtObject{
   id:fixturePicker
   property var lease:null
   function ownsGeneralPicker(o){return !!lease&&lease.owner===o}
   function cancelGeneralPick(o,notify=true){if(!ownsGeneralPicker(o))return false;const q=lease;lease=null;if(notify)q.canceled();return true;}
   function beginGeneralPick(o,spec,accepted,canceled){
     if(lease||spec.mode!=="file"||!spec.extensions.includes("m4a"))return false;
     const q={owner:o,accepted,canceled};lease=q;
     const uri="file://"+Quickshell.env("PA_DATAPLAY_AAC_PATH").split("/").map(encodeURIComponent).join("/");
     Qt.callLater(()=>{if(lease===q){lease=null;q.accepted([uri]);}});
     return true;
   }
 }
 Component.onCompleted:CredenzaFilePicker.endpoint=fixturePicker
 MediaDeckTakeCapture {
   id: owner
   panelOpen:true
   microphoneEnabled:false
   seatedDataPlayBlank:mouth.dataPlayBlank
 }
 MediaDeckPx7MiniDisc {
   id: mouth
   output:Quickshell.screens[0]; ready:true; mechanismClear:true; transportIdle:true
   width:150; height:8; pixelsPerMm:1.5; portOnOutput:Qt.rect(500,600,150,8)
   opticalIntakeReady:false; opticalPortOnOutput:Qt.rect(0,0,0,0); confirmOpticalSource:()=>false
   playbackDevice:null; gainPercent:10; muted:true; captureOwner:owner
 }
 property int ticks:0
 property int phase:-2
 property var exact:null
 property var filled:null
 Timer { id: timer; running:true; repeat:true; interval:200; onTriggered:try {
   if (++test.ticks>120)throw Error("DataPlay timeout phase "+test.phase);
   if(!mouth.output)return;
   const source=mouth.looseSurfaces[1],slot=mouth.portOnOutput;
   if(test.phase===-2){
     if(!mouth.mouthClick()||!mouth.pending)throw Error("actual cartridge mouth chooser");
     test.phase++;
   }else if(test.phase===-1){
     if(mouth.pending||source.departureProgress<1)return;
     if(source.token?.kind!=="dataplay-aac"||source.token.path!==Quickshell.env("PA_DATAPLAY_AAC_PATH")||mouth.loaded||mouth.playing)throw Error("actual selected loose cartridge receipt");
     if(!source.retire(source.token))throw Error("retire synthetic cartridge");
     test.phase++;
   }else if(test.phase===0){
     if(!mouth.useDataPlayStock())throw Error("stock set out");
     test.exact=source.token;
     test.phase++;
   }else if(test.phase===1){
     const token=source.token;
     if(source.departureProgress<1)return;
     const r=Qt.rect(slot.x+(slot.width-token.width)/2,slot.y-token.height*.4,token.width,token.height);
     // Actual release policy uses the source pose; exact portable retirement remains its own.
     const drop={token,pose:r,parkedOutput:mouth.output,retire: t=>source.retire(t),acceptsSeat:false};
     mouth.finishPx7CartridgeDrop(true,drop);
     if(mouth.loaded!==test.exact||source.token)throw Error("seat custody");
     test.phase++;
   }else if(test.phase===2){
     if(owner.probedDataPlayBlank!==test.exact)return;
     if(owner.seatedDataPlayBlank!==test.exact||owner.canRecord||mouth.canRecord()||mouth.canPlay())throw Error("unverified source or blank playback");
     const path=Quickshell.env("PA_DATAPLAY_AAC_PATH");
     const proof={kind:"dataplay-aac",codec:"aac",format:"m4a",path,uri:"file://"+path,identity:Quickshell.env("PA_DATAPLAY_AAC_IDENTITY"),seconds:.2};
     if(mouth.recordingFinished(Object.assign({},test.exact),proof))throw Error("copied blank accepted");
     if(!mouth.recordingFinished(test.exact,proof))throw Error("actual fill verification not launched");
     test.phase++;
   }else if(test.phase===3){
     if(mouth.pending)return;
     test.filled=mouth.loaded;
     if(test.filled?.kind!=="dataplay-aac"||test.filled.id!==test.exact.id||mouth.recordedDataPlayCart!==test.filled||mouth.canRecord()||mouth.glassStockAvailable("stock:blank-dataplay"))throw Error("verified fill stock identity");
     if(!mouth.eject()||source.token!==test.filled||mouth.loaded||mouth.useDataPlayStock())throw Error("filled exact eject or duplicate blank");
     console.info("PX7_DATAPLAY_AAC_NATIVE_PASS");timer.running=false;Qt.exit(0);
   }
 }catch(e){console.error("PX7_DATAPLAY_AAC_NATIVE_FAIL",String(e));timer.running=false;Qt.exit(1)}}
}
