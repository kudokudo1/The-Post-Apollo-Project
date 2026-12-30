import QtQuick
import QtQuick.Window
import "../../widgets" as Soul
Window{
    id:window
    width:420;height:720;visible:true;color:"#14101f"
    property int dialogWidth:360
    Soul.SoulArtboardDraft{id:doc}
    Soul.SoulCanvasNewDialog{id:dialog;x:5;y:5;width:window.dialogWidth;height:window.height-10;doc:doc;canvas:null}
}
