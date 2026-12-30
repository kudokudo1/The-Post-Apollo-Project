import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "widgets"
ShellRoot{
 id:h
 property int step:0
 property int tries:0
 property int before:0
 property string initialId:""
 property string fixedId:""
 property int expectedSeed:0
 property bool opened:true
 property bool busy:false
 SoulArtboardDraft{id:d}
 TestEvent{id:pointer}
 PanelWindow{
  screen:Quickshell.screens[0];anchors{top:true;left:true}
  implicitWidth:620;implicitHeight:680;color:"#14101f"
  SoulArtboardViewport{id:v;width:180;height:120;doc:d;visible:false}
  Loader{id:dialog;anchors.left:parent.left;anchors.top:parent.top;width:430;height:540;active:h.opened
    sourceComponent:SoulCanvasNewDialog{doc:d;canvas:v;onCreated:h.opened=false;onCanceled:h.opened=false}}
 }
 function find(item,name){if(!item)return null;if(item.objectName===name)return item;for(const c of item.children||[]){const n=find(c,name);if(n)return n;}return null;}
 function check(ok,why){if(!ok){console.error("SOUL_NEW_SKY_FAIL",why);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(name){const item=find(dialog.item,name);if(!item)return false;const view=find(dialog.item,"soulNewCanvasViewport");if(view&&item!==dialog.item){const p=item.mapToItem(view,0,0);if(item.mapToItem(dialog.item,0,0).y>60)view.contentY=Math.max(0,Math.min(view.contentHeight-view.height,view.contentY+(p.y<0?p.y:p.y+item.height>view.height?p.y+item.height-view.height:0)));}return pointer.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function grab(name){h.busy=true;dialog.item.grabToImage(img=>{img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png");h.step++;h.busy=false;});}
 Timer{interval:260;repeat:true;running:true;onTriggered:{
  if(h.busy)return;if(++h.tries>120){h.check(false,"timeout "+h.step);return;}
  if(h.step===0){if(!dialog.item)return;h.before=d.boardIds.length;h.initialId=d.selectedId;if(h.click("soulNewSkyGuideMode_fixed"))h.step++;return;}
  if(h.step===1){const input=h.find(dialog.item,"soulNewSkyGuideUtc");if(!h.check(input&&input.visible&&!d.selectedBoard.skyGuide&&d.boardIds.length===h.before,"draft selection does not alter current canvas"))return;input.text="2026-12-30T00:00:00";const r=h.find(dialog.item,"soulNewCanvasPreviewAstro");if(!r||r.pending||r.receiptKey!==r.key||r.stars.length<100)return;h.expectedSeed=dialog.item.previewSeed;h.grab("new-sky-fixed");return;}
  if(h.step===2){if(h.click("soulNewOkay"))h.step++;return;}
  if(h.step===3){if(!h.check(!h.opened&&d.boardIds.length===h.before+1&&d.selectedId!==h.initialId&&d.selectedBoard.skyGuide.mode==="fixed"&&d.selectedBoard.skyGuide.utc==="2026-12-30T00:00:00"&&d.selectedBoard.skySeed===h.expectedSeed,"OK creates new separately seeded fixed canvas"))return;h.fixedId=d.selectedId;h.opened=true;h.step++;return;}
  if(h.step===4){if(dialog.item&&h.click("soulNewSkyGuideMode_live"))h.step++;return;}
  if(h.step===5){if(h.click("soulNewCancel"))h.step++;return;}
  if(h.step===6){if(!h.check(d.boardIds.length===h.before+1&&d.selectedId===h.fixedId&&d.selectedBoard.skyGuide.mode==="fixed","Cancel leaves active fixed board exact"))return;h.opened=true;h.step++;return;}
  if(h.step===7){if(dialog.item&&h.click("soulNewSkyGuideMode_live"))h.step++;return;}
  if(h.step===8){const r=h.find(dialog.item,"soulNewCanvasPreviewAstro");if(!r||r.pending||r.receiptKey!==r.key||r.stars.length<100)return;h.expectedSeed=dialog.item.previewSeed;h.grab("new-sky-live");return;}
  if(h.step===9){if(h.click("soulNewOkay"))h.step++;return;}
  if(h.step===10){if(!h.check(d.selectedBoard.skyGuide.mode==="live"&&d.boardIds.length===h.before+2&&d.exportSnapshot(d.selectedId).skyGuide.mode==="live"&&d.selectedBoard.skySeed===h.expectedSeed,"live guide persists to document snapshot"))return;h.opened=true;h.step++;return;}
  if(h.step===11){if(dialog.item){if(!h.check(h.find(dialog.item,"soulNewSkyGuide").mode==="random","fresh dialog default random"))return;if(h.click("soulNewOkay"))h.step++;}return;}
  if(h.step===12){if(!h.check(!d.selectedBoard.skyGuide&&d.boardIds.length===h.before+3&&d.board(h.fixedId).skyGuide.utc==="2026-12-30T00:00:00","random default independent of prior settings"))return;h.opened=true;h.step++;return;}
  if(h.step===13){if(dialog.item&&h.click("soulNewSkyGuideMode_checker"))h.step++;return;}
  if(h.step===14){h.grab("new-sky-checker");return;}
  if(h.step===15){if(h.click("soulNewOkay"))h.step++;return;}
  if(h.step===16){if(!h.check(d.selectedBoard.skyGuide.mode==="checker"&&Object.keys(d.selectedBoard.skyGuide).length===1,"checkerboard mode exact declaration"))return;d.setGuideOpacity(60);v.visible=true;v.centerSelected();h.step++;return;}
  if(h.step===17){h.busy=true;v.grabToImage(img=>{img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/new-sky-checker-render.png");h.busy=false;h.step++;});return;}
  if(h.step===18){console.warn("SOUL_NEW_SKY_PASS");Qt.quit();}
 }}
}
