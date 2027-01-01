import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "modules"
import "widgets"
ShellRoot{
 id:h
 property int step:0;property int ticks:0;property bool busy:false;property string deletedId:"";property string restoredMark:""
 TestEvent{id:pointer}
 PanelWindow{screen:Quickshell.screens[0];anchors{bottom:true;right:true}
    implicitWidth:70;implicitHeight:70;color:"transparent"
    SoulDock{id:dock;menuOpen:window.menuOpen;onToggleRequested:window.toggle()}}
 SoulW{id:window;screen:Quickshell.screens[0]}
 function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children||[]){const q=find(c,n);if(q)return q;}return null;}
 function get(n){return find(window.contentItem,n);}
 function check(ok,label){if(!ok){console.error("SOUL_LAYER_ACTIONS_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(i,b=Qt.LeftButton){return i&&pointer.mouseClick(i,i.width/2,i.height/2,b,Qt.NoModifier,0);}
 function capture(i,n,next){busy=true;i.grabToImage(img=>{if(!check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+n+".png"),"capture "+n))return;busy=false;step=next;});}
 Timer{interval:250;repeat:true;running:true;onTriggered:{
    if(h.busy)return;if(++h.ticks>180){h.check(false,"timeout "+h.step);return;}
    if(h.step===0){if(dock.buttonItem.alternateArtworkReady&&h.click(dock.buttonItem))h.step++;return;}
    const a=window.artboardDraft,d=window.layoutDraft,archive=window.canvasArchive,view=h.get("soulWorkspaceViewport"),pane=h.get("soulPane6ModeOne");
    if(!view||!pane)return;
    if(h.step===1){d.setExtent("right-inner",220);if(Quickshell.env("SOUL_ACTIONS_PHASE")==="read"){if(!archive.busy&&archive.refresh())h.step=20;return;}
      a.resizeSelected(120);a.setGuideOpacity(0);view.centerSelected();if(!h.check(a.beginStroke(60,60,"#ff0000",40,100)&&a.commitStroke()&&a.setLayerTag("layer-1","blue"),"actual red thumbnail source ink with independent blue tag"))return;h.step++;return;}
    if(h.step===2){const thumb=h.get("soulLayerThumb_layer-1");if(!thumb||!thumb.visible)return;h.capture(thumb,"soul-thumb-visible",3);return;}
    if(h.step===3){if(!h.check(h.click(h.get("soulLayerVisibility_layer-1"))&&!a.layerList(a.selectedBoard)[0].visible,"actual hide layer"))return;h.step++;return;}
    if(h.step===4){const thumb=h.get("soulLayerThumb_layer-1");if(!thumb)return;h.capture(thumb,"soul-thumb-hidden",5);return;}
    if(h.step===5){if(!h.check(h.click(h.get("soulLayerVisibility_layer-1"))&&h.click(h.get("soulPane6SecondRight_1"))&&a.layerList(a.selectedBoard).length===2,"exact Add slot 1 creates actual layer"))return;h.step++;return;}
    if(h.step===6){const blank=h.get("soulLayerThumb_layer-2");if(!blank)return;h.capture(blank,"soul-thumb-blank-sparse",7);return;}
    if(h.step===7){a.setGuideOpacity(100);h.step++;return;}
    if(h.step===8){const blank=h.get("soulLayerThumb_layer-2");if(!blank)return;h.capture(blank,"soul-thumb-blank-gray",9);return;}
    if(h.step===9){if(!h.check(a.beginStroke(20,20,"#0000ff",10,100)&&a.appendStroke(100,100)&&a.commitStroke(),"nonempty second layer"))return;h.deletedId=a.selectedLayer(a.selectedBoard).id;h.restoredMark=JSON.stringify(a.selectedLayer(a.selectedBoard).content);if(h.click(h.get("soulPane6SecondRight_8")))h.step++;return;}
    if(h.step===10){const burn=h.get("soulPane6SecondRight_8");if(!h.check(burn.burnArmedState&&!pane.layerDeletePopup.visible&&a.layerList(a.selectedBoard).length===2,"actual first Burn arms exact layer without deletion"))return;h.step=100;return;}
    if(h.step===100){const burn=h.get("soulPane6SecondRight_8");if(!h.check(h.click(burn)&&burn.burnState==="success","actual deliberate second Burn commits"))return;h.step=11;return;}
    if(h.step===11){if(!h.check(a.layerList(a.selectedBoard).length===1&&a.undoStroke()&&a.selectedLayer(a.selectedBoard).id===h.deletedId&&JSON.stringify(a.selectedLayer(a.selectedBoard).content)===h.restoredMark&&a.redoStroke()&&a.layerList(a.selectedBoard).length===1&&a.undoStroke(),"delete undo/redo restores exact stable ID and marks"))return;h.step++;return;}
    if(h.step===12){if(!h.check(h.click(h.get("soulPane6LowerButton_4"))&&a.selectedLayer(a.selectedBoard).locked&&h.click(h.get("soulPane6SecondRight_8"))&&a.layerList(a.selectedBoard).length===2&&!pane.layerDeletePopup.visible,"actual upper fourth Lock prevents Delete"))return;h.step++;return;}
    if(h.step===13){if(!h.check(h.click(h.get("soulPane6LowerButton_4"))&&!a.selectedLayer(a.selectedBoard).locked&&h.click(h.get("soulPane6SecondRight_3"))&&a.selectedFolder(a.selectedBoard)?.id==="folder-1","actual Folder slot3 creates stable folder"))return;h.step++;return;}
    if(h.step===14){if(!h.check(h.click(h.get("soulPane6SecondRight_1"))&&a.selectedLayer(a.selectedBoard)?.folderId==="folder-1"&&a.selectedLayer(a.selectedBoard).id==="layer-3","Add within folder creates actual member, no ID reuse"))return;h.step++;return;}
    if(h.step===15){if(!h.check(h.click(h.get("soulPane6SecondRight_3"))&&a.selectedFolder(a.selectedBoard).parentId==="folder-1"&&h.click(h.get("soulPane6SecondRight_1"))&&a.selectedLayer(a.selectedBoard).folderId==="folder-2","actual nested folder and member"))return;h.step++;return;}
    if(h.step===16){if(!h.check(h.click(h.get("soulFolderExpand_folder-1"))&&a.layerRows(a.selectedBoard).filter(r=>r.kind==="layer").length===2&&a.layerList(a.selectedBoard).length===4,"collapse only presentation, no artwork removed"))return;h.step++;return;}
    if(h.step===17){if(!h.check(h.click(h.get("soulFolderExpand_folder-1"))&&a.layerRows(a.selectedBoard).length===6&&a.selectLayer("layer-1"),"expand restores actual rows"))return;h.step++;return;}
    if(h.step===18){const fold=h.get("soulFolderEntry_folder-2");if(!h.check(fold&&h.click(fold,Qt.RightButton),"actual folder context"))return;h.step++;return;}
    if(h.step===19){const fold=h.get("soulFolderEntry_folder-2"),menu=fold.contextMenu,option=h.find(menu.contentItem,"soulFolderMoveLayer_folder-2");if(!h.check(menu.visible&&option&&h.click(option)&&a.selectedLayer(a.selectedBoard).folderId==="folder-2","explicit move selected layer into nested folder"))return;h.step=32;return;}
    if(h.step===32){if(!h.check(a.createFolderForSelectedLayer()&&a.selectedLayer(a.selectedBoard).folderId==="folder-3"&&a.folders(a.selectedBoard)[2].parentId==="folder-2"&&archive.saveSelected(false),"atomic group selected layer into actual new nested folder, save"))return;h.step=30;return;}
    if(h.step===30){if(archive.busy)return;if(!h.check(a.selectedBoard.archiveRef,"saved folders"))return;h.capture(h.get("soulWidgetFrame"),"soul-layer-actions",31);return;}
    if(h.step===31){console.warn("SOUL_LAYER_ACTIONS_WRITE_PASS");Qt.quit();}
    if(h.step===20){if(archive.busy)return;if(!h.check(archive.entries.length===1&&archive.open(archive.entries[0].ref),"cold document open"))return;h.step++;return;}
    if(h.step===21){if(archive.busy)return;const fs=a.folders(a.selectedBoard),ls=a.layerList(a.selectedBoard);if(!h.check(fs.length===3&&fs[1].parentId==="folder-1"&&fs[2].parentId==="folder-2"&&ls.length===4&&ls[0].folderId==="folder-3"&&ls[0].tagId==="blue"&&ls[1].id==="layer-2"&&ls[3].folderId==="folder-2"&&a.selectedBoard.nextLayerId===5&&a.selectedBoard.nextLayerFolderId===4,"exact cold folder membership and stable counters"))return;console.warn("SOUL_LAYER_ACTIONS_READ_PASS");Qt.quit();}
 }}
}
