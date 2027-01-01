import QtQuick
import QtQuick.Window
import "../../components" as C
import "../../widgets" as W
Window{
    id:root;width:930;height:570;visible:true;color:"#14101f"
    property int saves:0
    property int typographySaves:0
    Row{
        spacing:8;x:5;y:25
        Repeater{
            // Actual caller footprints: P4 18², New Canvas 26×25,
            // Typography 40×25, Creation Station archive 46×32, default
            // 46×44, and constrained/fractional rail widths.
            model:[[18,18],[26,25],[40,25],[46,32],[46,44],[15,18],[21.5,17.5],[36.5,24.5],[23,42]]
            C.SaveButton{required property var modelData;required property int index;objectName:"save_"+index;width:modelData[0];height:modelData[1];onSaveRequested:root.saves++}
        }
    }
    C.SaveButton{objectName:"rectSaveAs";x:600;y:25;width:140;height:32;compactIconOnly:false;actionCaption:"Save As";onSaveRequested:root.saves++}
    W.SoulArtboardDraft{id:doc}
    W.SoulCanvasNewDialog{x:5;y:90;width:430;height:460;doc:doc;canvas:null}
    QtObject{
        id:session
        property string sourceName:"Test typography"
        property var sourceRef:null
        property string domain:"typography"
        property bool bound:false
        property var pending:null
        property var document:({family:"Test"})
        property bool dirty:true
        property string notice:""
    }
    QtObject{
        id:owner
        property bool busy:false
        property string notice:""
        property var snapshot:({userStatus:"empty",assets:{typography:[]},archiveReceipt:null})
        function save(request){root.typographySaves++;return true;}
    }
    W.CreationStationTypographyCatalog{x:470;y:90;width:360;height:300;session:session;owner:owner}
}
