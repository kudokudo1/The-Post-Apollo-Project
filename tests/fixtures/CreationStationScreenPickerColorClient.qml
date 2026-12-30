import QtQuick
import Quickshell
import Quickshell.Wayland

ShellRoot {
    PanelWindow {
        screen:Quickshell.screens[0]
        anchors {top:true;left:true}
        implicitWidth:260;implicitHeight:220
        exclusiveZone:0
        WlrLayershell.layer:WlrLayer.Top
        color:"#1357A9"
    }
}
