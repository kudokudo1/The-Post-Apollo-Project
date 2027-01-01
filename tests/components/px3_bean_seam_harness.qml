import QtQuick
import QtQuick.Window
import "../../components" as C
import "../../widgets" as W
Window {
    id: lab
    width:440;height:200;visible:true;color:C.Colors.shelfPlastic.base
    property string lastTool:""
    property int invocations:0
    W.MediaDeckContextTrayNavigation {
        id: pad
        x:36;y:36;width:340;height:122
        material:C.Colors.shelfPlastic
        beamContextTools:true
        beamPrismAvailable:true
        beamTesseractAvailable:true
        onBeamToolRequested:kind=>{lab.lastTool=kind;lab.invocations++}
    }
}
