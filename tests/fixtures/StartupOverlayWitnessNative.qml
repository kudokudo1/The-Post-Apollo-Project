import QtQuick
import Quickshell
import Quickshell.Wayland
import "components"
ShellRoot{
    id:fixture
    property bool dockVisible:false
    PanelWindow{id:top;screen:Quickshell.screens[0];anchors{top:true;left:true;right:true} implicitHeight:18;color:"#24142b"}
    PanelWindow{id:bottom;visible:fixture.dockVisible;screen:Quickshell.screens[0];anchors{bottom:true;left:true;right:true} implicitHeight:18;color:"#24142b"}
    StartupReadinessWitness{topPanel:top;bottomPanel:bottom;targetOutput:Quickshell.screens[0]}
    // A real delayed bottom surface exposes an intermediate measured bar.
    Timer{interval:1200;running:true;onTriggered:fixture.dockVisible=true}
    // The wrapper does not stop the child; retire this disposable fixture only.
    Timer{interval:6000;running:true;onTriggered:Qt.quit()}
}
