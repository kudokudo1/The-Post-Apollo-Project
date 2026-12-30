import QtQuick
import QtQuick.Window
import "../../widgets" as Soul
Window{
    id:window
    width:620;height:420;visible:true;color:"#14101f"
    readonly property var history:ink.colorHistory
    readonly property string selectedHex:ink.selectedHex
    readonly property int selectedAlpha:ink.selectedAlpha
    readonly property string activeSlot:ink.activeSlot
    readonly property string frontSlot:ink.frontSlot
    function choose(hex){return ink.selectHex(hex)}
    function sample(r,g,b,a){return ink.sampleRgba(r,g,b,a)}
    function selectSlot(slot){return ink.selectSlot(slot)}
    function beginGesture(){ink.beginEditGesture()}
    function dragInk(h,s,v){return ink.editHsv(h,s,v)}
    function finishGesture(){ink.endEditGesture()}
    Soul.SoulColorDraft{id:ink}
    Soul.SoulPaneThreeColorWheel{x:0;y:0;width:180;height:280;draft:ink}
    Soul.SoulPaneThreeColorSliders{x:185;y:0;width:230;height:370;draft:ink}
    Soul.SoulPaneFourColorHistory{x:420;y:0;width:100;height:180;draft:ink}
}
