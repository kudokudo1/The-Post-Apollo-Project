import QtQuick
import QtQuick.Window
import "../../widgets" as W
Window {
    id:root;readonly property string boardId:doc.selectedId;width:1120;height:790;visible:true;color:"#14101f"
    W.SoulArtboardDraft{id:doc}
    W.SoulLayoutDraft{id:layout}
    W.SoulWorkspace{id:work;anchors.fill:parent;draft:layout;artboardDraft:doc;canvasArchive:null;editorOpen:false;artboardOpen:false;helpOpen:false}
    // Same private native renderer as the raw edit sampler: style deliberately excluded.
    W.SoulArtboardLayerContent{id:raw;objectPrefix:"styleRaw";x:-130;y:-130;width:120;height:120;board:doc.selectedBoard;layers:doc.layerList(board);zoom:1;isolatedLayer:true}
    W.SoulArtboardLayerContent{id:mini;objectPrefix:"styleMini";x:-130;y:0;width:60;height:60;board:doc.selectedBoard;layers:doc.layerList(board);zoom:.5}
    W.SoulCanvasExportCapture{id:exporter;onTileReady:tile=>root.exported=tile;onRefused:r=>root.error=r}
    property var exported:null
    property string error:""
    readonly property var liveLayer:doc.selectedLayer(doc.selectedBoard)
    readonly property var history:doc.historyTimeline()
    function exportTile(){exported=null;error="";return exporter.start(doc.selectedBoard,doc.layerList(doc.selectedBoard),120,120);}
    function prep(){layout.setExtent("right-inner",240);layout.setPaneExtent(6,600);doc.setGuideOpacity(0);return doc.beginStroke(20,25,"#ff0000",20,50,"pencil")&&doc.appendStroke(40,25)&&doc.commitStroke();}
    function lock(on){return doc.setLayerLocked("layer-1",on);}
    function setStyle(value){return doc.setLayerStyle(doc.selectedId,liveLayer.id,liveLayer.layerStyle??null,value);}
    function partialMergePlan(){return doc.mergePlan("below");}
    function staleStyle(){return doc.setLayerStyle(doc.selectedId,liveLayer.id,null,doc.layerStyleDefaults());}
    function chooseOther(){return doc.addVectorLayer();}
    function paintTarget(){return doc.selectLayer("layer-2")&&doc.beginStroke(60,75,"#0000ff",20,100,"pen")&&doc.appendStroke(82,75)&&doc.commitStroke();}
    function snapshot(){return JSON.stringify(doc.exportSnapshot(doc.selectedId));}
    function reopen(entry){return doc.openArchived(JSON.parse(entry),{});}
    readonly property var allLayers:doc.layerList(doc.selectedBoard)
    function rejectPasteLocked(){return !doc.pasteLayerStyle("layer-1");}
    function selectFirst(){return doc.selectLayer("layer-1");}
}
