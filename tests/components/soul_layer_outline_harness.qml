import QtQuick
import QtQuick.Window
import "../../widgets" as W
Window{
    id:root;width:1120;height:790;visible:true;color:"#14101f"
    W.SoulArtboardDraft{id:doc}
    W.SoulLayoutDraft{id:layout}
    W.SoulWorkspace{id:work;anchors.fill:parent;draft:layout;artboardDraft:doc;canvasArchive:null;editorOpen:false;artboardOpen:false;helpOpen:false}
    W.SoulArtboardLayerContent{id:full;objectPrefix:"outlineFull";x:-1100;y:-100;width:1030;height:64;board:doc.selectedBoard;layers:doc.layerList(board);zoom:1}
    W.SoulArtboardLayerContent{id:pan;objectPrefix:"outlinePan";x:-100;y:-100;width:40;height:40;board:doc.selectedBoard;layers:doc.layerList(board);zoom:1;offsetX:492;offsetY:0}
    W.SoulArtboardLayerContent{id:zoomed;objectPrefix:"outlineZoom";x:-150;y:-100;width:80;height:80;board:doc.selectedBoard;layers:doc.layerList(board);zoom:2;offsetX:984;offsetY:0}
    W.SoulArtboardLayerContent{id:raw;objectPrefix:"outlineRaw";x:-1100;y:0;width:1030;height:64;board:doc.selectedBoard;layers:doc.layerList(board);zoom:1;isolatedLayer:true}
    W.SoulCanvasExportCapture{id:exporter;onTileReady:t=>root.exported=root.exported.concat([t]);onCompleted:root.done=true;onRefused:r=>root.error=r}
    property var exported:[]
    property bool done:false
    property string error:""
    readonly property var liveLayer:doc.selectedLayer(doc.selectedBoard)
    readonly property bool sampleReady:full.sampleReady&&pan.sampleReady&&zoomed.sampleReady&&raw.sampleReady
    function exportTiles(){exported=[];done=false;error="";return exporter.start(doc.selectedBoard,doc.layerList(doc.selectedBoard),1030,64);}
    function mark(x,y,x2){return doc.beginStroke(x,y,"#ff0000",12,100,"pen")&&doc.appendStroke(x2,y)&&doc.commitStroke();}
    readonly property bool rasterBusy:!!doc.pendingRaster
    function prepRaster(){return doc.spawnCanvas(540,200,1030,64,{dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:null},"Raster seam")&&doc.setGuideOpacity(0)&&doc.addRasterLayer()&&mark(500,20,522);}
    function prep(){layout.setExtent("right-inner",240);layout.setPaneExtent(6,600);return doc.spawnCanvas(540,80,1030,64,{dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:null},"Seam")&&doc.setGuideOpacity(0)&&mark(500,20,522)&&mark(1018,20,1029);}
}
