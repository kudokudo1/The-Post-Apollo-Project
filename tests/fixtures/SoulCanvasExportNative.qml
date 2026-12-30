import QtQuick
import QtQuick.Window
import "../../widgets" as W
Window{
    id:root;width:64;height:64;visible:true
    property bool complete:false
    property string failure:""
    signal received(var record)
    W.SoulArtboardDraft{id:doc}
    W.SoulCanvasExportCapture{
        id:capture
        onTileReady:record=>root.received(record)
        onCompleted:root.complete=true
        onRefused:reason=>{root.failure=reason;root.complete=true;}
    }
    function start(w,h,withGuide){
        complete=false;failure="";
        const meta={dpi:300,colorExpression:"RGB",unit:"px",project:1,paperColor:"#ccbbaa"};
        if(!doc.spawnCanvas(0,0,w,h,meta,"Native export"))return false;
        if(!doc.beginStroke(480,510,"#ff0000",12,50,"pen")||!doc.appendStroke(560,510)||!doc.commitStroke())return false;
        doc.addLayer();
        if(!doc.beginStroke(20,20,"#00ff00",16,100,"pen")||!doc.appendStroke(30,30)||!doc.commitStroke())return false;
        doc.setLayerVisible(doc.selectedLayer(doc.selectedBoard).id,false);
        return capture.start(doc.selectedBoard,doc.layerList(doc.selectedBoard),w,h,withGuide?{seed:123,mode:{mode:"checker"},stars:[],coverage:60}:null);
    }
}
