import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot{
 id:h
 property int step:0
 property int ticks:0
 property bool busy:false
 property string expectedOverlap:""
 property string firstMerged:""
 property string secondMerged:""
 property string hiddenId:""
 TestEvent{id:pointer}
 SoulArtboardDraft{id:document}
 SoulLayoutDraft{id:layout}
 SoulCanvasArchiveReader{id:archiveOwner;doc:document}
 Window{
    id:window;visible:true;width:1400;height:900;color:"#14101f"
    SoulWorkspace{id:work;objectName:"soulWidgetFrame";anchors.fill:parent;draft:layout;artboardDraft:document;canvasArchive:archiveOwner;editorOpen:false;artboardOpen:false;helpOpen:false}
 }
 function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children||[]){const q=find(c,n);if(q)return q;}return null;}
 function get(n){return find(work,n);}
 function check(ok,label){if(!ok){console.error("SOUL_LAYER_MERGE_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(i){return i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function key(view,k,mods=Qt.ControlModifier){view.forceActiveFocus();return pointer.keyClick(k,mods,0);}
 function point(view,b,x,y){const p=view.screenAt(b.x+x,b.y+y);return pointer.mouseClick(view,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);}
 function capture(i,name,next){busy=true;i.grabToImage(img=>{if(!check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"capture "+name))return;busy=false;step=next;});}
 Timer{interval:250;repeat:true;running:true;onTriggered:{
    if(h.busy)return;if(++h.ticks>200){h.check(false,"timeout "+h.step+" "+document.notice);return;}
    const a=document,d=layout,archive=archiveOwner,view=h.get("soulWorkspaceViewport"),sampler=h.get("soulArtworkSampler");
    if(!view||!sampler)return;
    if(h.step===0){window.requestActivate();view.forceActiveFocus();if(!window.active)return;h.step++;return;}
    if(h.step===1){
        if(Quickshell.env("SOUL_LAYER_MERGE_PHASE")==="read"){if(!archive.busy&&archive.refresh())h.step=20;return;}
        const meta={dpi:300,colorExpression:"RGB",unit:"px",project:1,paperColor:"#ffffff"};
        if(!h.check(a.spawnCanvas(480,360,700,600,meta,"Layer merge"),"actual tiled merge page"))return;
        d.setExtent("left-outer",100);d.setExtent("left-inner",180);d.setExtent("right-inner",240);d.setPaneExtent(2,300);d.setPaneExtent(6,600);view.centerSelected();
        const red=Array.from({length:40},(_,i)=>({x:490,y:260+i,w:40})),blue=red.map(q=>({x:q.x+20,y:q.y,w:q.w}));
        if(!h.check(a.commitRegion(red,{kind:"solid",color:"#ff0000",opacity:100})&&a.addLayer()&&a.commitRegion(blue,{kind:"solid",color:"#0000ff",opacity:100})&&a.setLayerOpacity("layer-2",50),"actual two normal translucent-over-opaque layers"))return;
        if(!h.check(h.click(h.get("soulPaneOneSection_4_button_8"))&&view.eyedropperActive,"actual sample before merge"))return;h.point(view,a.selectedBoard,520,280);h.step++;return;}
    if(h.step===2){if(view.sampleBinding)return;h.expectedOverlap=d.colorDraft.selectedHex;if(!h.check(a.setLayerLocked("layer-2",true)&&!a.mergeReceipt("below")&&a.setLayerLocked("layer-2",false)&&a.setLayerBlend("layer-2","multiply")&&!a.mergeReceipt("below")&&a.setLayerBlend("layer-2","normal"),"locked and nonnormal pair refused without mutation"))return;if(!h.check(h.expectedOverlap.toLowerCase()!=="#ff0000"&&h.expectedOverlap.toLowerCase()!=="#0000ff"&&h.key(view,Qt.Key_E)&&view.mergeJob&&h.key(view,Qt.Key_Escape,Qt.NoModifier)&&!view.mergeJob&&a.layerList(a.selectedBoard).length===2&&h.key(view,Qt.Key_E)&&view.mergeJob,"actual Ctrl+E Merge Below starts tiled source, Esc cancellation without mutation"))return;h.step++;return;}
    if(h.step===3){if(view.mergeJob||view.sampleBinding)return;const l=a.selectedLayer(a.selectedBoard);h.firstMerged=l.id;
        if(!h.check(a.layerList(a.selectedBoard).length===1&&l.id==="layer-3"&&l.content.length===2&&a.layerType(l)==="Raster","actual two sparse tile marks merged as one layer"))return;h.point(view,a.selectedBoard,520,280);h.step++;return;}
    if(h.step===4){if(view.sampleBinding)return;if(!h.check(d.colorDraft.selectedHex===h.expectedOverlap&&h.key(view,Qt.Key_Z)&&a.layerList(a.selectedBoard).length===2&&h.key(view,Qt.Key_Z,Qt.ControlModifier|Qt.ShiftModifier)&&a.layerList(a.selectedBoard).length===1,"actual merged overlap pixel exact and atomic Undo/Redo"))return;
        if(!h.check(a.addLayer()&&a.commitRegion([{x:200,y:200,w:20}],{kind:"solid",color:"#00ff00",opacity:100})&&a.addLayer()&&a.commitRegion([{x:230,y:200,w:20}],{kind:"solid",color:"#ffff00",opacity:100}),"actual additional two layers"))return;h.step++;return;}
    if(h.step===5){const a4=h.get("soulLayerEntry_layer-4"),a5=h.get("soulLayerEntry_layer-5");if(!a4||!a5)return;if(!h.check(pointer.mouseClick(a4,a4.width/2,a4.height/2,Qt.LeftButton,Qt.ControlModifier,0)&&pointer.mouseClick(a5,a5.width/2,a5.height/2,Qt.LeftButton,Qt.ControlModifier,0)&&a.mergeSelectionIds.length===2&&a.selectedLayer(a.selectedBoard).id==="layer-5","actual row Ctrl-click merge membership independent of active editing layer"))return;
        if(!h.check(h.key(view,Qt.Key_E,Qt.ShiftModifier|Qt.AltModifier)&&view.mergeJob,"actual Shift+Alt+E Merge Selected"))return;h.step++;return;}
    if(h.step===6){if(view.mergeJob||view.sampleBinding)return;const ls=a.layerList(a.selectedBoard);h.secondMerged=a.selectedLayer(a.selectedBoard).id;if(!h.check(ls.length===2&&h.secondMerged==="layer-6"&&ls.some(l=>l.id===h.firstMerged)&&a.mergeSelectionIds.length===0,"actual selected pair merged, unrelated original retained"))return;
        if(!h.check(h.key(view,Qt.Key_Z)&&a.layerList(a.selectedBoard).length===3&&a.mergeSelectionIds.length===2&&h.key(view,Qt.Key_Z,Qt.ControlModifier|Qt.ShiftModifier)&&a.layerList(a.selectedBoard).length===2&&a.mergeSelectionIds.length===0,"selected merge Undo restores multi set and Redo clears"))return;if(!h.check(a.addLayer()&&a.commitRegion([{x:250,y:220,w:20}],{kind:"solid",color:"#ff00ff",opacity:100}),"actual third hidden layer"))return;h.hiddenId=a.selectedLayer(a.selectedBoard).id;
        if(!h.check(a.setLayerVisible(h.hiddenId,false)&&a.selectLayer(h.secondMerged)&&a.createFolderForSelectedLayer(),"actual hidden layer and isolated visible group"))return;h.step++;return;}
    if(h.step===7){const f=a.selectedLayer(a.selectedBoard)?.folderId;if(!h.check(f&&a.setFolderOpacity(f,50)&&h.key(view,Qt.Key_E,Qt.ControlModifier|Qt.ShiftModifier)&&view.mergeJob,"actual Ctrl+Shift+E Merge Visible including isolated group"))return;h.step++;return;}
    if(h.step===8){if(view.mergeJob||view.sampleBinding)return;const ls=a.layerList(a.selectedBoard);if(!h.check(ls.length===2&&ls.some(l=>l.id===h.hiddenId&&!l.visible)&&a.selectedLayer(a.selectedBoard).id==="layer-8"&&a.selectedLayer(a.selectedBoard).opacity===100&&!(a.selectedLayer(a.selectedBoard).folderId)&&a.selectedLayer(a.selectedBoard).content.some(m=>m.runs.some(r=>r[3]===0&&r[4]===255&&r[5]===0&&r[6]>=127&&r[6]<=128)),"actual visible merged into root; hidden retained"))return;if(!h.check(h.key(view,Qt.Key_Z)&&a.layerList(a.selectedBoard).length===3&&h.key(view,Qt.Key_Z,Qt.ControlModifier|Qt.ShiftModifier)&&a.layerList(a.selectedBoard).length===2,"visible group merge Undo/Redo restores hidden and source layers"))return;h.point(view,a.selectedBoard,520,280);h.step++;return;}
    if(h.step===9){if(view.sampleBinding)return;if(!h.check(d.colorDraft.selectedHex===h.expectedOverlap,"visible merge preserves exact previous composite"))return;h.point(view,a.selectedBoard,205,200);h.step++;return;}
    if(h.step===10){if(view.sampleBinding)return;if(!h.check(d.colorDraft.selectedHex.toLowerCase()==="#00ff00","visible merge includes actual group pigment"))return;console.warn("SOUL_LAYER_MERGE_RECORDS",JSON.stringify(a.layerList(a.selectedBoard)));if(!h.check(archive.saveSelected(false),"save merged layers"))return;h.step++;return;}
    if(h.step===11){if(archive.busy)return;if(!h.check(a.selectedBoard.archiveRef,"saved merged artwork"))return;h.capture(work,"soul-layer-merge",12);return;}
    if(h.step===12){console.warn("SOUL_LAYER_MERGE_WRITE_PASS");Qt.quit();}
    if(h.step===20){if(archive.busy)return;if(!h.check(archive.entries.length===1&&archive.open(archive.entries[0].ref),"cold merged open"))return;h.step++;return;}
    if(h.step===21){if(archive.busy)return;const ls=a.layerList(a.selectedBoard);if(!h.check(ls.length===2&&ls.some(l=>l.id==="layer-7"&&!l.visible)&&ls.some(l=>l.id==="layer-8"&&a.layerType(l)==="Raster")&&a.selectedBoard.nextLayerId===9,"exact cold layer identities and raster records"))return;console.warn("SOUL_LAYER_MERGE_RECORDS",JSON.stringify(ls));view.centerSelected();d.setExtent("left-outer",100);d.setExtent("left-inner",180);d.togglePaneButton(3,7);h.step++;return;}
    if(h.step===22){if(!h.check(view.eyedropperActive,"cold Eyedropper"))return;h.point(view,a.selectedBoard,205,200);h.step++;return;}
    if(h.step===23){if(view.sampleBinding)return;if(!h.check(d.colorDraft.selectedHex.toLowerCase()==="#00ff00","cold visible merged group exact"))return;console.warn("SOUL_LAYER_MERGE_READ_PASS");Qt.quit();}
 }}
}
