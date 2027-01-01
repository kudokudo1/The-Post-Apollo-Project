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
 function require(ok,label){if(!ok){console.error("SOUL_IMAGE_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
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
      if(Quickshell.env("SOUL_IMAGE_PHASE")==="read"){
          if(!h.require(archive.entries.length===1,"cold restart actual image archive"))return;
          if(h.click(h.get("soulCanvasCommand_recent")))h.step=20;return;
      }
      if(!h.require(archive.entries.length===0&&h.get("soulCanvasCommand_new-clipboard").interactive&&h.get("soulCanvasCommand_new-library").interactive,"explicit image commands admitted"))return;
      if(h.click(h.get("soulCanvasCommand_new-clipboard")))h.step++;return;
   }
   if(h.step===3){
      if(archive.busy)return;
      const b=a.selectedBoard,asset=a.layerList(b)[0]?.content?.[0];
      if(!h.require(a.boardIds.length===2&&asset&&asset.kind==="image"&&asset.width===64&&asset.height===48&&a.boardWidth(b)===64&&a.boardHeight(b)===48,"actual private Wayland image clipboard imports bounded content"))return;
      const image=h.get("soulArtboardImage_"+asset.sha256);
      if(!image||!image.visible)return;
      if(h.click(h.get("soulArtboardControlsClose")))h.step++;return;
   }
   if(h.step===4){const asset=a.layerList(a.selectedBoard)[0].content[0],image=h.get("soulArtboardImage_"+asset.sha256);if(!h.require(image.visible&&image.width===64&&image.height===48,"actual imported image shown in Canvas at native logical size"))return;h.capture(image,"soul-image-imported");return;}
   if(h.step===5){d.setExtent("right-inner",180);h.step=50;return;}
   if(h.step===50){const layer=a.selectedLayer(a.selectedBoard),mini=h.get("soulNavigatorImage_"+layer.content[0].sha256);if(!mini||!mini.visible)return;h.capture(mini,"soul-navigator-real-image");return;}
   if(h.step===51){const layer=a.selectedLayer(a.selectedBoard);const toggle=h.get("soulLayerVisibility_"+layer.id);if(!h.require(toggle&&h.click(toggle)&&!a.selectedLayer(a.selectedBoard).visible,"actual layer visibility toggle hides imported image"))return;h.step++;return;}
   if(h.step===52){const layer=a.selectedLayer(a.selectedBoard),image=h.get("soulArtboardImage_"+layer.content[0].sha256);if(!h.require(image&&!image.visible&&!h.get("soulNavigatorImage_"+layer.content[0].sha256).visible,"actual hidden layer pixel renderer and miniature"))return;const toggle=h.get("soulLayerVisibility_"+layer.id);if(h.click(toggle))h.step++;return;}
   if(h.step===53){const layer=a.selectedLayer(a.selectedBoard),image=h.get("soulArtboardImage_"+layer.content[0].sha256);if(!image||!image.visible)return;if(!h.require(layer.visible&&layer.opacity===100&&!a.deleteEmptyLayer(layer.id)&&a.layerList(a.selectedBoard).length===1,"image content safe from empty deletion"))return;const add=h.get("soulPane6SecondRight_1");if(!h.require(add&&add.visible&&h.click(add)&&a.selectedLayer(a.selectedBoard).content.length===0&&a.selectedLayer(a.selectedBoard).name==="Layer 2","real Add Layer creates blank Layer 2"))return;h.step++;return;}
   if(h.step===54){const del=h.get("soulPane6SecondRight_8");if(!h.require(del&&del.visible&&h.click(del)&&a.layerList(a.selectedBoard).length===1&&a.selectedBoard.nextLayerId===3,"empty layer removal does not recycle sequence"))return;const add=h.get("soulPane6SecondRight_1");if(!h.require(add&&add.visible&&h.click(add)&&a.selectedLayer(a.selectedBoard).content.length===0&&a.selectedLayer(a.selectedBoard).name==="Layer 3","new layer monotonic name after removal"))return;h.step++;return;}
   if(h.step===55){const row=h.get("soulLayerEntry_layer-3");if(!h.require(row&&row.visible,"native blank layer entry"))return;pointer.mouseWheel(row,row.width/2,row.height/2,Qt.NoButton,Qt.NoModifier,0,-120,0);if(!h.require(a.selectedLayer(a.selectedBoard).opacity===99,"native per-layer opacity wheel"))return;h.capture(h.get("soulPane6ModeOne"),"soul-image-real-layers");return;}
   if(h.step===56){if(h.click(h.get("soulRailTool_artboard")))h.step=6;return;}
   if(h.step===6){if(archive.busy)return;if(h.click(h.get("soulCanvasArchiveSaveEditable")))h.step++;return;}
   if(h.step===7){if(archive.busy)return;if(!h.require(a.selectedBoard.archiveRef&&archive.entries.length===1,"actual image document Save"))return;console.info("SOUL_IMAGE_WRITE_PASS clipboard=1 rendered=1 save=1");Qt.quit();}
   if(h.step===20){if(archive.busy)return;if(h.click(h.get("soulCanvasOpenSaved_"+archive.entries[0].ref.id)))h.step++;return;}
   if(h.step===21){if(archive.busy)return;const b=a.selectedBoard,asset=a.layerList(b)[0]?.content?.[0];if(!h.require(asset&&asset.width===64&&asset.height===48&&a.layerList(b).length===2&&a.selectedLayer(b).name==="Layer 3"&&a.selectedLayer(b).opacity===99&&b.nextLayerId===4&&b.archiveRef.id===archive.entries[0].ref.id,"actual cold reopen exact asset receipt"))return;const image=h.get("soulArtboardImage_"+asset.sha256);if(!image||!image.visible)return;if(h.click(h.get("soulArtboardControlsClose")))h.step++;return;}
   if(h.step===22){const asset=a.layerList(a.selectedBoard)[0].content[0],image=h.get("soulArtboardImage_"+asset.sha256);h.capture(image,"soul-image-reopened");return;}
   if(h.step===23){console.info("SOUL_IMAGE_READ_PASS cold_restart=1 exact_asset=1 rendered=1");Qt.quit();}
  }
 }
}
