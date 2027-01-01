import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "widgets"
import "widgets/notifications"
ShellRoot {
    id: witness
    NotificationsHubW { id: hub; screen: Quickshell.screens[0]; menuOpen: false }
    MediaDeckWidgetPatchBay {
        id: bay
        widgetId: "cpu-plus"
        sourceScreen: Quickshell.screens[0]
        hostVisible: true
        face: Qt.rect(1270,150,260,580)
        separateSpeaker: true
        usbCEnabled: true
        foregroundMenu: hub
    }
    function find(item,name) {
        if(!item) return null
        if(item.objectName===name) return item
        for(const child of item.children||[]) {const hit=find(child,name); if(hit)return hit}
        return null
    }
    IpcHandler {
        target: "notificationLayerFixture"
        function state(): string {
            const gear=witness.find(bay.contentItem,"cpu-plusPatchSpeakerGrip")
            return JSON.stringify({hubOpen:hub.menuOpen, hubMapped:hub.visible,
                hubLayer:hub.WlrLayershell.layer, bayLayer:bay.WlrLayershell.layer,
                top:WlrLayer.Top, overlay:WlrLayer.Overlay, gearShown:gear?.visible===true,
                onOutput:bay.foregroundMenuOnOutput, captured:bay.capturedHead!==null,
                x:gear?Math.round(gear.x+gear.width/2):0,y:gear?Math.round(gear.y+gear.height/2):0,
                hubX:hub.screen.width-hub.width-hub.margins.right, hubWidth:hub.width,
                gearW:gear?.width??0,gearH:gear?.height??0})
        }
        function open(value: bool): bool {hub.menuOpen=value;return hub.menuOpen}
        function late(value: bool): bool {bay.hostVisible=value;return bay.hostVisible}
    }
}
