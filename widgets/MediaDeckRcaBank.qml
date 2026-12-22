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
    required property real socketWidth
    required property real socketHeight
    property real exposedWidth: chassisWidth
    readonly property var placement: Rca.bankPlacement(analogRight,nextHardwareLeft,chassisWidth,socketWidth)
    readonly property real paintedRight: placement?.right ?? 0
    x: placement?.left ?? 0
    visible: !!placement
    implicitWidth: socketWidth + (Rca.channels.length - 1) * Rca.pitch
    implicitHeight: Math.max(8,socketHeight)

    readonly property var installedSockets: [rightSocket, videoSocket, leftSocket]
    function socketAt(index) { return installedSockets[index] ?? null; }

    component Socket: MediaDeckRcaConnector {
        width: bank.socketWidth
        height: bank.socketHeight
        objectName: "mediaDeckTrayRca-" + channel
        visible: bank.x + x + width <= bank.exposedWidth + .01
    }
    Socket { id: rightSocket; channel: "right"; x: 0 }
    Socket { id: videoSocket; channel: "video"; x: Rca.pitch }
    Socket { id: leftSocket; channel: "left"; x: 2 * Rca.pitch }
}
