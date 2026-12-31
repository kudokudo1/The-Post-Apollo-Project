import QtQuick
import "../components"
import "CreationStationPickerIcons.js" as PickerIcons

// One canonical solar star, inline with the actual pane controls. The
// encompassing cell is the real placement grip, not a selectable heading.
Item {
    id:grip
    required property int paneId
    property string documentSelectionRole:"exclude"
    Accessible.name:"Move Pane "+paneId
    readonly property real requestedWidth:12
    // Exact upright flame ink of the real compact Inferno's Soul artwork
    // (soul-kudo-compact.svg). Geometry and its native placement grip stay
    // independent of the paint. No duplicate sampled foreground or timer.
    ArtworkHashGlow {
        objectName:"soulPanePlacementFlameHalo"
        anchors.fill:face;z:-1;safeSource:face
        requestedVisible:grip.visible&&face.available&&GraphicsInfo.api!==GraphicsInfo.Software
        stateOpacity:.75
    }
    Canvas {
        id:face
        objectName:"soulPanePlacementStar"
        anchors.centerIn:parent
        width:Math.max(0,Math.min(11,parent.width-1))
        height:Math.max(0,Math.min(11,parent.height-1))
        onWidthChanged:requestPaint();onHeightChanged:requestPaint()
        onAvailableChanged:if(available)requestPaint()
        onPaint:{
            const c=getContext("2d");c.reset();c.clearRect(0,0,width,height)
            const r=Math.min(width,height)/2
            if(r<=0)return;
            const ink=c.createLinearGradient(0,height,0,0);
            ink.addColorStop(0,Colors.yellow);ink.addColorStop(.45,Colors.orange);ink.addColorStop(1,Colors.magenta);
            PickerIcons.traceSolarStar(c,width/2,height/2,r);c.fillStyle=ink;c.fill();
        }
    }
}
