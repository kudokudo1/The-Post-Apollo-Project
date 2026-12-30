import QtQuick
import QtQuick.Window
import "../../widgets" as W
import "../../components" as Shared
Window {
    visible:true;width:500;height:450;color:"#21212a"
    W.CreationStationInteractionPane {id:pane;x:10;y:10;width:440;height:400}
    Shared.ActionButton {objectName:"unrelated";x:460;y:5;width:33;height:30;label:"B"}
}
