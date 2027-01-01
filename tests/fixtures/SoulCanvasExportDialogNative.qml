import QtQuick
import QtQuick.Window
import "../../widgets" as W
Window{
    id:root;width:430;height:474;visible:true
    property string requested:""
    property bool appMode:false
    W.SoulArtboardDraft{id:doc}
    QtObject{id:receipt;property bool busy:false;property bool canCancel:false;property string notice:""
        function start(format,mode,canvas){root.requested=format+":"+mode;return true;}
        function startApplication(mode,canvas){root.requested="app:"+mode;return true;}
    }
    W.SoulCanvasExportDialog{anchors.fill:parent;doc:doc;canvas:null;exporter:receipt;applicationHandoff:root.appMode}
}
