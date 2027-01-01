import QtQuick
import QtQuick.Window
import "../../widgets" as W
Window{
 id:root;width:1120;height:790;visible:true;color:"#14101f"
 W.SoulArtboardDraft{id:doc;rgbaTileEnabled:true}
 W.SoulLayoutDraft{id:layout}
 W.SoulCanvasArchiveReader{id:archive;doc:doc}
 W.SoulWorkspace{id:work;anchors.fill:parent;draft:layout;artboardDraft:doc;canvasArchive:archive;editorOpen:false;artboardOpen:false;helpOpen:false}
 property var viewport:null
 Component.onCompleted:viewport=walk(work,"soulWorkspaceViewport")
 function walk(i,name){if(i.objectName===name)return i;for(const c of i.children){const r=walk(c,name);if(r)return r;}return null;}
 function prep(first,second,paths){
    const a=JSON.parse(first),b=JSON.parse(second),assets=JSON.parse(paths);
    layout.setExtent("right-inner",240);layout.setPaneExtent(6,600);
    if(!doc.spawnCanvas(60,60,2480,3508,{dpi:300,colorExpression:"RGB",unit:"px",project:1,paperColor:null},"Tiled affine")||!doc.addRasterLayer()||!doc.addRasterLayer())return false;
    if(!doc.editLayers(record=>{record.layers.find(l=>l.id==="layer-2").content=[a];record.layers.find(l=>l.id==="layer-3").content=[b];record.assetSources=assets;return true;},false,true))return false;
    if(!doc.addLayerToSelection("layer-2"))return false;
    viewport.centerSelected();viewport.zoomCenter(.2);viewport.centerSelected();
    return doc.beginLasso(100,100)&&doc.appendLasso(2200,100)&&doc.appendLasso(2200,900)&&doc.appendLasso(100,900)&&doc.finishLasso();
 }
 function pose(x,y){return doc.updateTransform({dx:x,dy:y});}
 function rotate(){return doc.updateTransform({angle:90,dx:0,dy:800});}
 function state(){return JSON.stringify({notice:doc.notice,layers:doc.layerList(doc.selectedBoard),region:doc.activeRegion,selected:doc.mergeSelectionIds,draft:doc.transformDraft?{tiled:doc.transformDraft.tiled,pending:doc.transformDraft.state?.pending,ready:!!doc.transformDraft.state?.ready,revision:doc.transformDraft.state?.revision}:null});}
 property string sampleBytes:""
 W.SoulArtworkSampler{id:proof;onCompleted:(token,rgba,w,h)=>root.sampleBytes=JSON.stringify(rgba);onRefused:(token,reason)=>root.sampleBytes=JSON.stringify({error:reason})}
 function sample(id,x,y){sampleBytes="";const b=doc.transformBoard(doc.selectedBoard),ls=doc.transformLayers(doc.selectedBoard);return proof.start(id,b,[ls.find(l=>l.id===id)],2,2,false,x,y);}
 function preview(){return JSON.stringify({layers:doc.transformLayers(doc.selectedBoard),paths:doc.transformBoard(doc.selectedBoard).assetSources});}
 function snapshot(){return JSON.stringify(doc.exportSnapshot(doc.selectedId));}
 function reopen(entry,paths){return doc.openArchived(JSON.parse(entry),JSON.parse(paths));}
 function lock(on){return doc.setLayerLocked("layer-2",on);}
}
