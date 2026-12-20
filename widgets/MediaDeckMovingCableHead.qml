import QtQuick
import "MediaDeckJackDimensions.js" as JackDimensions

// The cable's rubber head, strain relief and contact pin share one transform.
Item {
    id: art
    required property point tip
    required property real angle
    required property real barrelScale
    property bool tipVisible: false
    property bool hovered: false
    property bool held: false
    width: JackDimensions.barrelSpan
    height: JackDimensions.barrelLength
    x: tip.x - width / 2
    y: tip.y
    transform: [
        Scale { origin.x: art.width / 2; origin.y: 0; xScale: art.barrelScale; yScale: xScale },
        Rotation { origin.x: art.width / 2; origin.y: 0; angle: art.angle }
    ]
    MediaDeckJackBarrel { anchors.fill: parent }
    MediaDeckJackContactPin {
        anchors.horizontalCenter: parent.horizontalCenter
        // The SVG starts below its six-unit clear seating margin.
        // Weld into the painted rubber rather than stopping at the datum.
        shoulderY: JackDimensions.barrelPaintedShoulder
        visible: art.tipVisible
    }
    MediaDeckJackAccent {
        z: 2
        anchors.fill: parent
        visible: art.hovered || art.held
        pressedPaint: art.held
    }
}
