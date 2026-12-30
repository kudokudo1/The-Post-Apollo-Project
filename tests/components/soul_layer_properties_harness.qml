import QtQuick
import QtQuick.Window
import "../../widgets" as W
Window{
    id:root;width:1120;height:790;visible:true;color:"#14101f"
    W.SoulArtboardDraft{id:doc}
    W.SoulLayoutDraft{id:layout}
    W.SoulWorkspace{id:work;anchors.fill:parent;draft:layout;artboardDraft:doc;canvasArchive:null;editorOpen:false;artboardOpen:false;helpOpen:false}
    W.SoulArtworkSampler{id:editorSample;onCompleted:(token,rgba,w,h)=>root.editorBytes=rgba;onRefused:(token,reason)=>root.error=reason}
    W.SoulCanvasExportCapture{id:exporter;onTileReady:tile=>root.exportTile=tile;onRefused:reason=>root.error=reason}
    W.SoulTimelapseFrameCapture{id:video;onFrameReady:frame=>root.videoFrame=frame;onRefused:reason=>root.error=reason}
    property var editorBytes:null
    property var exportTile:null
    property var videoFrame:null
    property string error:""
    function rect(x,y,w,h){return Array.from({length:h},(_,i)=>({x:x,y:y+i,w:w}));}
    function state(){const b=doc.selectedBoard;return JSON.stringify({layers:doc.layerList(b),selected:b.selectedLayerId,selectedFolder:b.selectedFolderId??"",folders:doc.folders(b),mergeSelection:doc.mergeSelectionIds,notice:doc.notice,frameCount:doc.timelapseFrameCount(),history:doc.historyTimeline().rows});}
    function prep(){
        layout.setExtent("right-inner",250);layout.setPaneExtent(6,620);
        return doc.commitRegion(rect(10,10,20,20),{kind:"solid",color:"#ff0000",opacity:100})&&doc.addLayer()&&doc.commitRegion(rect(50,50,30,30),{kind:"solid",color:"#00ff00",opacity:100})&&doc.setTimelapseEnabled(true);
    }
    function editor(){editorBytes=null;error="";const b=doc.selectedBoard;return editorSample.start(1,b,doc.layerList(b),120,120,true);}
    function exportImage(guide){exportTile=null;error="";const b=doc.selectedBoard;return exporter.start(b,doc.layerList(b),120,120,guide?{seed:1,mode:{mode:"checker"},stars:[],coverage:100}:null);}
    function exportVideo(index){videoFrame=null;error="";const b=doc.selectedBoard,f=doc.timelapseFrame(index),ids=doc.layerList(b).filter(l=>l.draftLayer===true).map(l=>l.id);return video.start(f,{x:0,y:0,width:120,height:120},120,120,null,index,ids);}
    function mergeAllowed(){return doc.mergePlan("visible").ok;}
    function locked(on){return doc.setLayerLocked(doc.selectedBoard.selectedLayerId,on);}
    function clipDraftFixture(){const meta={dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:null};return doc.spawnCanvas(480,360,120,120,meta,"Clip draft")&&doc.commitRegion(rect(10,10,20,20),{kind:"solid",color:"#ff0000",opacity:100})&&doc.addLayer()&&doc.commitRegion(rect(50,50,30,30),{kind:"solid",color:"#00ff00",opacity:100});}
    function clippedTop(){return doc.addLayer()&&doc.commitRegion(rect(50,50,30,30),{kind:"solid",color:"#0000ff",opacity:100})&&doc.toggleLayerClip();}
    function addFolder(){return doc.createFolder();}
    function include(id){return doc.addLayerToSelection(id);}
    function addBinary(){return doc.addCoverageLayer(1);}
    function addCoverage(){return doc.addCoverageLayer(8);}
    function addHalftone(){return doc.addHalftoneLayer();}
    function addAdjustment(){return doc.addAdjustmentLayer();}
    function select(id){return doc.selectLayer(id);}
    function snapshot(){return JSON.stringify(doc.exportSnapshot(doc.selectedId));}
    function reopen(entry){return doc.openArchived(JSON.parse(entry),{});}
}
