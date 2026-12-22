import QtQuick
import "MediaDeckCordGeometry.js" as Cord

// USB-C art and local physical contact. The shared 34 × 8 SVG starts the
// dark connector opening at y=3. That edge faces the plug and is the
// insertion datum, independently of the outside silver shell.
Image {
    id: socket
    readonly property real mouthArtworkHeight: 8
    readonly property real mouthArtworkEntry: 3
    readonly property real mouthPaintHeight: paintedHeight > 0 ? paintedHeight : height
    readonly property real mouthEntry: (height-mouthPaintHeight)/2
        + mouthPaintHeight * mouthArtworkEntry / mouthArtworkHeight
    readonly property point contactCenter: Qt.point(width/2,mouthEntry)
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
