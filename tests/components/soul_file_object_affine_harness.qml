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
    readonly property string boardId:doc.selectedId
    function walk(i,n){if(i.objectName===n)return i;for(const c of i.children){const v=walk(c,n);if(v)return v;}return null;}
    function state(){const b=doc.selectedBoard;return JSON.stringify({layers:doc.layerList(b),selected:b.selectedLayerId,notice:doc.notice});}
    function point(x,y){const b=doc.selectedBoard,v=walk(work,"soulWorkspaceViewport"),p=v.screenAt(b.x+x,b.y+y);return v.mapToItem(root.contentItem,p.x,p.y);}
    function prep(receipt){layout.setExtent("right-inner",240);layout.setPaneExtent(6,600);
        const meta={dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:null};
        if(!doc.spawnCanvas(480,360,120,120,meta,"File Object affine"))return false;
        walk(work,"soulWorkspaceViewport").centerSelected();const data=JSON.parse(receipt);
        return doc.acceptFileObject(doc.fileObjectReceipt("new"),data.image,data.source);}
    function editor(){editorBytes=null;error="";let b=doc.selectedBoard;return sampler.start(1,b,doc.layerList(b),120,120,true);}
    function exportImage(){exportTile=null;error="";let b=doc.selectedBoard;return exporter.start(b,doc.layerList(b),120,120,null);}
    function focusCanvas(){walk(work,"soulWorkspaceViewport").forceActiveFocus();}
    function snapshot(){return JSON.stringify(doc.exportSnapshot(doc.selectedId));}
    function reopen(v){const d=JSON.parse(v);return doc.openArchived(d.entry,d.assetSources);}
    function positionLock(on){return doc.setLayerPositionLocked(doc.selectedLayer(doc.selectedBoard).id,on);}
    function rejectLocked(){const b=doc.selectedBoard,l=doc.selectedLayer(b),m=l.content[0];return !doc.setFileObjectGeometry(b.id,l.id,m,Object.assign({},m.object,{angle:0}));}
}
