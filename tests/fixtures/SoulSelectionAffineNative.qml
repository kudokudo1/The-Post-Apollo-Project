import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot{
 id:h
 property int step:0
 property int ticks:0
 property bool busy:false
 property bool inTick:false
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
 function check(ok,label){if(!ok){console.error("SOUL_TRANSFORM_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(i){return i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function key(view,k,mods=Qt.ControlModifier){view.forceActiveFocus();return pointer.keyClick(k,mods,0);}
 function point(view,b,x,y){const p=view.screenAt(b.x+x,b.y+y);return pointer.mouseClick(view,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);}
 function capture(i,name,next){busy=true;i.grabToImage(img=>{if(!check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"capture "+name))return;busy=false;step=next;});}
 Timer{interval:250;repeat:true;running:true;onTriggered:{
    if(h.busy||h.inTick)return;h.inTick=true;try{if(++h.ticks>200){h.check(false,"timeout "+h.step+" "+document.notice);return;}
    const a=document,d=layout,archive=archiveOwner,view=h.get("soulWorkspaceViewport"),sampler=h.get("soulArtworkSampler");
    if(!view||!sampler)return;
    if(h.step===0){window.requestActivate();view.forceActiveFocus();if(!window.active)return;h.step++;return;}
    if(h.step===1){
        if(Quickshell.env("SOUL_TRANSFORM_PHASE")==="read"){if(!archive.busy&&archive.refresh())h.step=20;return;}
        const meta={dpi:300,colorExpression:"RGB",unit:"px",project:1,paperColor:"#ffffff"};
        if(!h.check(a.spawnCanvas(1240,1754,2480,3508,meta,"A4 transform"),"actual A4 page"))return;
        d.setExtent("left-outer",100);d.setExtent("left-inner",180);d.setPaneExtent(2,320);view.centerSelected();
        const runs=Array.from({length:40},(_,i)=>({x:1200,y:1730+i,w:60}));
        if(!h.check(a.commitRegion(runs,{kind:"solid",color:"#ff0000",opacity:100})&&a.setLayerOpacity("layer-1",50),"actual red vector fill with layer opacity"))return;
        if(!h.check(a.beginLasso(1210,1740)&&a.appendLasso(1230,1740)&&a.appendLasso(1230,1760)&&a.appendLasso(1210,1760)&&a.finishLasso()&&a.activeRegion.pixels===400,"actual sparse active selection"))return;h.step++;return;}
    if(h.step===2){if(!h.check(h.key(view,Qt.Key_K,Qt.NoModifier)&&view.sampleBinding?.action==="selection-capture","actual K Move"))return;h.step++;return;}
    if(h.step===3){if(view.sampleBinding)return;if(!h.check(a.transformActive&&a.transformDraft.mode==="move"&&a.selectedLayer(a.selectedBoard).content.length===1,"bounded raw transform sample, no mutation"))return;
        const p=view.screenAt(a.selectedBoard.x+1220,a.selectedBoard.y+1750),q=view.screenAt(a.selectedBoard.x+1290,a.selectedBoard.y+1750);
        pointer.mousePress(view,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);pointer.mouseMove(view,q.x,q.y,75,Qt.LeftButton,Qt.NoModifier);pointer.mouseRelease(view,q.x,q.y,Qt.LeftButton,Qt.NoModifier,0);h.step++;return;}
    if(h.step===4){if(!h.check(a.transformDraft.dx===70&&a.transformDraft.selection.bounds.x===1280&&a.selectedLayer(a.selectedBoard).content.length===1,"actual drag preview exact displacement without mutation"))return;h.capture(work,"soul-transform-preview",5);return;}
    if(h.step===5){if(!h.check(h.click(h.get("soulTransformApply"))&&a.selectedLayer(a.selectedBoard).content.length===3&&a.activeRegion.bounds.x===1280,"actual Apply moves same layer and selection"))return;
        if(!h.check(h.key(view,Qt.Key_Z)&&a.selectedLayer(a.selectedBoard).content.length===1&&a.activeRegion.bounds.x===1210&&h.key(view,Qt.Key_Z,Qt.ControlModifier|Qt.ShiftModifier)&&a.selectedLayer(a.selectedBoard).content.length===3&&a.activeRegion.bounds.x===1280,"atomic actual Undo and Redo"))return;
        if(!h.check(h.key(view,Qt.Key_T)&&view.sampleBinding,"actual Ctrl+T"))return;h.step++;return;}
    if(h.step===6){if(view.sampleBinding)return;if(d.paneMode(2)!==2){if(!h.check(h.click(h.get("soulPane2Mode_2")),"open actual transform Sliders"))return;return;}if(!h.check(a.transformActive&&a.transformDraft.mode==="scale"&&h.get("soulTransform_sx")?.visible&&h.get("soulTransform_angle")?.visible&&!h.get("soulTransformApply")?.visible,"P2 canonical scale/angle controls"))return;
        if(!h.check(a.updateTransform({sx:150,sy:150,angle:90})&&a.transformDraft.selection.bounds.w===30,"actual rotated scaled sample"))return;
        if(!h.check(h.click(h.get("soulPane2Mode_1"))&&h.click(h.get("soulTransformCancel"))&&a.selectedLayer(a.selectedBoard).content.length===3,"Cancel never mutates"))return;
        if(!h.check(h.key(view,Qt.Key_T,Qt.ControlModifier|Qt.ShiftModifier),"actual Ctrl+Shift+T"))return;h.step++;return;}
    if(h.step===7){if(view.sampleBinding)return;if(d.paneMode(2)!==2){if(!h.check(h.click(h.get("soulPane2Mode_2")),"open actual Free Transform Sliders"))return;return;}if(!h.check(a.transformActive&&a.transformDraft.mode==="free"&&h.get("soulTransform_sy")?.visible&&h.get("soulTransform_shear")?.visible,"actual Free Transform independent scale+shear controls"))return;
        if(!h.check(a.updateTransform({sx:150,sy:100,angle:0,shear:50})&&a.transformDraft.selection.bounds.w===40&&h.click(h.get("soulPane2Mode_1")),"actual free affine preview and Tool Group selection"))return;h.step=71;return;}
    if(h.step===71){const apply=h.get("soulTransformApply");if(!h.check(d.paneMode(2)===1&&apply?.visible&&apply.enabled&&h.click(apply),"actual remounted Free Transform Apply pointer"))return;h.step=72;return;}
    if(h.step===72){if(!h.check(!a.transformActive&&a.selectedLayer(a.selectedBoard).content.length===5&&a.activeRegion.bounds.w===40,"actual free affine transform applied"))return;
        if(!h.check(h.click(h.get("soulPaneOneSection_4_button_8"))&&view.eyedropperActive,"actual Eyedropper"))return;h.step=8;return;}
    if(h.step===8){h.point(view,a.selectedBoard,1215,1745);h.step++;return;}
    if(h.step===9){if(view.sampleBinding)return;if(!h.check(d.colorDraft.selectedAlpha===0,"original genuine alpha hole"))return;h.point(view,a.selectedBoard,1290,1750);h.step++;return;}
    if(h.step===10){if(view.sampleBinding)return;if(!h.check(d.colorDraft.selectedHex.toLowerCase()==="#ff0000","transformed real artwork"))return;console.warn("SOUL_TRANSFORM_RECORDS",JSON.stringify(a.layerList(a.selectedBoard)));if(!h.check(archive.saveSelected(false),"save typed transform marks"))return;h.step++;return;}
    if(h.step===11){if(archive.busy)return;if(!h.check(a.selectedBoard.archiveRef,"saved transform"))return;h.capture(work,"soul-transform-ui",12);return;}
    if(h.step===12){console.warn("SOUL_TRANSFORM_WRITE_PASS");Qt.quit();}
    if(h.step===20){if(archive.busy)return;if(!h.check(archive.entries.length===1&&archive.open(archive.entries[0].ref),"cold open"))return;h.step++;return;}
    if(h.step===21){if(archive.busy)return;const ls=a.layerList(a.selectedBoard);if(!h.check(ls.length===1&&ls[0].content.length===5&&ls[0].content[4].kind==="raster-patch","exact typed cold transformed records"))return;console.warn("SOUL_TRANSFORM_RECORDS",JSON.stringify(ls));view.centerSelected();d.setExtent("left-outer",100);d.setExtent("left-inner",180);d.togglePaneButton(3,7);h.step++;return;}
    if(h.step===22){if(!h.check(view.eyedropperActive,"cold Eyedropper"))return;h.point(view,a.selectedBoard,1290,1750);h.step++;return;}
    if(h.step===23){if(view.sampleBinding)return;if(!h.check(d.colorDraft.selectedHex.toLowerCase()==="#ff0000","cold transformed red"))return;h.point(view,a.selectedBoard,1215,1745);h.step++;return;}
    if(h.step===24){if(view.sampleBinding)return;if(!h.check(d.colorDraft.selectedAlpha===0,"cold original actual alpha hole"))return;console.warn("SOUL_TRANSFORM_READ_PASS");Qt.quit();}
 }finally{h.inTick=false;}
 }}
}
