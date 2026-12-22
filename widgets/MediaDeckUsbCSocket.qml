import QtQuick
import "MediaDeckCordGeometry.js" as Cord

// USB-C art and local physical contact. Existing artwork registrations retain
// their native insertion inset, but no host reconstructs point or direction.
Image {
    id: socket
    property real contactInset: .7
    readonly property point contactCenter: Qt.point(width/2,contactInset)
    readonly property point contactOutward: Qt.point(0,-1)
    function poseIn(item, outputOrigin) {
        const mouth = Cord.mountedSocketFrame(socket,contactCenter,
            (source,x,y) => Cord.mountedPoint(source,item,x,y));
        if (!mouth) return null;
        const a=mouth.angle * Math.PI / 180;
        const axis = Qt.point(-Math.sin(a),Math.cos(a));
        return {point:Qt.point(outputOrigin.x + mouth.point.x,outputOrigin.y + mouth.point.y),
            outward:Qt.point(Math.abs(axis.x) < .000001 ? 0 : axis.x,
                Math.abs(axis.y) < .000001 ? 0 : axis.y)};
    }
    source: Qt.resolvedUrl("../assets/icons/hifi-usbc-receptacle.svg")
}
