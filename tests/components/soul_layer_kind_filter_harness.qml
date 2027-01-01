import QtQuick
import QtQuick.Window
import "../../widgets" as W
Window{
    id:root;width:1400;height:900;visible:true;color:"#14101f"
    W.SoulArtboardDraft{id:doc}
    W.SoulLayoutDraft{id:layout}
    W.SoulWorkspace{id:work;anchors.fill:parent;draft:layout;artboardDraft:doc;canvasArchive:null;editorOpen:false;artboardOpen:false;helpOpen:false}
    W.SoulArtworkSampler{id:sampler;onCompleted:(token,rgba,w,h)=>root.editorBytes=rgba;onRefused:(token,reason)=>root.error=reason}
    W.SoulCanvasExportCapture{id:exporter;onTileReady:tile=>root.exportTile=tile;onRefused:reason=>root.error=reason}
    property var editorBytes:null;property var exportTile:null;property string error:""
    function walk(i,n){if(i.objectName===n)return i;for(const c of i.children){const v=walk(c,n);if(v)return v;}return null;}
    function pane(){return walk(work,"soulPane6ModeOne");}
    function point(x,y){const b=doc.selectedBoard,v=walk(work,"soulWorkspaceViewport"),p=v.screenAt(b.x+x,b.y+y);return v.mapToItem(root.contentItem,p.x,p.y);}
    function rect(x,y,w,h){return Array.from({length:h},(_,i)=>({x:x,y:y+i,w:w}));}
    function prep(url,sha){
        layout.setExtent("right-inner",240);layout.setPaneExtent(6,640);
        const meta={dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:null};
        if(!doc.spawnCanvas(480,360,160,160,meta,"Kind filter test"))return false;
        walk(work,"soulWorkspaceViewport").centerSelected();
        if(!doc.commitRegion(rect(5,5,100,100),{kind:"solid",color:"#ff0000",opacity:100}))return false;
        if(!doc.addVectorLayer()||!doc.beginStroke(15,25,"#0000ff",12,100,"pencil")||!doc.appendStroke(95,25)||!doc.commitStroke())return false;
        const b=doc.selectedBoard,l=doc.selectedLayer(b);
        if(!doc.placeTextLayer(b.id,l.id,15,130,{tool:"text",text:"TEST",size:12,width:70,height:30,align:"left",ink:{hex:"#ffffff",alpha:255},fill:null,opacity:100}))return false;
        if(!doc.addAdjustmentLayer())return false;
        const a=doc.selectedLayer(doc.selectedBoard);
        if(!doc.setAdjustment(doc.selectedId,a.id,a.adjustment,Object.assign({},a.adjustment,{brightness:15})))return false;
        const r=doc.fileObjectReceipt("new");
        if(!doc.acceptFileObject(r,{kind:"image",sha256:sha,width:8,height:6},url))return false;
        if(!doc.selectLayer("layer-2")||!doc.createFolderForSelectedLayer())return false;
        if(!doc.moveLayerToFolder("layer-3","folder-1"))return false;
        if(!doc.selectLayer("layer-1")||!doc.addLayer())return false;
        return doc.selectLayer("layer-6")&&doc.addRowToSelection("layer-2");
    }
    function state(){const b=doc.selectedBoard,p=pane();return JSON.stringify({board:b,selected:b.selectedLayerId,selectedFolder:b.selectedFolderId??"",selection:doc.rowSelectionIds,editSequence:doc.editSequence,
        types:doc.layerList(b).map(l=>[l.id,doc.layerType(l)]),allRows:doc.layerRows(b).map(r=>r.id),display:p.displayRows.map(r=>r.id),context:p.kindProjection.context,filters:p.kindFilters,matchCount:p.kindProjection.matchCount,notice:doc.notice});}
    function railWidth(w){return layout.setExtent("right-inner",w);}
    function editor(){editorBytes=null;error="";let b=doc.selectedBoard;return sampler.start(1,b,doc.layerList(b),120,120,true);}
    function textEditor(){editorBytes=null;error="";let b=doc.selectedBoard;return sampler.start(2,b,doc.layerList(b),120,40,true,0,120);}
    function exportImage(){exportTile=null;error="";let b=doc.selectedBoard;return exporter.start(b,doc.layerList(b),120,120,null);}
    function collapse(){return doc.toggleFolder("folder-1");}
    function resetSelection(){return doc.chooseLayerRow("layer-1");}
    function percentageState(){const l=doc.selectedLayer(doc.selectedBoard);return JSON.stringify({fill:l.fill??100,opacity:l.opacity??100});}
    function undoPercentage(){return doc.undoEdit();}
    function lockPercentage(on){return doc.setLayerLocked(doc.selectedLayer(doc.selectedBoard).id,on);}
    function gradientControls(){
        layout.setExtent("left-inner",160);layout.setPaneExtent(2,200);
        if(layout.paneOneActiveButton!=="2:3")layout.togglePaneButton(2,3);
        return layout.setPaneMode(2,2);
    }
    function gradientOpacity(){return layout.strokeFor("2:3").opacity;}
}
