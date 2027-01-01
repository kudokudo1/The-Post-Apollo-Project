import QtQuick
import "../../components"
import "../ApolloSongGearCatalog.js" as Gear

// Hub is only a catalog view. It emits an intent and never creates or seats
// a cable, device, registry, or second workspace.
Rectangle {
    id: drawer
    property bool available: false
    property string notice: ""
    signal gearRequested(string type)
    readonly property real preferredHeight: labels.height + gearFlow.height + 21
    color: Colors.black
    border.color: Colors.cyan
    border.width: 1
    clip: true

    Flickable {
        id: catalogScroll
        objectName: "apolloHubGearCatalogScroll"
        anchors.fill: parent
        anchors.margins: 8
        contentWidth: width
        contentHeight: drawer.preferredHeight - 16
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        Column {
            id: labels
            width: Math.max(0,catalogScroll.width-catalogRail.reservedExtent)
            spacing: 4
            GohuText {
                text: "APOLLOSONG // LOOSE GEAR"
                color: Colors.cyan
                font.pixelSize: 12
            }
            GohuText {
                width: parent.width
                text: drawer.notice || "Take gear out of the drawer. Connections are made separately."
                color: drawer.notice ? Colors.orange : Colors.white
                font.pixelSize: 11
                wrapMode: Text.WordWrap
            }
        }
        Flow {
            id: gearFlow
            y: labels.height + 5
            width: Math.max(0,catalogScroll.width-catalogRail.reservedExtent)
            spacing: 5
            readonly property int columns: Math.max(1,Math.floor((width+spacing)/(112+spacing)))
            readonly property real keyWidth: Math.floor((width-(columns-1)*spacing)/columns)
            Repeater {
                model: Gear.entries
                ActionButton {
                    trackLabelGlowLocally: true
                    required property var modelData
                    objectName: "apolloHubGear-" + modelData.type
                    width: gearFlow.keyWidth
                    height: 30
                    label: modelData.label
                    available: drawer.available
                    Accessible.name: "Take loose " + modelData.label
                    onLeftClicked: drawer.gearRequested(modelData.type)
                }
            }
        }
    }
    NeonScrollBar {
        id: catalogRail
        objectName: "apolloHubGearCatalogRail"
        flickable: catalogScroll
        geometryMode: "viewport"
    }
}
