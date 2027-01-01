import QtQuick
import QtQuick.Window
import "../../widgets" as W
Window{
    id:root;width:1400;height:900;visible:true;color:"#14101f"
    W.SoulArtboardDraft{id:doc}
    W.SoulLayoutDraft{id:layout}
    W.SoulWorkspace{id:work;anchors.fill:parent;draft:layout;artboardDraft:doc;canvasArchive:null;editorOpen:false;artboardOpen:false;helpOpen:false
        TextInput{objectName:"deleteTextInput";x:400;y:35;width:110;height:24;z:100;color:"white";text:"abc"}
    }
    W.SoulCanvasExportCapture{id:exporter;onTileReady:tile=>root.exportTile=tile;onRefused:reason=>root.error=reason}
    property var exportTile:null
    property string error:""
    function walk(i,n){if(i.objectName===n)return i;for(const c of i.children){const v=walk(c,n);if(v)return v;}return null;}
    function state(){const b=doc.selectedBoard;return JSON.stringify({layers:doc.layerList(b),selected:b.selectedLayerId,folder:b.selectedFolderId,folders:doc.folders(b),region:doc.activeRegion,clipboard:doc.selectionClipboard,notice:doc.notice});}
    function prep(){
        layout.setExtent("right-inner",240);layout.setPaneExtent(6,600);
        const meta={dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:null};
        if(!doc.spawnCanvas(480,360,120,120,meta,"Clear pixels"))return false;
        walk(work,"soulWorkspaceViewport").centerSelected();
        const rect=(x,y,w,h)=>Array.from({length:h},(_,i)=>({x:x,y:y+i,w:w}));
        return doc.commitRegion(rect(10,10,90,90),{kind:"solid",color:"#ff0000",opacity:100})&&doc.addLayer()&&doc.commitRegion(rect(25,25,65,65),{kind:"solid",color:"#0000ff",opacity:100});
    }
    property string folderId:""
    function prepFolder(){
        if(!doc.createFolderForSelectedLayer())return false;folderId=doc.selectedLayer(doc.selectedBoard).folderId;
        if(!doc.setFolderOpacity(folderId,50)||!doc.addLayer())return false;
        const rect=(x,y,w,h)=>Array.from({length:h},(_,i)=>({x:x,y:y+i,w:w}));
        if(!doc.commitRegion(rect(50,50,30,30),{kind:"solid",color:"#00ff00",opacity:100})||!doc.addAdjustmentLayer())return false;
        const b=doc.selectedBoard,l=doc.selectedLayer(b);
        return doc.setAdjustment(b.id,l.id,l.adjustment,Object.assign({},l.adjustment,{brightness:20}))&&doc.selectFolder(folderId);
    }
    function exportCopy(){exportTile=null;error="";let b=doc.selectedBoard,l=doc.selectedLayer(b);return exporter.start(b,[l],120,120,null);}
    function hideChild(on){return doc.setLayerVisible("layer-3",!on);}
    function chooseFolder(){return doc.chooseFolderRow(folderId);}
    function groupMode(v){return doc.setFolderBlend(folderId,v);}
    function plan(mode){return JSON.stringify(doc.mergePlan(mode));}
    function selectPart(){return doc.beginLasso(30,30,false,"replace")&&doc.appendLasso(60,30)&&doc.appendLasso(60,70)&&doc.appendLasso(30,70)&&doc.finishLasso();}
    function deselect(){return doc.clearRegion();}
    function lock(on){return doc.setLayerLocked("layer-2",on);}
    function positionLock(on){return doc.setLayerPositionLocked("layer-2",on);}
    function setMetadata(){return doc.renameLayer("layer-2","Blue ink")&&doc.setLayerTag("layer-2","blue")&&doc.setLayerOpacity("layer-2",75);}
    function exportImage(){exportTile=null;error="";let b=doc.selectedBoard;return exporter.start(b,doc.layerList(b),120,120,null);}
    function snapshot(){return JSON.stringify(doc.exportSnapshot(doc.selectedId));}
    function reopen(v){return doc.openArchived(JSON.parse(v),{});}
}
