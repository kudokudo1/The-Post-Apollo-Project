import QtQuick
import "../components"

// Shared FX event navigation only. The selected event is owned by the
// workshop's session; no compositor, geometry or applied-effect authority.
Item {
    id: pane
    objectName:"creationStationEffectEvents"
    required property var events
    required property string selectedEventId
    signal eventRequested(string eventId)
    implicitHeight:22

    Flickable {
        id: rail
        objectName:"creationStationEffectEventRail"
        anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right
        height:Math.min(22,pane.height)
        contentWidth:Math.max(width,pane.events.length*58+eventRow.spacing*(pane.events.length-1))
        contentHeight:height
        boundsBehavior:Flickable.StopAtBounds
        flickableDirection:Flickable.HorizontalFlick
        interactive:contentWidth>width
        clip:interactive
        Row {
            id:eventRow
            width:rail.contentWidth;height:rail.height;spacing:4
            Repeater {
                model:pane.events
                ModeButton {
                    required property var modelData
                    objectName:"creationStationEffectEvent_"+modelData.id
                    width:(eventRow.width-eventRow.spacing*(pane.events.length-1))/pane.events.length
                    height:eventRow.height
                    textOnly:true;bordered:false
                    labelText:modelData.label;labelFontSize:9
                    selected:pane.selectedEventId===modelData.id
                    activeFocusOnTab:visible&&enabled
                    keyboardActive:activeFocus;keyboardSelected:activeFocus
                    Accessible.name:modelData.label+" effect event"
                    onActiveFocusChanged:if(activeFocus) {
                        if(x<rail.contentX) rail.contentX=x;
                        else if(x+width>rail.contentX+rail.width) rail.contentX=x+width-rail.width;
                    }
                    Keys.onReturnPressed:pane.eventRequested(modelData.id)
                    Keys.onSpacePressed:pane.eventRequested(modelData.id)
                    onTriggered:pane.eventRequested(modelData.id)
                }
            }
        }
    }
}
