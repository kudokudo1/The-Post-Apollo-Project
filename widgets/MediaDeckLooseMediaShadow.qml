import QtQuick
import "../components"
import "MediaDeckElevationLighting.js" as Lighting

// Three inexpensive rounded edge bands, with no blur texture or pointer item.
// Leave the shell interior empty so real holes and transparent media stay open.
Item {
    id: cast
    property bool round: true
    property real elevation: 0
    readonly property var light: Lighting.profile(elevation,0,false)
    readonly property real silhouetteRadius: round ? Math.min(width,height)/2 : Math.min(width,height)*6/132.5
    enabled: false

    component Band: Rectangle {
        required property real spread
        required property real lightX
        required property real lightY
        required property real density
        x: lightX-spread
        y: lightY-spread
        width: cast.width+2*spread
        height: cast.height+2*spread
        radius: cast.silhouetteRadius+spread
        border.width: Math.ceil(spread+1)
        border.color: Qt.alpha(Colors.dark,cast.light.alpha*density)
        color: "transparent"
        antialiasing: true
    }
    Band { spread: cast.light.spread; lightX: cast.light.dx; lightY: cast.light.dy; density: .17 }
    Band { spread: cast.light.spread*.63; lightX: cast.light.dx*.57; lightY: cast.light.dy*.67; density: .26 }
    Band { spread: cast.light.spread*.34; lightX: 0; lightY: cast.light.dy*.42; density: .52 }
}
