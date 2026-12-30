import QtQuick
import Quickshell
import Quickshell.Wayland
import "components"
ShellRoot{
    PanelWindow{id:top;screen:Quickshell.screens[0];anchors{top:true;left:true;right:true};implicitHeight:18;color:"#24142b"}
    PanelWindow{id:bottom;screen:Quickshell.screens[0];anchors{bottom:true;left:true;right:true};implicitHeight:18;color:"#24142b"}
    StartupReadinessWitness{topPanel:top;bottomPanel:bottom;targetOutput:Quickshell.screens[0]}
    // The wrapper does not stop the child; retire this disposable fixture only.
    Timer{interval:6000;running:true;onTriggered:Qt.quit()}
}
