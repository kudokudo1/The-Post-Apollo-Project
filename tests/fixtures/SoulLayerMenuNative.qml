import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot{
 id:h
 property int step:0
 property int ticks:0
 property bool busy:false
 property string copySources:""
 property string rasterSource:""
 property string flattenSources:""
 property string flattenFolders:""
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
    if(h.step===8){if(!menu)return;const scroll=h.get("soulLayerScroll"),r=h.reveal("selected");
       if(!h.check(scroll.contentHeight>scroll.height&&r&&!r.enabled&&h.get("soulLayerBack").visible,"compact bounded scroll and truthful disabled conversion"))return;
       h.capture(menu,"layer-menu-compact",9);return;}
    if(h.step===9){if(!h.check(doc.selectFolder(doc.folders(doc.selectedBoard)[0].id)&&h.action("ungroup")&&doc.folders(doc.selectedBoard).length===0,"final ungroup actual pointer"))return;
       if(!h.check(doc.addLayer()&&doc.commitRegion([{x:12,y:12,w:12},{x:17,y:17,w:4}],{kind:"solid",color:"#0000ff",opacity:100})&&doc.setLayerOpacity(doc.selectedLayer(doc.selectedBoard).id,50),"actual translucent blue source"))return;
       if(!h.check(doc.addLayer()&&doc.commitRegion([{x:40,y:40,w:4}],{kind:"solid",color:"#00ff00",opacity:100})&&doc.setLayerVisible(doc.selectedLayer(doc.selectedBoard).id,false)&&doc.setLayerLocked("layer-1",true),"hidden source and locked original"))return;
       h.copySources=JSON.stringify(doc.layerList(doc.selectedBoard));
       if(!h.check(h.action("visible-copy")&&v.mergeJob,"actual non-destructive visible copy starts sampler"))return;h.step++;return;}
    if(h.step===10){if(v.mergeJob||v.sampleBinding)return;const ls=doc.layerList(doc.selectedBoard),copy=doc.selectedLayer(doc.selectedBoard);
       function pixel(x,y){for(const m of copy.content)for(const r of m.runs??[])if(m.y+r[1]===y&&m.x+r[0]<=x&&x<m.x+r[0]+r[2])return r.slice(3);return [0,0,0,0];}
       const mix=pixel(18,17),hidden=pixel(41,40);
       if(!h.check(ls.length===6&&copy.name==="Visible Composite"&&copy.storageType==="raster"&&JSON.stringify(ls.slice(0,-1))===h.copySources&&mix[0]>=126&&mix[0]<=129&&mix[2]>=126&&mix[2]<=129&&mix[3]===255&&hidden[3]===0,"visible copy exact sample alpha, all originals and hidden retained "+JSON.stringify(mix)))return;
       const raw=JSON.stringify(copy);
       if(!h.check(doc.undoEdit()&&JSON.stringify(doc.layerList(doc.selectedBoard))===h.copySources&&doc.redoEdit()&&JSON.stringify(doc.selectedLayer(doc.selectedBoard))===raw,"actual copy undo/redo unchanged originals"))return;
       if(!h.check(doc.selectLayer("layer-4")&&doc.selectedLayer(doc.selectedBoard).opacity===50,"select actual translucent editable source"))return;
       h.rasterSource=JSON.stringify(doc.selectedLayer(doc.selectedBoard));
       if(!h.check(h.action("rasterize")&&v.mergeJob,"actual Rasterize pointer starts raw sample"))return;h.step++;return;}
    if(h.step===11){if(v.mergeJob||v.sampleBinding)return;const layer=doc.selectedLayer(doc.selectedBoard),source=JSON.parse(h.rasterSource);
       const normalized=Object.assign({},layer),original=Object.assign({},source);delete normalized.content;delete normalized.storageType;delete original.content;delete original.storageType;
       if(!h.check(layer.id==="layer-4"&&layer.storageType==="raster"&&JSON.stringify(normalized)===JSON.stringify(original)&&layer.content.some(m=>m.runs.some(r=>r[3]===0&&r[4]===0&&r[5]===255&&r[6]===255)),"rasterize actual opaque blue raw pixels; 50 percent layer opacity remains separate"))return;
       const raw=JSON.stringify(layer);
       if(!h.check(doc.undoEdit()&&JSON.stringify(doc.selectedLayer(doc.selectedBoard))===h.rasterSource&&doc.redoEdit()&&JSON.stringify(doc.selectedLayer(doc.selectedBoard))===raw,"Rasterize Undo restores exact editable source, Redo restores exact pixels"))return;
       if(!h.check(h.action("convert"),"actual Convert Layer submenu"))return;h.step++;return;}
    if(h.step===12){const impossible=h.reveal("convert-vector");
       if(!h.check(impossible&&!impossible.enabled&&h.action("convert-8")&&v.mergeJob,"real coverage conversion and no pretend vector tracing"))return;h.step++;return;}
    if(h.step===13){if(v.mergeJob||v.sampleBinding)return;const l=doc.selectedLayer(doc.selectedBoard);
       if(!h.check(l.storageType==="coverage8"&&l.coverageTint==="#000000"&&l.opacity===50&&l.content.some(m=>m.runs.some(r=>r[3]===0&&r[4]===0&&r[5]===0&&r[6]===237)),"actual blue converted to darkness times alpha, opacity preserved"))return;
       if(!h.check(h.action("convert-1")&&v.mergeJob,"actual 1-bit conversion"))return;h.step++;return;}
    if(h.step===14){if(v.mergeJob||v.sampleBinding)return;const l=doc.selectedLayer(doc.selectedBoard);
       if(!h.check(l.storageType==="coverage1"&&l.content.every(m=>m.runs.every(r=>r[6]===255))&&doc.undoEdit()&&doc.selectedLayer(doc.selectedBoard).storageType==="coverage8"&&doc.redoEdit()&&doc.selectedLayer(doc.selectedBoard).storageType==="coverage1","1-bit actual threshold and exact history"))return;
       if(!h.check(h.action("convert-halftone")&&v.mergeJob,"actual Halftone conversion"))return;h.step++;return;}
    if(h.step===15){if(v.mergeJob||v.sampleBinding)return;const l=doc.selectedLayer(doc.selectedBoard);
       if(!h.check(l.storageType==="halftone"&&l.halftoneRecipe.spacing===8&&l.coverageTint==="#000000","actual Halftone owner and recipe"))return;
       if(!h.check(h.action("convert-raster")&&v.mergeJob,"actual convert screened coverage to color raster"))return;h.step++;return;}
    if(h.step===16){if(v.mergeJob||v.sampleBinding)return;const l=doc.selectedLayer(doc.selectedBoard);
       if(!h.check(l.storageType==="raster"&&!l.halftoneRecipe&&!l.coverageTint&&l.content.length>0,"actual screened raster pixels and valid type"))return;
       if(!h.check(doc.setLayerLocked("layer-1",false)&&doc.selectLayer("layer-1")&&h.action("convert-vector")&&doc.selectedLayer(doc.selectedBoard).storageType==="vector"&&doc.selectedLayer(doc.selectedBoard).content[0].kind==="stroke"&&doc.setLayerLocked("layer-1",true),"true vector conversion retains existing editable paths"))return;
       if(!h.check(!h.reveal("flatten").enabled&&doc.setLayerLocked("layer-1",false)&&doc.createFolderForSelectedLayer(),"Flatten locked refusal then actual unlocked group"))return;
       h.flattenSources=JSON.stringify(doc.layerList(doc.selectedBoard));h.flattenFolders=JSON.stringify(doc.folders(doc.selectedBoard));
       if(!h.check(h.action("flatten"),"actual reviewed Flatten"))return;h.step++;return;}
    if(h.step===17){const cancel=h.find(window.contentItem,"soulFlattenCancel");
       if(!h.check(cancel&&h.click(cancel)&&JSON.stringify(doc.layerList(doc.selectedBoard))===h.flattenSources&&h.action("flatten"),"cancel exact Flatten review, then reopen"))return;h.step++;return;}
    if(h.step===18){const b=h.find(window.contentItem,"soulFlattenAlpha");if(!h.check(b&&h.click(b)&&v.mergeJob,"actual alpha Flatten commit"))return;h.step++;return;}
    if(h.step===19){if(v.mergeJob||v.sampleBinding)return;const l=doc.selectedLayer(doc.selectedBoard);
       if(!h.check(doc.layerList(doc.selectedBoard).length===1&&doc.folders(doc.selectedBoard).length===0&&l.name==="Flattened Image"&&l.content.length>0&&l.content.reduce((n,m)=>n+m.runs.reduce((q,r)=>q+r[2],0),0)<4096,"alpha flatten actual sparse artwork and all sources removed"))return;
       if(!h.check(doc.undoEdit()&&JSON.stringify(doc.layerList(doc.selectedBoard))===h.flattenSources&&JSON.stringify(doc.folders(doc.selectedBoard))===h.flattenFolders&&doc.redoEdit()&&doc.layerList(doc.selectedBoard).length===1&&doc.undoEdit()&&h.action("flatten"),"one Undo/Redo restores every original and folder; choose paper"))return;
       h.step=30;return;}
    if(h.step===30){const b=h.find(window.contentItem,"soulFlattenPaper");if(!h.check(b&&h.click(b)&&v.mergeJob,"actual paper Flatten commit"))return;h.step++;return;}
    if(h.step===31){if(v.mergeJob||v.sampleBinding)return;const l=doc.selectedLayer(doc.selectedBoard);
       const n=l.content.reduce((n,m)=>n+m.runs.reduce((q,r)=>q+r[2],0),0);
       if(!h.check(doc.layerList(doc.selectedBoard).length===1&&l.content.every(m=>m.runs.every(r=>r[6]===255))&&n===4096&&l.content.some(m=>m.runs.some(r=>r[3]===255&&r[4]===255&&r[5]===255)),"paper flatten fills exact logical page opaque white; no transparency guide"))return;
       if(!h.check(h.click(h.get("soulLayerBack"))&&!work.layerOpen&&archive.saveSelected(false),"canonical close and actual project save"))return;h.step++;return;}
    if(h.step===32){if(archive.busy)return;if(!h.check(doc.selectedBoard.archiveRef,"saved exact project"))return;console.info("SOUL_LAYER_MENU_NATIVE_PASS");Qt.quit();}
    if(h.step===20){if(archive.busy)return;if(!h.check(archive.entries.length===1&&archive.open(archive.entries[0].ref),"cold project open"))return;h.step++;return;}
    if(h.step===21){if(archive.busy)return;const ls=doc.layerList(doc.selectedBoard);
       if(!h.check(ls.length===1&&ls[0].name==="Flattened Image"&&ls[0].storageType==="raster"&&ls[0].content.every(m=>m.runs.every(r=>r[6]===255))&&ls[0].content.reduce((n,m)=>n+m.runs.reduce((q,r)=>q+r[2],0),0)===4096&&doc.folders(doc.selectedBoard).length===0,"cold exact flattened opaque artwork"))return;
       console.info("SOUL_LAYER_MENU_NATIVE_PASS");Qt.quit();}
 }}
}
