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
 function check(ok,label){if(!ok){console.error("SOUL_MESH_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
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
        if(Quickshell.env("SOUL_MESH_PHASE")==="read"){if(!archive.busy&&archive.refresh())h.step=20;return;}
        const meta={dpi:300,colorExpression:"RGB",unit:"px",project:1,paperColor:"#ffffff"};
        if(!h.check(a.spawnCanvas(1240,1754,2480,3508,meta,"A4 mesh"),"actual A4 page"))return;
        d.setExtent("left-outer",100);d.setExtent("left-inner",180);d.setPaneExtent(2,320);view.centerSelected();
        const runs=Array.from({length:60},(_,i)=>({x:1200,y:1730+i,w:30})),blue=runs.map(r=>({x:r.x+30,y:r.y,w:r.w}));
        if(!h.check(a.commitRegion(runs,{kind:"solid",color:"#ff0000",opacity:100})&&a.commitRegion(blue,{kind:"solid",color:"#0000ff",opacity:100})&&a.setLayerOpacity("layer-1",50),"actual red vector fill with layer opacity"))return;
        if(!h.check(a.beginLasso(1200,1730)&&a.appendLasso(1260,1730)&&a.appendLasso(1260,1790)&&a.appendLasso(1200,1790)&&a.finishLasso()&&a.activeRegion.pixels===3600,"actual sparse active selection"))return;h.step++;return;}
    if(h.step===2){if(!h.check(h.key(view,Qt.Key_J,Qt.NoModifier)&&view.sampleBinding?.action==="selection-capture","actual J Mesh"))return;h.step++;return;}
    if(h.step===3){if(view.sampleBinding)return;if(!h.check(a.transformActive&&a.transformDraft.mode==="mesh"&&a.transformDraft.nodes.length===9&&a.selectedLayer(a.selectedBoard).content.length===2,"actual bounded native mesh source"))return;
        const p=view.screenAt(a.selectedBoard.x+1230,a.selectedBoard.y+1760),q=view.screenAt(a.selectedBoard.x+1242,a.selectedBoard.y+1768);
        if(!h.check(h.get("soulMeshNode_4")&&h.get("soulMeshNode_4").visible,"actual center mesh handle"))return;
        pointer.mousePress(view,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);pointer.mouseMove(view,q.x,q.y,75,Qt.LeftButton,Qt.NoModifier);pointer.mouseRelease(view,q.x,q.y,Qt.LeftButton,Qt.NoModifier,0);h.step++;return;}
    if(h.step===4){if(!h.check(a.transformDraft.nodes[4][0]===1242&&Math.abs(a.transformDraft.nodes[4][1]-1768)<=1&&a.transformDraft.marks.length===2&&a.selectedLayer(a.selectedBoard).content.length===2,"actual drag center mesh point deforms preview only"))return;
        if(!h.check(!a.updateMeshNode(4,1300,1800)&&a.transformDraft.nodes[4][0]===1242,"actual folded mesh refused without preview change"))return;
        h.capture(work,"soul-mesh-preview",5);return;}
    if(h.step===5){if(!h.check(h.click(h.get("soulTransformApply"))&&a.selectedLayer(a.selectedBoard).content.length===4,"actual Apply same layer"))return;
        if(!h.check(h.key(view,Qt.Key_Z)&&a.selectedLayer(a.selectedBoard).content.length===2&&h.key(view,Qt.Key_Z,Qt.ControlModifier|Qt.ShiftModifier)&&a.selectedLayer(a.selectedBoard).content.length===4,"atomic mesh undo/redo"))return;
        if(!h.check(h.click(h.get("soulPaneOneSection_4_button_8"))&&view.eyedropperActive,"actual Eyedropper"))return;h.step++;return;}
    if(h.step===6){h.point(view,a.selectedBoard,1236,1765);h.step++;return;}
    if(h.step===7){if(view.sampleBinding)return;if(!h.check(d.colorDraft.selectedHex.toLowerCase()==="#ff0000","actual nonlinear mesh moved red-blue boundary"))return;h.point(view,a.selectedBoard,1255,1765);h.step++;return;}
    if(h.step===8){if(view.sampleBinding)return;if(!h.check(d.colorDraft.selectedHex.toLowerCase()==="#0000ff","actual blue preserved"))return;console.warn("SOUL_MESH_RECORDS",JSON.stringify(a.layerList(a.selectedBoard)));if(!h.check(archive.saveSelected(false),"save mesh patch"))return;h.step++;return;}
    if(h.step===9){if(archive.busy)return;if(!h.check(a.selectedBoard.archiveRef,"saved mesh"))return;h.capture(work,"soul-mesh-ui",10);return;}
    if(h.step===10){console.warn("SOUL_MESH_WRITE_PASS");Qt.quit();}
    if(h.step===20){if(archive.busy)return;if(!h.check(archive.entries.length===1&&archive.open(archive.entries[0].ref),"cold open"))return;h.step++;return;}
    if(h.step===21){if(archive.busy)return;const ls=a.layerList(a.selectedBoard);if(!h.check(ls.length===1&&ls[0].content.length===4&&ls[0].content[3].kind==="raster-patch","exact cold mesh records"))return;console.warn("SOUL_MESH_RECORDS",JSON.stringify(ls));view.centerSelected();d.setExtent("left-outer",100);d.setExtent("left-inner",180);d.togglePaneButton(3,7);h.step++;return;}
    if(h.step===22){if(!h.check(view.eyedropperActive,"cold Eyedropper"))return;h.point(view,a.selectedBoard,1236,1765);h.step++;return;}
    if(h.step===23){if(view.sampleBinding)return;if(!h.check(d.colorDraft.selectedHex.toLowerCase()==="#ff0000","cold actual nonlinear red"))return;h.point(view,a.selectedBoard,1255,1765);h.step++;return;}
    if(h.step===24){if(view.sampleBinding)return;if(!h.check(d.colorDraft.selectedHex.toLowerCase()==="#0000ff","cold actual blue"))return;console.warn("SOUL_MESH_READ_PASS");Qt.quit();}
 }}
}
