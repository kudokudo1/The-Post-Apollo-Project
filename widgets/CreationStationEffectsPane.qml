import QtQuick
import "../components"

// FX navigation only. The caller owns selected category, and each category
// is a separate blank editor slot. No animation, sound, shader or theme action.
Item {
    id: pane
    objectName: "creationStationMagickEffectsSections"
    required property var modes
    required property string selectedModeId
    signal modeRequested(string modeId)
    required property var effectEvents
    required property string selectedEffectEventId
    signal effectEventRequested(string eventId)

    Flickable {
        id: rail
        objectName: "creationStationEffectModeRail"
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: Math.min(28, pane.height)
        contentWidth: Math.max(width, pane.modes.length*78 + row.spacing*(pane.modes.length-1))
        contentHeight: height
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.HorizontalFlick
        interactive: contentWidth > width
        clip: interactive
        Row {
            id: row
            width: rail.contentWidth
            height: rail.height
            spacing: 5
            Repeater {
                model: pane.modes
                ModeButton {
                    required property var modelData
                    objectName: "creationStationEffectMode_" + modelData.id
                    width: (row.width-row.spacing*(pane.modes.length-1))/pane.modes.length
                    height: rail.height
                    textOnly: true
                    labelText: modelData.label
                    labelFontSize: 10
                    bordered: false
                    selected: pane.selectedModeId === modelData.id
                    activeFocusOnTab: visible && enabled
                    keyboardActive: activeFocus
                    keyboardSelected: activeFocus
                    Accessible.name: modelData.label
                    onActiveFocusChanged: if (activeFocus) {
                        if (x < rail.contentX) rail.contentX = x;
                        else if (x + width > rail.contentX + rail.width)
                            rail.contentX = x + width - rail.width;
                    }
                    Keys.onReturnPressed: pane.modeRequested(modelData.id)
                    Keys.onSpacePressed: pane.modeRequested(modelData.id)
                    onTriggered: pane.modeRequested(modelData.id)
                }
            }
        }
    }
    CreationStationEffectEventsRail {
        id:eventRail
        anchors.bottom:parent.bottom;anchors.left:parent.left;anchors.right:parent.right
        height:Math.min(22,Math.max(0,pane.height-rail.height-12))
        events:pane.effectEvents
        selectedEventId:pane.selectedEffectEventId
        onEventRequested:eventId=>pane.effectEventRequested(eventId)
    }
    Item {
        objectName: "creationStationEffectSection_" + pane.selectedModeId
        anchors.top: rail.bottom
        anchors.topMargin: Math.min(8,Math.max(0,pane.height-rail.height-eventRail.height))
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: eventRail.top
        anchors.bottomMargin:Math.min(4,Math.max(0,pane.height-rail.height-eventRail.height-anchors.topMargin))
        // The pair identifies a future local editor. It does not instantiate
        // an effect, open/close/move a window, or modify current geometry.
        Item {
            objectName: "creationStationEffectContent_" + pane.selectedModeId
            anchors.fill: parent
            readonly property string modeId: pane.selectedModeId
            readonly property string eventId:pane.selectedEffectEventId
        }
    }
}
