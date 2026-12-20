import QtQuick
import "MediaDeckJackDimensions.js" as JackDimensions

// The cable's rubber head, strain relief and contact pin share one transform.
Item {
    id: art
    required property point tip
    required property real angle
    required property real barrelScale
    property bool tipVisible: false
    property real pinClipY: -7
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
    Item {
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.max(-7,art.pinClipY)
        width: 7
        height: Math.max(0,7-y)
        clip: true
        visible: art.tipVisible && height > 0
        MediaDeckJackContactPin { y: -7-parent.y }
    }
    MediaDeckJackAccent {
        z: 2
        anchors.fill: parent
        visible: art.hovered || art.held
        pressedPaint: art.held
    }
}
