import QtQuick
import "MediaDeckRcaGeometry.js" as Rca

// Positions only the three new RCA sockets after the actual, separately-owned
// 3.5 mm jack. The host supplies its edge geometry; no picks, claims, routing,
// or chassis overlap are inferred from painted shapes.
Item {
    id: bank
    required property real analogRight
    required property real nextHardwareLeft
    required property real chassisWidth
    readonly property var placement: Rca.bankPlacement(analogRight,nextHardwareLeft,chassisWidth)
    readonly property real paintedRight: placement?.right ?? 0
    x: placement?.left ?? 0
    visible: !!placement
    implicitWidth: Rca.bankWidth
    implicitHeight: 8

    Repeater {
        model: Rca.channels
        delegate: MediaDeckRcaConnector {
            required property var modelData
            required property int index
            channel: modelData.key
            x: index * Rca.pitch
            objectName: "mediaDeckTrayRca-" + channel
        }
    }
}
