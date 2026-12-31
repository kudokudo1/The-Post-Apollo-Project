import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow{
    id:root
    required property var owner
    property bool requested:false
    readonly property var target:Quickshell.screens.find(s=>s.name===owner.selectedOutputName)??null
    property string receipt:""
    function open(){
        if(!owner.canCalibrate||!target)return false;
        receipt=JSON.stringify([owner.selectedDevice,owner.selectedOutput]);
        requested=true;return true;
    }
    function close(){requested=false;}
    screen:target
    visible:requested&&!!target
    anchors{left:true;right:true;top:true;bottom:true}
    WlrLayershell.layer:WlrLayer.Overlay
    WlrLayershell.keyboardFocus:visible?WlrKeyboardFocus.Exclusive:WlrKeyboardFocus.None
    exclusiveZone:0
    color:"transparent"
    onTargetChanged:if(requested)close()
    Connections{
        target:root.owner
        function onSelectedDeviceChanged(){if(root.requested&&root.receipt!==JSON.stringify([root.owner.selectedDevice,root.owner.selectedOutput]))root.close();}
        function onSelectedOutputChanged(){if(root.requested&&root.receipt!==JSON.stringify([root.owner.selectedDevice,root.owner.selectedOutput]))root.close();}
    }
    Loader{
        anchors.fill:parent;active:root.visible
        sourceComponent:TabletCalibrationSurface{
            baselineMatrix:root.owner.selectedDevice?.matrix??[];targetOutput:root.owner.selectedOutputName
            onAcceptRequested:matrix=>{root.owner.recordCalibration(matrix);root.close();}
            onCancelRequested:root.close()
        }
    }
}
