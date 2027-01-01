import QtQuick
import QtQuick.Window
import "../../widgets" as W
Window {
 id:root;width:1120;height:790;visible:true;color:"#14101f"
 W.SoulArtboardDraft{id:doc}
 W.SoulLayoutDraft{id:layout}
 W.SoulWorkspace{id:work;anchors.fill:parent;draft:layout;artboardDraft:doc;canvasArchive:null;editorOpen:false;artboardOpen:false;helpOpen:false}
 W.SoulArtworkSampler{id:proof;onCompleted:(token,rgba,w,h)=>root.sample=rgba;onRefused:(token,reason)=>root.error=reason}
 property var sample:null
 property string error:""
 function walk(i,name){if(i.objectName===name)return i;for(const c of i.children){const r=walk(c,name);if(r)return r;}return null;}
 function rect(x,y,r,g,b,a=255){return {kind:"raster-patch",x:x,y:y,width:4,height:4,runs:Array.from({length:4},(_,i)=>[0,i,4,r,g,b,a])}}
 function prep(){
    layout.setExtent("right-inner",240);layout.setPaneExtent(6,600);
    if(!doc.addRasterLayer()||!doc.addRasterLayer())return false;
    if(!doc.editLayers(record=>{record.layers.find(l=>l.id==="layer-2").content=[rect(20,20,255,0,0),rect(5,5,0,255,0)];record.layers.find(l=>l.id==="layer-3").content=[rect(30,20,0,0,255,128)];return true;}))return false;
    if(!doc.addLayerToSelection("layer-2"))return false;
    const view=walk(work,"soulWorkspaceViewport");view.centerSelected();view.zoomCenter(2);view.centerSelected();return true;
 }
 function point(x,y){const view=walk(work,"soulWorkspaceViewport"),b=doc.selectedBoard,p=view.screenAt(b.x+x,b.y+y);return view.mapToItem(root.contentItem,p.x,p.y);}
 function state(){return JSON.stringify({notice:doc.notice,layers:doc.layerList(doc.selectedBoard),region:doc.activeRegion,selected:doc.mergeSelectionIds,draft:doc.transformDraft?{multi:doc.transformDraft.multi,dx:doc.transformDraft.dx,angle:doc.transformDraft.angle,marks:doc.transformDraft.marks}:null});}
 function move(){return doc.updateTransform({dx:20,dy:10});}
 function rotate(){return doc.updateTransform({angle:90,dx:10,dy:10});}
 function invalid(){return doc.updateTransform({dx:500});}
 function lock(on){return doc.setLayerLocked("layer-2",on);}
 function sampleLayer(id,preview){
    sample=null;error="";
    const b=doc.selectedBoard,raw=(preview?doc.transformLayers(b):doc.layerList(b)).find(l=>l.id===id);
    return proof.start(id,b,[raw],80,80,false);
 }
 function pixel(x,y){return sample?JSON.stringify(sample.slice((y*80+x)*4,(y*80+x)*4+4)):"";}
}
