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
    property var editorBytes:null
    property var exportTile:null
    property string error:""
    function walk(i,n){if(i.objectName===n)return i;for(const c of i.children){const v=walk(c,n);if(v)return v;}return null;}
    function point(x,y){const b=doc.selectedBoard,v=walk(work,"soulWorkspaceViewport"),p=v.screenAt(b.x+x,b.y+y);return v.mapToItem(root.contentItem,p.x,p.y);}
    function rect(x,y,w,h){return Array.from({length:h},(_,i)=>({x:x,y:y+i,w:w}));}
    function fill(runs,color,opacity=100){return doc.commitRegion(runs,{kind:"solid",color:color,opacity:opacity});}
    function state(){const b=doc.selectedBoard;return JSON.stringify({solo:b.soloVisibility??null,layers:doc.layerList(b),rows:doc.layerRows(b).map(r=>r.id),selected:b.selectedLayerId,selectedFolder:b.selectedFolderId??"",folders:doc.folders(b),pending:doc.pendingStroke!==null,tool:layout.paneOneActiveButton,brushActive:walk(work,"soulWorkspaceViewport").brushActive,notice:doc.notice});}
    function prep(){layout.setExtent("right-inner",250);layout.setPaneExtent(6,640);
        const meta={dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:null};
        if(!doc.spawnCanvas(480,360,120,120,meta,"Stack order"))return false;
        walk(work,"soulWorkspaceViewport").centerSelected();layout.colorDraft.sampleRgba(0,255,0,255);
        // Blue top has a real empty central window, plus a separate measured 50% alpha area.
        let runs=rect(20,20,60,15).concat(rect(20,35,15,25),rect(65,35,15,25),rect(20,60,60,15));
        runs.sort((a,b)=>a.y-b.y||a.x-b.x);
        return fill(rect(10,10,80,80),"#ff0000")&&doc.addLayer()&&fill(runs,"#0000ff")&&fill(rect(80,20,10,20),"#0000ff",50);
    }
    function editor(){editorBytes=null;error="";let b=doc.selectedBoard;return sampler.start(1,b,doc.layerList(b),120,120,true);}
    function exportImage(){exportTile=null;error="";let b=doc.selectedBoard;return exporter.start(b,doc.layerList(b),120,120,null);}
    function select(id){return doc.selectLayer(id);}
    function visible(id,on){return doc.setLayerVisible(id,on);}
    function pencil(){if(layout.paneOneActiveButton!=="1:1")layout.togglePaneButton(1,1);return walk(work,"soulWorkspaceViewport").brushActive;}
    function focusCanvas(){walk(work,"soulWorkspaceViewport").forceActiveFocus();}
    function snapshot(){return JSON.stringify(doc.exportSnapshot(doc.selectedId));}
    function reopen(v){return doc.openArchived(JSON.parse(v),{});}
    function folderFixture(){
        // Canonical interleaved grouping [a,b,c], f ranks at a. The top root b
        // must cover c even when hidden/empty a is no longer sampled.
        const b=doc.selectedBoard; if(!doc.selectLayer("layer-1")||!doc.createFolderForSelectedLayer())return false;
        const folder=doc.selectedLayer(doc.selectedBoard).folderId;
        if(!doc.selectLayer("layer-2")||!doc.addLayer()||!fill(rect(20,20,60,15),"#00ff00")||!doc.moveLayerToFolder("layer-3",folder)||!doc.setLayerVisible("layer-1",false))return false;
        return doc.selectedBoard.layers.map(l=>l.id).join(",")==="layer-1,layer-2,layer-3";
    }
    function fillNew(){return fill(rect(20,20,60,15),"#ffff00");}
    function selectFolder(id){return doc.selectFolder(id);}
    function clip(){return doc.toggleLayerClip();}
    function resolvedClip(id){return doc.layerClipResolved(doc.selectedBoard,doc.layerList(doc.selectedBoard).find(l=>l.id===id))??"";}
    function lockSelection(){return doc.maskReceipt({ok:true,runs:rect(20,20,10,10)},"replace",[]);}
    function transformReason(){return doc.clipboardCaptureFailure("transform");}
    function whiteInk(){return layout.colorDraft.sampleRgba(255,255,255,255);}
    function maskEditing(){return doc.maskEditing;}
    function applyMask(){return doc.selectLayer("layer-2")&&doc.toggleLayerMask()&&doc.beginStroke(40,25,"#000000",12,100,"pen")&&doc.commitStroke()&&doc.toggleLayerMask();}
}
