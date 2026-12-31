import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot{
 id:h
 property int step:0
 property int ticks:0
 property bool busy:false
 TestEvent{id:pointer}
 SoulArtboardDraft{id:doc}
 SoulLayoutDraft{id:layout}
 SoulCanvasArchiveReader{id:archive;doc:doc}
 Window{id:window;visible:true;width:1400;height:900;color:"#14101f"
    SoulWorkspace{id:work;anchors.fill:parent;draft:layout;artboardDraft:doc;canvasArchive:archive;editorOpen:false;artboardOpen:false;helpOpen:false}
 }
 function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const c of i.children||[]){const q=find(c,n);if(q)return q;}return null;}
 function get(n){return find(work,n);}
 function check(ok,label){if(!ok){console.error("SOUL_LAYER_MENU_FAIL",step,label,doc.notice);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(i){return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function key(i,k,mods=Qt.ControlModifier){i.forceActiveFocus();return pointer.keyClick(k,mods,0);}
 function reveal(id){const i=get("soulLayer_"+id),scroll=get("soulLayerScroll");if(!i||!scroll)return null;const at=i.mapToItem(scroll.contentItem,0,0);scroll.contentY=Math.max(0,Math.min(scroll.contentHeight-scroll.height,at.y-2));return i;}
 function action(id){return click(reveal(id));}
 function capture(i,name,next){busy=true;i.grabToImage(img=>{if(!check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"capture "+name))return;busy=false;step=next;});}
 Timer{interval:250;repeat:true;running:true;onTriggered:{
    if(h.busy)return;if(++h.ticks>160){h.check(false,"timeout");return;}
    const v=h.get("soulWorkspaceViewport"),menu=h.get("soulLayerPanel");if(!v)return;
    if(h.step===0){window.requestActivate();v.forceActiveFocus();if(!window.active)return;
       if(Quickshell.env("SOUL_SNAP_PHASE")==="read"){if(!archive.busy&&archive.refresh())h.step=20;return;}
       const prior=layout.snapshotLayout();prior.placements["upper-1"]=prior.placements["upper-1"].filter(id=>id!=="layer");
       if(!h.check(layout.applyLayout(prior)&&layout.toolsFor("upper-1")[3]==="layer","legacy layout migration and adjacent L"))return;
       if(!h.check(doc.spawn(300,300,64,"Layer proof"),"actual small artwork page"))return;v.centerSelected();
       if(!h.check(h.click(h.get("soulRailTool_layer")),"actual L opens"))return;h.step++;return;}
    if(h.step===1){if(!menu)return;
       if(!h.check(work.layerOpen&&h.get("soulRailTool_layer").labelText==="L"&&h.get("soulLayerBack").idleBorderWidth===1,"canonical L menu frame"))return;
       if(!h.check(h.action("raster")&&doc.layerList(doc.selectedBoard).length===2&&doc.selectedLayer(doc.selectedBoard).storageType==="raster","actual raster pointer"))return;
       if(!h.check(h.action("duplicate")&&doc.layerList(doc.selectedBoard).length===3,"actual duplicate pointer"))return;
       h.capture(menu,"layer-menu-wide",2);return;}
    if(h.step===2){if(!h.check(doc.selectLayer("layer-1")&&doc.beginStroke(12,12,"#ff0000",4,100,"pencil")&&doc.appendStroke(22,22)&&doc.commitStroke(),"actual nonempty source pigment"))return;
       if(!h.check(h.action("group")&&doc.folders(doc.selectedBoard).length===1&&doc.selectedLayer(doc.selectedBoard).folderId===doc.folders(doc.selectedBoard)[0].id,"actual group pointer"))return;
       if(!h.check(h.action("change"),"selection submenu"))return;
       h.step++;return;}
    if(h.step===3){
       if(!h.check(h.action("above")&&doc.selectedFolder(doc.selectedBoard),"actual select folder above"))return;
       if(!h.check(h.action("delete")&&doc.folders(doc.selectedBoard).length===1,"review nonempty folder before deletion"))return;
       h.step++;return;}
    if(h.step===4){
       // Popup lives in window Overlay, not the menu scene subtree.
       const cancel=h.find(window.contentItem,"soulCancelDeleteLayer");
       if(!h.check(cancel&&h.click(cancel)&&doc.folders(doc.selectedBoard).length===1,"cancel reviewed deletion"))return;
       const before=JSON.stringify(doc.layerList(doc.selectedBoard).map(l=>l.content)),fid=doc.selectedFolder(doc.selectedBoard).id;
       if(!h.check(h.action("ungroup")&&doc.folders(doc.selectedBoard).length===0&&JSON.stringify(doc.layerList(doc.selectedBoard).map(l=>l.content))===before,"actual ungroup preserves contents"))return;
       if(!h.check(doc.undoEdit()&&doc.selectedFolder(doc.selectedBoard)?.id===fid&&doc.redoEdit()&&doc.folders(doc.selectedBoard).length===0&&doc.undoEdit()&&doc.selectedFolder(doc.selectedBoard)?.id===fid,"atomic undo redo restores folder"))return;
       h.step++;return;}
    if(h.step===5){if(!h.check(h.action("lower")&&doc.selectedLayer(doc.selectedBoard),"actual select next displayed layer"))return;
       if(!h.check(h.action("settings"),"real properties dialog"))return;h.step++;return;}
    if(h.step===6){const cancel=h.find(window.contentItem,"soulLayerPropertiesCancel");if(!cancel)return;
       if(!h.check(h.click(cancel)&&h.click(h.get("soulRailTool_selection"))&&!work.layerOpen&&work.selectionOpen,"real properties cancel and menu exclusivity"))return;
       window.width=650;window.height=440;h.step++;return;}
    if(h.step===7){if(!h.check(h.click(h.get("soulRailTool_layer")),"compact L open"))return;h.step++;return;}
    if(h.step===8){if(!menu)return;const scroll=h.get("soulLayerScroll"),r=h.reveal("flatten");
       if(!h.check(scroll.contentHeight>scroll.height&&r&&!r.enabled&&h.get("soulLayerBack").visible,"compact bounded scroll and truthful disabled conversion"))return;
       h.capture(menu,"layer-menu-compact",9);return;}
    if(h.step===9){if(!h.check(doc.selectFolder(doc.folders(doc.selectedBoard)[0].id)&&h.action("ungroup")&&doc.folders(doc.selectedBoard).length===0,"final ungroup actual pointer"))return;
       if(!h.check(h.click(h.get("soulLayerBack"))&&!work.layerOpen&&archive.saveSelected(false),"canonical close and actual project save"))return;h.step++;return;}
    if(h.step===10){if(archive.busy)return;if(!h.check(doc.selectedBoard.archiveRef,"saved exact project"))return;console.info("SOUL_LAYER_MENU_NATIVE_PASS");Qt.quit();}
    if(h.step===20){if(archive.busy)return;if(!h.check(archive.entries.length===1&&archive.open(archive.entries[0].ref),"cold project open"))return;h.step++;return;}
    if(h.step===21){if(archive.busy)return;const ls=doc.layerList(doc.selectedBoard),ink=ls.find(l=>l.id==="layer-1")?.content;
       if(!h.check(ls.length===3&&doc.folders(doc.selectedBoard).length===0&&ink?.length===1&&ink[0].color.toLowerCase()==="#ff0000"&&ink[0].points.length===2,"cold exact ungrouped layer and pigment"))return;
       console.info("SOUL_LAYER_MENU_NATIVE_PASS");Qt.quit();}
 }}
}
