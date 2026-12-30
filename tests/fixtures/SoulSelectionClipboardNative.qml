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
 SoulArtboardDraft{id:document}
 SoulLayoutDraft{id:layout}
 SoulCanvasArchiveReader{id:archiveOwner;doc:document}
 Window{
    id:window;visible:true;width:1400;height:900;color:"#14101f"
    SoulWorkspace{id:work;objectName:"soulWidgetFrame";anchors.fill:parent;draft:layout;artboardDraft:document;canvasArchive:archiveOwner;editorOpen:false;artboardOpen:false;helpOpen:false}
 }
 function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children||[]){const q=find(c,n);if(q)return q;}return null;}
 function get(n){return find(work,n);}
 function check(ok,label){if(!ok){console.error("SOUL_CLIP_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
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
        if(Quickshell.env("SOUL_CLIP_PHASE")==="read"){if(!archive.busy&&archive.refresh())h.step=20;return;}
        const meta={dpi:300,colorExpression:"RGB",unit:"px",project:1,paperColor:"#ffffff"};
        if(!h.check(a.spawnCanvas(1240,1754,2480,3508,meta,"A4 clipboard"),"actual A4 page"))return;
        d.setExtent("left-outer",100);d.setExtent("left-inner",180);d.setPaneExtent(2,320);view.centerSelected();
        const runs=Array.from({length:40},(_,i)=>({x:1200,y:1730+i,w:60}));
        if(!h.check(a.commitRegion(runs,{kind:"solid",color:"#ff0000",opacity:100})&&a.setLayerOpacity("layer-1",50),"actual red vector fill with layer opacity"))return;
        if(!h.check(a.beginLasso(1210,1740)&&a.appendLasso(1230,1740)&&a.appendLasso(1230,1760)&&a.appendLasso(1210,1760)&&a.finishLasso()&&a.activeRegion.pixels===400,"actual sparse active selection"))return;h.step++;return;}
    if(h.step===2){if(!h.check(h.click(h.get("soulPaneOneSection_3_button_1"))&&h.get("soulSelectionCopy")&&h.get("soulSelectionCopy").enabled,"actual P2 clipboard controls"))return;h.step++;return;}
    if(h.step===3){if(!h.check(h.key(view,Qt.Key_C)&&view.sampleBinding?.action==="selection-capture"&&sampler.request?.width===20&&sampler.request?.offsetX===1210,"actual Ctrl+C bounded selection tile"))return;h.step++;return;}
    if(h.step===4){if(view.sampleBinding)return;const p=a.selectionClipboard;if(!h.check(p&&p.x===1210&&p.y===1740&&p.width===20&&p.height===20&&p.rgba[0]===255&&p.rgba[3]===255&&a.selectedLayer(a.selectedBoard).content.length===1,"actual copied raw artwork, no change, intrinsic alpha"))return;
        if(!h.check(h.key(view,Qt.Key_X)&&view.sampleBinding?.action==="selection-capture","actual Ctrl+X"))return;h.step++;return;}
    if(h.step===5){if(view.sampleBinding)return;const l=a.selectedLayer(a.selectedBoard);if(!h.check(l.content.length===2&&l.content[1].kind==="raster-cut"&&l.content[1].runs.length===20&&a.selectionClipboard.x===1210,"actual reversible Cut mask"))return;if(!h.check(h.click(h.get("soulPaneOneSection_4_button_8"))&&view.eyedropperActive,"actual Eyedropper verify cut"))return;h.step++;return;}
    if(h.step===6){h.point(view,a.selectedBoard,1215,1745);h.step++;return;}
    if(h.step===7){if(view.sampleBinding)return;if(!h.check(d.colorDraft.selectedAlpha===0,"Cut creates actual alpha hole"))return;h.point(view,a.selectedBoard,1205,1735);h.step++;return;}
    if(h.step===8){if(view.sampleBinding)return;if(!h.check(d.colorDraft.selectedHex.toLowerCase()==="#ff0000","uncut artwork retained"))return;if(!h.check(h.key(view,Qt.Key_V),"actual Ctrl+V"))return;h.step++;return;}
    if(h.step===9){const l=a.selectedLayer(a.selectedBoard),marks=l.content;if(!h.check(l.id==="layer-2"&&a.layerType(l)==="Raster"&&marks.length===1&&marks[0].kind==="raster-patch"&&marks[0].x===1210&&marks[0].runs.length===20,"Paste created actual raster layer at original absolute position"))return;
        if(!h.check(h.key(view,Qt.Key_Z)&&a.layerList(a.selectedBoard).length===1&&h.key(view,Qt.Key_Z)&&a.layerList(a.selectedBoard)[0].content.length===1,"chronological actual Undo Paste then Cut"))return;
        if(!h.check(h.key(view,Qt.Key_Z,Qt.ControlModifier|Qt.ShiftModifier)&&a.layerList(a.selectedBoard)[0].content.length===2&&h.key(view,Qt.Key_Z,Qt.ControlModifier|Qt.ShiftModifier)&&a.layerList(a.selectedBoard).length===2,"actual Redo Cut and Paste"))return;
        h.point(view,a.selectedBoard,1215,1745);h.step++;return;}
    if(h.step===10){if(view.sampleBinding)return;if(!h.check(d.colorDraft.selectedHex.toLowerCase()==="#ff0000","actual pasted artwork restored"))return;console.warn("SOUL_CLIP_RECORDS",JSON.stringify(a.layerList(a.selectedBoard)));if(!h.check(archive.saveSelected(false),"save typed raster marks"))return;h.step++;return;}
    if(h.step===11){if(archive.busy)return;if(!h.check(a.selectedBoard.archiveRef,"saved patch"))return;h.capture(work,"soul-clipboard-ui",12);return;}
    if(h.step===12){console.warn("SOUL_CLIP_WRITE_PASS");Qt.quit();}
    if(h.step===20){if(archive.busy)return;if(!h.check(archive.entries.length===1&&archive.open(archive.entries[0].ref),"cold open"))return;h.step++;return;}
    if(h.step===21){if(archive.busy)return;const ls=a.layerList(a.selectedBoard);if(!h.check(ls.length===2&&ls[0].content[1].kind==="raster-cut"&&ls[1].content[0].kind==="raster-patch"&&a.selectedBoard.nextLayerId===3,"exact typed cold raster records and counters"))return;console.warn("SOUL_CLIP_RECORDS",JSON.stringify(ls));view.centerSelected();d.setExtent("left-outer",100);d.setExtent("left-inner",180);d.togglePaneButton(3,7);h.step++;return;}
    if(h.step===22){if(!h.check(view.eyedropperActive,"cold Eyedropper"))return;h.point(view,a.selectedBoard,1215,1745);h.step++;return;}
    if(h.step===23){if(view.sampleBinding)return;if(!h.check(d.colorDraft.selectedHex.toLowerCase()==="#ff0000"&&a.setLayerVisible("layer-2",false),"cold pasted red and independent visibility"))return;h.point(view,a.selectedBoard,1215,1745);h.step++;return;}
    if(h.step===24){if(view.sampleBinding)return;if(!h.check(d.colorDraft.selectedAlpha===0,"cold original actual Cut hole under hidden pasted layer"))return;console.warn("SOUL_CLIP_READ_PASS");Qt.quit();}
 }}
}
