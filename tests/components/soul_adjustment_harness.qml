import QtQuick
import QtQuick.Window
import "../../widgets" as W
Window {
    id:root;readonly property string boardId:doc.selectedId;width:1120;height:790;visible:true;color:"#14101f"
    W.SoulArtboardDraft{id:doc}
    W.SoulLayoutDraft{id:layout}
    W.SoulWorkspace{id:work;anchors.fill:parent;draft:layout;artboardDraft:doc;canvasArchive:null;editorOpen:false;artboardOpen:false;helpOpen:false}
    // Same private native renderer as the raw edit sampler: style deliberately excluded.
    W.SoulArtboardLayerContent{id:raw;objectPrefix:"styleRaw";x:-130;y:-130;width:120;height:120;board:doc.selectedBoard;layers:doc.layerList(board).slice(0,1);zoom:1;isolatedLayer:true}
    W.SoulArtboardLayerContent{id:mini;objectPrefix:"styleMini";x:-130;y:0;width:60;height:60;board:doc.selectedBoard;layers:doc.layerList(board);zoom:.5}
    W.SoulCanvasExportCapture{id:exporter;onTileReady:tile=>root.exported=tile;onRefused:r=>root.error=r}
    property var exported:null
    property string error:""
    readonly property var allLayers:doc.layerList(doc.selectedBoard)
    readonly property var liveLayer:doc.selectedLayer(doc.selectedBoard)
    readonly property var history:doc.historyTimeline()
    function exportTile(){exported=null;error="";return exporter.start(doc.selectedBoard,doc.layerList(doc.selectedBoard),120,120);}
    function prep(){layout.setExtent("right-inner",240);layout.setPaneExtent(6,600);doc.setGuideOpacity(0);return doc.beginStroke(20,25,"#ff0000",20,50,"pencil")&&doc.appendStroke(40,25)&&doc.commitStroke();}
    function layerOpacity(amount){return doc.setLayerOpacity(liveLayer.id,amount);}
    function layerVisibility(on){return doc.setLayerVisible(liveLayer.id,on);}
    function undo(){return doc.undoEdit();}
    function redo(){return doc.redoEdit();}
    function rejectPaint(){return !doc.beginStroke(20,20,"#ff0000",5,100,"pencil");}
    function maskStroke(color,opacity,x){return doc.beginStroke(x,25,color,7,opacity,"pencil")&&doc.appendStroke(x+2,25)&&doc.commitStroke();}
    function toggleMask(){return doc.toggleLayerMask();}
    function maskEnabled(on){return doc.setLayerMaskEnabled(liveLayer.id,on);}
    function addUpper(){return doc.addVectorLayer()&&doc.beginStroke(70,60,"#0000ff",18,100,"pencil")&&doc.appendStroke(85,60)&&doc.commitStroke();}
    function groupAdjustment(){if(!doc.selectLayer("layer-2")||!doc.createFolderForSelectedLayer())return false;return true;}
    function moveSourceIntoGroup(){const group=doc.layerList(doc.selectedBoard).find(l=>l.id==="layer-2").folderId;return doc.moveLayerAt("layer-1",group,"layer-2",false);}
    function lockAdjustment(on){return doc.setLayerLocked("layer-2",on);}
    function rejectLocked(){const b=doc.selectedBoard,l=doc.selectedLayer(b);return !doc.setAdjustment(b.id,l.id,l.adjustment,Object.assign({},l.adjustment,{brightness:35}));}
    function selectAdjustment(){return doc.selectLayer("layer-2");}
    function lock(on){return doc.setLayerLocked("layer-1",on);}
    function setStyle(value){return doc.setLayerStyle(doc.selectedId,liveLayer.id,liveLayer.layerStyle??null,value);}
    function partialMergePlan(){return doc.mergePlan("below");}
    function staleStyle(){return doc.setLayerStyle(doc.selectedId,liveLayer.id,null,doc.layerStyleDefaults());}
    function chooseOther(){return doc.addVectorLayer();}
    function prepareClipped(){
        const meta={dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:null};
        if(!doc.spawnCanvas(480,360,120,120,meta,"Clipped correction"))return false;
        const rect=(x,y,w,h)=>Array.from({length:h},(_,i)=>({x:x,y:y+i,w:w}));
        if(!doc.commitRegion(rect(10,10,80,80),{kind:"solid",color:"#ff0000",opacity:100})||!doc.addLayer()||
            !doc.commitRegion(rect(30,30,30,20),{kind:"solid",color:"#0000ff",opacity:100})||
            !doc.commitRegion(rect(30,50,30,20),{kind:"solid",color:"#0000ff",opacity:50})||
            !doc.addAdjustmentLayer())return false;
        const l=doc.selectedLayer(doc.selectedBoard);
        return doc.setAdjustment(doc.selectedId,l.id,l.adjustment,Object.assign({},l.adjustment,{hue:-120}));
    }
    function sourceVisible(on){return doc.setLayerVisible("layer-2",on);}
    function snapshot(){return JSON.stringify(doc.exportSnapshot(doc.selectedId));}
    function reopen(entry){return doc.openArchived(JSON.parse(entry),{});}
    function selectFirst(){return doc.selectLayer("layer-1");}
}
