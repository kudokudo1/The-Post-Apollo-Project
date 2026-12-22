import QtQuick
import "MediaDeckRcaGeometry.js" as Rca
import "MediaDeckCordGeometry.js" as CordGeometry
import "MediaDeckJackDimensions.js" as Jack

// A shared exterior-wall bank; right remains the default. Window/capture ownership stays with the host.
Item {
    id: bank
    required property string hostId
    required property string portRole
    required property var outputScreen
    required property bool exposed
    property bool leftMounted: false
    required property real wall
    required property real railTop
    required property point windowOrigin
    width: 8
    height: 3 * Rca.pitch
    x: wall
    y: railTop
    visible: exposed
    property int socketRevision: 0
    readonly property var patchPorts: {
        if (socketRevision < Rca.channels.length) return [];
        return Rca.channels.map((channel,index) => {
            const socket = sockets.itemAt(index);
            const mouth = CordGeometry.mountedSocketFrame(socket,socket?.contactCenter,
                (item,x,y) => CordGeometry.mountedPoint(item,bank.parent,x,y));
            const point = mouth ? Qt.point(windowOrigin.x + mouth.point.x,
                windowOrigin.y + mouth.point.y) : Qt.point(-1,-1);
            return {id:hostId + ":rca:" + channel.key, connector:Rca.fittingKind(channel.key),
                point, angle:mouth?.angle ?? 0, role:portRole, screen:outputScreen,
                visible:exposed && !!mouth && !!outputScreen && point.x >= 0 && point.y >= 0
                    && point.x < outputScreen.width && point.y < outputScreen.height};
        });
    }
    Repeater {
        id: sockets
        model: Rca.channels
        onItemAdded: bank.socketRevision++
        onItemRemoved: bank.socketRevision--
        delegate: MediaDeckRcaConnector {
            required property int index
            required property var modelData
            channel: modelData.key
            objectName: bank.hostId + "Rca-" + channel
            width: Jack.collarSpan * Jack.normalScale
            height: Jack.collarDepth * Jack.normalScale
            x: (bank.leftMounted ? 1-height/2 : height/2-1) - width/2
            y: (index + .5) * Rca.pitch - height/2
            rotation: bank.leftMounted ? 90 : -90
            Accessible.description: bank.portRole === "out" ? "RCA output, visual only" : "RCA input, visual only"
        }
    }
}
