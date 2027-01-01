import QtQuick
import QtQuick.Window
import "../../widgets" as W
Window{
    id:root;width:430;height:480;visible:true
    property string mode:"pages"
    property string requested:""
    property var requestedIds:[]
    W.SoulArtboardDraft{id:doc;Component.onCompleted:{spawnCanvas(0,0,64,64,{dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:null},"Second");spawnCanvas(0,0,80,48,{dpi:300,colorExpression:"RGB",unit:"px",project:1,paperColor:null},"Third")}}
    QtObject{id:exporter;property bool busy:false;property bool canCancel:false;property string notice:""
        function startScopeApplication(){root.requested="layer";return true;}
        function startPagesApplication(ids){root.requested="pages";root.requestedIds=ids;return true;}
    }
    W.SoulCanvasScopedExportDialog{anchors.fill:parent;doc:doc;exporter:exporter;mode:root.mode}
}
