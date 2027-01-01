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
 function require(ok,label){if(!ok){console.error("SOUL_NEW_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(item,x,y){if(!item)return false;const name=item.objectName;if(name.startsWith("soulCanvasArchiveSave")){const switcher=get("soulCanvasSettingsTab");if(!item.visible&&switcher?.visible)pointer.mouseClick(switcher,switcher.width/2,switcher.height/2,Qt.LeftButton,Qt.NoModifier,0);const v=get("soulArtboardSettingsViewport");if(v){const y=item.mapToItem(v.contentItem,0,0).y;v.contentY=Math.max(0,Math.min(v.contentHeight-v.height,y-v.height/2));}}else if(name==="soulCanvasCommand_recent"&&!item.visible){const switcher=get("soulCanvasCommandsTab");if(switcher?.visible)pointer.mouseClick(switcher,switcher.width/2,switcher.height/2,Qt.LeftButton,Qt.NoModifier,0);}const view=get("soulLayoutEditorViewport");if(view&&(item.objectName.startsWith("soulLayout")||item.objectName.startsWith("soulTabs")))view.reveal(item);return pointer.mouseClick(item,x??item.width/2,y??item.height/2,Qt.LeftButton,Qt.NoModifier,0);}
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
      if(Quickshell.env("SOUL_NEW_PHASE")==="read"){
          if(!h.require(archive.entries.length===1&&archive.entries[0].name==="Print Board","cold restart typed rectangular archive"))return;
          if(h.click(h.get("soulCanvasCommand_recent")))h.step=20;return;
      }
      if(h.click(h.get("soulCanvasCommand_new")))h.step++;return;
   }
   if(h.step===3){
      const dialog=h.get("soulCanvasNewDialog"),unit=h.get("soulNewUnit");
      if(!h.require(dialog&&dialog.pixelWidth===120&&dialog.pixelHeight===120&&dialog.dpi===96&&h.get("soulNewPresetSave").available===false&&h.get("soulNewTemplate").enabled===false&&h.click(h.get("soulNewProject_3"))&&dialog.project===3,"actual header, provisional project, disabled recipe/template"))return;
      if(!h.require(h.click(unit)&&h.click(h.find(unit.popup.contentItem,"soulNewUnitOption_1"))&&dialog.unit==="in"&&unit.displayText==="in"&&dialog.pixelWidth===120&&dialog.pixelHeight===120,"unit switch exact pixels unchanged"))return;
      h.step++;return;
   }
   if(h.step===4){
      const dialog=h.get("soulCanvasNewDialog"),paper=h.get("soulNewPaper_width");
      if(!h.require(h.click(paper)&&h.click(h.find(paper.popup.contentItem,"soulNewPaper_widthOption_1"))&&dialog.pixelWidth===794&&dialog.pixelHeight===1123,"A4 actual dimensions at 96 DPI"))return;
      const dpi=h.get("soulNewDpiPreset");if(!h.require(h.click(dpi)&&h.click(h.find(dpi.popup.contentItem,"soulNewDpiPresetOption_3"))&&dialog.dpi===300&&dialog.pixelWidth===794&&dialog.pixelHeight===1123,"DPI metadata change preserves pixels"))return;
      h.step++;return;
   }
   if(h.step===5){
      const dialog=h.get("soulCanvasNewDialog"),paper=h.get("soulNewPaper_height");
      if(!h.require(h.click(paper)&&h.click(h.find(paper.popup.contentItem,"soulNewPaper_heightOption_1"))&&dialog.pixelWidth===2480&&dialog.pixelHeight===3508,"A4 at 300 DPI"))return;
      if(!h.require(h.click(h.get("soulNewSwap"))&&dialog.pixelWidth===3508&&dialog.pixelHeight===2480&&h.click(h.get("soulNewEqual"))&&dialog.pixelHeight===3508,"actual swap and equal"))return;
      dialog.applyPreset(1);
      const color=h.get("soulNewColorExpression");if(!h.require(h.click(color)&&h.click(h.find(color.popup.contentItem,"soulNewColorExpressionOption_1"))&&dialog.colorExpression==="CMYK","actual metadata-only color intent"))return;
      if(h.click(h.get("soulNewPaperEnabled")))h.step++;return;
   }
   if(h.step===6){
      const dialog=h.get("soulCanvasNewDialog"),swatch=h.get("soulNewPaperSwatch");
      if(!h.require(dialog.paperEnabled&&h.get("soulNewPaperColorPreview")?.visible&&h.click(h.get("soulNewPaperColorChip"))&&dialog.paperPopup.visible,"actual optional paper color popup"))return;
      const hex=h.find(dialog.paperPopup.contentItem,"soulNewPaperHex");hex.remove(0,hex.length);hex.insert(0,"#f5e8d0");
      if(!h.require(h.click(h.find(dialog.paperPopup.contentItem,"soulNewPaperApply"))&&dialog.paperColor==="#f5e8d0"&&Qt.colorEqual(h.get("soulNewPaperColorPreview").color,"#f5e8d0")&&swatch.labelText==="#f5e8d0","actual paper color accepted and adjacent swatch/hex synchronized"))return;
      const input=h.get("soulNewFileName");h.click(input);input.insert(0,"Print Board");
      h.capture(h.get("soulWidgetFrame"),"soul-canvas-new-dialog");return;
   }
   if(h.step===7){if(h.click(h.get("soulNewOkay")))h.step++;return;}
   if(h.step===8){
      const b=a.selectedBoard,paper=h.get("soulArtboardPaper");
      if(!h.require(a.boardIds.length===2&&a.label(a.selectedId)==="Print Board"&&a.boardWidth(b)===2480&&a.boardHeight(b)===3508&&b.metadata.dpi===300&&b.metadata.unit==="in"&&b.metadata.colorExpression==="CMYK"&&b.metadata.paperColor==="#f5e8d0"&&paper&&paper.visible,"actual rectangle created with real paper color and exact typed metadata"))return;
      if(h.click(h.get("soulCanvasArchiveSaveEditable")))h.step++;return;}
   if(h.step===9){if(archive.busy)return;if(!h.require(a.selectedBoard.archiveRef&&archive.entries.length===1,"actual rectangular Canvas Save"))return;
      if(h.click(h.get("soulCanvasCommand_new")))h.step++;return;}
   if(h.step===10){h.snapshot=JSON.stringify(a.boards);if(h.click(h.get("soulNewCancel")))h.step++;return;}
   if(h.step===11){if(!h.require(JSON.stringify(a.boards)===h.snapshot&&!h.get("soulCanvasNewDialog"),"Cancel no mutation"))return;console.info("SOUL_NEW_WRITE_PASS unit=1 dpi=1 paper=1 swap=1 equal=1 color=1 rectangle=1 cancel=1 save=1");Qt.quit();}
   if(h.step===20){if(archive.busy)return;if(h.click(h.get("soulCanvasOpenSaved_"+archive.entries[0].ref.id)))h.step++;return;}
   if(h.step===21){if(archive.busy)return;const b=a.selectedBoard;if(!h.require(a.label(a.selectedId)==="Print Board"&&a.boardWidth(b)===2480&&a.boardHeight(b)===3508&&b.metadata.dpi===300&&b.metadata.unit==="in"&&b.metadata.colorExpression==="CMYK"&&b.metadata.paperColor==="#f5e8d0"&&h.get("soulArtboardPaper").visible,"cold restart rectangle metadata and paper exact"))return;h.capture(h.get("soulWidgetFrame"),"soul-canvas-new-reopened");return;}
   if(h.step===22){console.info("SOUL_NEW_READ_PASS cold_restart=1 dimensions=1 metadata=1 rendered_paper=1");Qt.quit();}
  }
 }
}
