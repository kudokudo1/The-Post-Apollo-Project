import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "modules"
import "widgets"
ShellRoot{
 id:h
 property int step:0
 property int ticks:0
 property bool waiting:false
 property var snapshot:null
 property real oldTop:0
 function names(){const n=["soulPaneOneButton"];for(const s of [2,3,4])for(let i=1;i<=(s===3?4:8);i++)n.push("soulPaneOneSection_"+s+"_button_"+i);n.push("soulPaneOneSquareButton_1","soulPaneOneSquareButton_2");return n;}
 function visibleBoxes(){return names().map(n=>get(n)).filter(b=>b&&b.visible);}
 function fullyVisible(){const v=get("soulPaneOneBodyViewport");return visibleBoxes().every(b=>{const p=b.mapToItem(v,0,0);return b.width>=16&&b.height>=16&&p.x>=-.1&&p.y>=-.1&&p.x+b.width<=v.width+.1&&p.y+b.height<=v.height+.1;});}
 TestEvent{id:pointer}
 TestCase{id:tester;when:false}
 PanelWindow{
  screen:Quickshell.screens[0];anchors{bottom:true;right:true}
  implicitWidth:70;implicitHeight:70;color:"transparent"
  SoulDock{id:dock;menuOpen:window.menuOpen;onToggleRequested:window.toggle()}
 }
 SoulW{id:window;screen:Quickshell.screens[0]}
 function find(item,name){if(!item)return null;if(item.objectName===name)return item;for(const c of item.children||[]){const m=find(c,name);if(m)return m;}return null;}
 function get(name){return find(window.contentItem,name);}
 function require(ok,label){if(!ok){console.error("SOUL_ARCHIVE_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(item,x,y){if(!item)return false;const name=item.objectName;if(name.startsWith("soulCanvasArchiveSave")||name==="soulArtboardNew"){const switcher=get("soulCanvasSettingsTab");if(!item.visible&&switcher?.visible)pointer.mouseClick(switcher,switcher.width/2,switcher.height/2,Qt.LeftButton,Qt.NoModifier,0);const v=get("soulArtboardSettingsViewport");if(v){const y=item.mapToItem(v.contentItem,0,0).y;v.contentY=Math.max(0,Math.min(v.contentHeight-v.height,y-v.height/2));}}else if(name==="soulCanvasCommand_recent"&&!item.visible){const switcher=get("soulCanvasCommandsTab");if(switcher?.visible)pointer.mouseClick(switcher,switcher.width/2,switcher.height/2,Qt.LeftButton,Qt.NoModifier,0);}const view=get("soulLayoutEditorViewport");if(view&&(item.objectName.startsWith("soulLayout")||item.objectName.startsWith("soulTabs")))view.reveal(item);return pointer.mouseClick(item,x??item.width/2,y??item.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function capture(item,name){h.waiting=true;item.grabToImage(img=>{if(!h.require(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"capture "+name))return;h.waiting=false;h.step++;});}
 Timer{
  interval:250;repeat:true;running:true
  onTriggered:{
   if(++h.ticks>200){h.require(false,"timeout "+h.step);return;}
   if(h.waiting||!dock.buttonItem.alternateArtworkReady)return;
   if(h.step===0){if(h.click(dock.buttonItem))h.step++;return;}
   const work=h.get("soulWorkspace"),d=window.layoutDraft,a=window.artboardDraft,tabBar=h.get("soulArtboardTabs"),area=h.get("soulWorkspaceViewportArea");
   if(!work||!tabBar)return;
   const pane=id=>h.get("soulNumberedPane_"+id),m=(id,n)=>h.get("soulPane"+id+"Mode_"+n);
   const archive=window.canvasArchive;
   if(h.step===1){if(h.click(h.get("soulRailTool_artboard")))h.step++;return;}
   if(h.step===2){
      if(archive.busy)return;
      if(Quickshell.env("SOUL_ARCHIVE_PHASE")==="read"){
          if(!h.require(archive.entries.length===2&&archive.entries[0].name==="Copy Sky","cold restart actual local library reads two stable saves"))return;
          if(h.click(h.get("soulCanvasCommand_recent")))h.step=20;return;
      }
      if(!h.require(archive.entries.length===0,"fresh isolated archive"))return;
      a.rename(a.selectedId,"Sky");a.resizeSelected(240);a.setDocumentExtent("width",8000);a.setDocumentExtent("height",8000);a.move(a.selectedId,500,600);
      const view=h.get("soulWorkspaceViewport");view.zoomCenter(2);view.setPan(700,800);
      if(h.click(h.get("soulCanvasArchiveSaveEditable")))h.step++;return;
   }
   if(h.step===3){
      if(archive.busy)return;
      if(!h.require(a.selectedBoard.archiveRef?.revision===1&&archive.entries.length===1&&archive.entries[0].name==="Sky","actual Save first persistent receipt"))return;
      h.snapshot=JSON.parse(JSON.stringify(a.selectedBoard.archiveRef));a.rename(a.selectedId,"Updated Sky");
      if(h.click(h.get("soulCanvasArchiveSaveEditable")))h.step++;return;
   }
   if(h.step===4){
      if(archive.busy)return;
      if(!h.require(a.selectedBoard.archiveRef.id===h.snapshot.id&&a.selectedBoard.archiveRef.revision===2&&archive.entries.length===1,"actual normal Save same stable id newer revision"))return;
      if(h.click(h.get("soulCanvasArchiveSaveCopy")))h.step++;return;
   }
   if(h.step===5){
      const input=h.get("soulArtboardNewName");
      if(!h.require(input&&input.activeFocus&&h.get("soulArtboardNew").labelText==="SAVE EDITABLE COPY","actual editable copy explicit name field"))return;
      input.remove(0,input.length);input.insert(0,"Copy Sky");
      if(h.click(h.get("soulArtboardNew")))h.step++;return;
   }
   if(h.step===6){
      if(archive.busy)return;
      if(!h.require(a.selectedBoard.archiveRef.id!==h.snapshot.id&&a.selectedBoard.archiveRef.revision===1&&archive.entries.length===2&&a.label(a.selectedId)==="Copy Sky","actual Save As separate persistent identity, original retained"))return;
      h.capture(h.get("soulWidgetFrame"),"soul-canvas-saved");return;
   }
   if(h.step===7){const open=h.get("soulCanvasCommand_recent");if(!open||!h.click(open))return;h.step=70;return;}
   if(h.step===70){const back=h.get("soulCanvasCatalogBack"),glyph=h.find(back,"backDaggerGlyph");if(!back)return;if(!h.require(glyph?.rotation===90&&h.click(back)&&!h.get("soulArtboardControls").catalogVisible,"actual canonical catalog Back closes library only"))return;console.info("SOUL_ARCHIVE_WRITE_PASS save=2 save_as=1 stable_identity=1");Qt.quit();}
   if(h.step===20){
      if(archive.busy)return;
      const row=h.get("soulCanvasOpenSaved_"+archive.entries[0].ref.id);
      if(h.click(row))h.step++;return;
   }
   if(h.step===21){
      if(archive.busy)return;
      const b=a.selectedBoard;
      if(!h.require(b.archiveRef?.id===archive.entries[0].ref.id&&a.label(a.selectedId)==="Copy Sky"&&b.size===240&&b.x===500&&b.y===600&&a.documentWidth===8000&&a.documentHeight===8000&&a.zoom===2&&Math.abs(a.cameraX-700)<1&&Math.abs(a.cameraY-800)<1,"cold restart actual Open exact name, geometry, document and camera"))return;
      h.capture(h.get("soulWidgetFrame"),"soul-canvas-opened");return;
   }
   if(h.step===22){console.info("SOUL_ARCHIVE_READ_PASS cold_restart=1 open=1 exact_snapshot=1");Qt.quit();}
  }
 }
}
