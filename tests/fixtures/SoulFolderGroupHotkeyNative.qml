import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "modules"
import "widgets"
ShellRoot{
 id:h;property int step:0;property int ticks:0;property bool failed:false;property bool ticking:false;property var prior:null;property var grouped:null;property var pigment:null
 TestEvent{id:pointer}
 SoulArtboardDraft{id:document}
 SoulLayoutDraft{id:layout}
 SoulCanvasArchiveReader{id:archiveOwner;doc:document}
 Window{id:window;visible:true;width:1400;height:900;color:"#14101f"
   SoulWorkspace{id:work;anchors.fill:parent;draft:layout;artboardDraft:document;canvasArchive:archiveOwner;editorOpen:false;artboardOpen:false;helpOpen:false}}
 function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children||[]){const q=find(c,n);if(q)return q;}return null}
 function get(n){return find(work,n)}
 function check(ok,label){if(!ok){failed=true;console.error("SOUL_FOLDER_GROUP_FAIL",step,label);Qt.exit(1);}return ok}
 function click(i,mods=Qt.NoModifier){return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,mods,0)}
 function key(k,mods=Qt.ControlModifier){return pointer.keyClick(k,mods,0)}
 function structure(a){return JSON.stringify([a.layerList(a.selectedBoard).map(l=>[l.id,l.folderId??null]),a.folders(a.selectedBoard).map(f=>[f.id,f.parentId])])}
 function content(a){return JSON.stringify(a.layerList(a.selectedBoard).map(l=>[l.id,l.content]).sort((x,y)=>x[0].localeCompare(y[0])))}
 function exact(a){const ls=a.layerList(a.selectedBoard),fs=a.folders(a.selectedBoard);return fs.length===2&&fs.find(f=>f.id==="folder-1").parentId==="folder-2"&&fs.find(f=>f.id==="folder-2").parentId===""&&ls.find(l=>l.id==="layer-1").folderId==="folder-2"&&ls.find(l=>l.id==="layer-2").folderId==="folder-1"&&(ls.find(l=>l.id==="layer-3").folderId??"")===""}
 Timer{interval:250;repeat:true;running:true;onTriggered:{
   if(h.failed||h.ticking)return;h.ticking=true;try{if(++h.ticks>160){h.check(false,"timeout");return}
   if(h.step===0){window.requestActivate();if(window.active)h.step++;return}
   const a=document,d=layout,archive=archiveOwner,view=h.get("soulWorkspaceViewport"),list=h.get("soulPane6List");if(!view||!list)return;
   const row=id=>h.get(id.startsWith("folder-")?"soulFolderEntry_"+id:"soulLayerEntry_"+id);
   if(h.step===1){d.setExtent("right-inner",220);d.setPaneExtent(6,600);if(Quickshell.env("SOUL_SNAP_PHASE")==="read"){if(!archive.busy&&archive.refresh())h.step=20;return}
      a.resizeSelected(120);if(!h.check(a.beginStroke(20,20,"#ff0000",10,100)&&a.commitStroke()&&a.createFolder()&&a.addLayer()&&a.beginStroke(60,60,"#0000ff",10,100)&&a.commitStroke()&&a.selectLayer("layer-1")&&a.addLayer()&&a.beginStroke(90,90,"#00ff00",10,100)&&a.commitStroke(),"actual three pigment layers, one nested"))return;
      h.prior=h.structure(a);h.pigment=h.content(a);h.step++;return}
   if(h.step===2){if(!row("folder-1")||!row("layer-2")||!row("layer-1"))return;
      if(!h.check(h.click(row("folder-1"))&&h.click(row("layer-2"),Qt.ShiftModifier)&&h.click(row("layer-1"),Qt.ControlModifier)&&a.selectedFolder(a.selectedBoard)?.id==="folder-1"&&a.rowSelectionIds.length===3&&a.rowSelectionIds.includes("folder-1")&&a.rowSelectionIds.includes("layer-2")&&a.rowSelectionIds.includes("layer-1"),"actual mixed folder/layer Shift/Ctrl selection "+JSON.stringify(a.rowSelectionIds)))return;
      window.requestActivate();list.forceActiveFocus();h.step++;return}
   if(h.step===3){if(!window.active)return;const focus=list.activeFocus,k=h.key(Qt.Key_G);if(!h.check(focus&&k&&h.exact(a)&&h.content(a)===h.pigment&&a.selectedFolder(a.selectedBoard)?.id==="folder-2"&&a.rowSelectionIds.length===0,"actual Ctrl+G from P6 "+JSON.stringify({focus:focus,key:k,structure:h.structure(a),notice:a.notice,selected:a.selectedFolder(a.selectedBoard)?.id,set:a.rowSelectionIds,activeFocus:list.Window.window?.activeFocusItem?.objectName})))return;h.grouped=h.structure(a);h.step++;return}
   if(h.step===4){if(!h.check(h.key(Qt.Key_Z)&&h.structure(a)===h.prior&&a.rowSelectionIds.length===3&&h.content(a)===h.pigment&&h.key(Qt.Key_Z,Qt.ControlModifier|Qt.ShiftModifier)&&h.structure(a)===h.grouped&&a.rowSelectionIds.length===0,"one chronological Undo and Redo restore exact hierarchy/selection "+a.notice))return;
      if(!h.check(a.setLayerLocked("layer-3",true)&&a.chooseLayerRow("layer-3")&&!a.createFolderForSelectedLayer()&&h.structure(a)===h.grouped,"locked selected layer rejected without partial folder"))return;
      a.setLayerLocked("layer-3",false);if(!h.check(archive.saveSelected(false),"save grouped document"))return;h.step++;return}
   if(h.step===5){if(archive.busy)return;if(!h.check(a.selectedBoard.archiveRef,"actual archive receipt"))return;console.info("SOUL_FOLDER_GROUP_PASS write");Qt.quit()}
   if(h.step===20){if(archive.busy)return;if(!h.check(archive.entries.length===1&&archive.open(archive.entries[0].ref),"cold document open"))return;h.step++;return}
   if(h.step===21){if(archive.busy)return;if(!h.check(h.exact(a)&&a.selectedBoard.nextLayerFolderId===3&&a.layerList(a.selectedBoard).every(l=>l.content.length===1),"cold exact hierarchy, counters and artwork"))return;console.info("SOUL_FOLDER_GROUP_PASS read");Qt.quit()}
 }finally{h.ticking=false}}}
}
