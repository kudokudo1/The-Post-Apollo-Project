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
    Canvas {
        objectName:"soulPanePlacementStar"
        anchors.centerIn:parent
        width:Math.max(0,Math.min(11,parent.width-1))
        height:Math.max(0,Math.min(11,parent.height-1))
        onWidthChanged:requestPaint();onHeightChanged:requestPaint()
        onPaint:{
            const c=getContext("2d");c.reset();c.clearRect(0,0,width,height)
            const r=Math.min(width,height)/2
            if(r>0)PickerIcons.fillSolarStar(c,width/2,height/2,r,Colors.magenta)
        }
    }
}
