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
    Item {
        objectName: "creationStationEffectSection_" + pane.selectedModeId
        anchors.top: rail.bottom
        anchors.topMargin: 8
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        Item {
            objectName: "creationStationEffectContent_" + pane.selectedModeId
            anchors.fill: parent
            readonly property string modeId: pane.selectedModeId
        }
    }
}
