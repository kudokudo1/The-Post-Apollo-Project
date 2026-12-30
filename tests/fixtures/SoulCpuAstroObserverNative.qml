import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import qs.services.location
import "services/location/PlacePolicy.js" as Places
import "widgets"
ShellRoot{
 id:h
 property int step:0
 property int tries:0
 property int before:0
 property string fixedId:""
 property var fixedGuide:null
 property string linkedKey:""
 property bool opened:true
 SoulArtboardDraft{id:d}
 TestEvent{id:pointer}
 PanelWindow{
  screen:Quickshell.screens[0];anchors{top:true;left:true}
  implicitWidth:620;implicitHeight:680;color:"#14101f"
  SoulArtboardViewport{id:v;width:400;height:340;doc:d;visible:!h.opened}
  Loader{id:dialog;width:430;height:540;active:h.opened
    sourceComponent:SoulCanvasNewDialog{doc:d;canvas:v;onCreated:h.opened=false;onCanceled:h.opened=false}}
 }
 function find(item,name){if(!item)return null;if(item.objectName===name)return item;for(const c of item.children||[]){const n=find(c,name);if(n)return n;}return null;}
 function check(ok,why){if(!ok){console.error("SOUL_CPU_ASTRO_FAIL",why);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(name){const item=find(dialog.item,name);if(!item)return false;const view=find(dialog.item,"soulNewCanvasViewport");if(view){const p=item.mapToItem(view,0,0);if(item.mapToItem(dialog.item,0,0).y>60)view.contentY=Math.max(0,Math.min(view.contentHeight-view.height,view.contentY+(p.y<0?p.y:p.y+item.height>view.height?p.y+item.height-view.height:0)));}return pointer.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function load(value){PlaceRegistry.acceptLoaded(JSON.stringify(value));}
 Timer{interval:240;repeat:true;running:true;onTriggered:{
  if(++h.tries>200){h.check(false,"timeout "+h.step);return;}
  const reader=h.find(v,"soulAstroGuideReader");
  if(h.step===0){if(!dialog.item||PlaceRegistry.storageState==="loading")return;h.load(Places.initialDocument());h.before=d.boardIds.length;if(h.click("soulNewSkyGuideMode_fixed"))h.step++;return;}
  if(h.step===1){if(!h.check(h.click("soulNewSkyGuideObserver_cpu"),"actual CPU observer pointer"))return;h.step++;return;}
  if(h.step===2){const guide=h.find(dialog.item,"soulNewSkyGuide");if(!h.check(guide.observer==="cpu"&&!guide.cpuPlace&&guide.draftGuide()===false&&h.click("soulNewOkay"),"missing location unavailable and submit refused"))return;h.step++;return;}
  if(h.step===3){if(!h.check(h.opened&&d.boardIds.length===h.before,"no canvas created with missing location"))return;const home=Places.withHome(Places.initialDocument(),"Synthetic home",12.345678,-54.321);h.load(home.document);h.step++;return;}
  if(h.step===4){const guide=h.find(dialog.item,"soulNewSkyGuide");if(!h.check(guide.cpuPlace?.lat===12.345678&&guide.cpuPlace?.lon===-54.321&&guide.draftObserverPreference().observer==="cpu"&&Object.keys(guide.draftObserverPreference()).length===3&&guide.draftObserverPreference().utc.length===19,"exact accepted owner fixed source and no coordinate preference"))return;if(h.click("soulNewOkay"))h.step++;return;}
  if(h.step===5){if(!h.check(!h.opened&&d.boardIds.length===h.before+1&&d.selectedBoard.skyGuide.observer==="cpu"&&d.selectedBoard.skyGuide.lat===12.345678&&d.selectedBoard.skyGuide.lon===-54.321&&d.selectedBoard.skyGuide.utc.length===19,"fixed creation pins exact accepted location and UTC"))return;h.fixedId=d.selectedId;h.fixedGuide=JSON.stringify(d.selectedBoard.skyGuide);h.opened=true;h.step++;return;}
  if(h.step===6){if(dialog.item&&h.click("soulNewSkyGuideMode_live"))h.step++;return;}
  if(h.step===7){if(h.click("soulNewSkyGuideObserver_cpu"))h.step++;return;}
  if(h.step===8){if(h.click("soulNewOkay"))h.step++;return;}
  if(h.step===9){if(!h.check(JSON.stringify(d.selectedBoard.skyGuide)==='{"mode":"live","observer":"cpu"}'&&JSON.stringify(d.exportSnapshot(d.selectedId).skyGuide)==='{"mode":"live","observer":"cpu"}',"live archive reference contains no coordinates"))return;if(!reader.resolvedGuide||reader.pending||reader.receiptKey!==reader.key||!reader.stars.length)return;h.linkedKey=reader.key;const explore=Places.withExplore(PlaceRegistry.document,"Synthetic destination",-22.75,111.25,"MANUAL",Date.now());h.load(explore.document);h.step++;return;}
  if(h.step===10){if(!h.check(reader.resolvedGuide?.lat===-22.75&&reader.resolvedGuide?.lon===111.25&&reader.key!==h.linkedKey&&reader.receiptKey!==h.linkedKey&&JSON.stringify(d.board(h.fixedId).skyGuide)===h.fixedGuide,"linked live refresh invalidates stale receipt, fixed observer unchanged"))return;h.step++;return;}
  if(h.step===11){if(reader.pending||reader.receiptKey!==reader.key||!reader.stars.length)return;if(!h.check(reader.sampledUtc.length===19&&v.guideCurrentKey===reader.receiptKey,"actual AstroTerm current linked receipt"))return;h.load(Places.initialDocument());h.step++;return;}
  if(h.step===12){if(!h.check(!reader.resolvedGuide&&!reader.liveTimerRunning&&!reader.receiptKey&&!reader.stars.length&&JSON.stringify(d.selectedBoard.skyGuide)==='{"mode":"live","observer":"cpu"}',"unavailable clears live frames without copying fallback or changing doc"))return;console.info("SOUL_CPU_ASTRO_PASS");Qt.quit();}
 }}
}
