import QtQuick
import QtQuick.Shapes
import "../components"

Item {
    id: art
    property real scaleFactor: width / 27
    property bool pressed: false
    property bool hovered: false
    property bool contacting: false
    property bool showMetalNose: true
    property bool waistedGrip: false
    // Optional molded-material hue. Keep USB-C defaults, contacts and
    // pressed/hover meanings independent of the selected connector material.
    property color moldingInk: "transparent"
    function moldedTone(fallback, value) {
        return moldingInk.a > 0 ? Qt.rgba(moldingInk.r*value,moldingInk.g*value,moldingInk.b*value,1) : fallback;
    }
    property real shoulderOverride: -1
    property real freeFaceOverride: -1
    readonly property real shoulder: shoulderOverride >= 0 ? shoulderOverride : height * .33
    readonly property real freeFace: freeFaceOverride >= 0 ? freeFaceOverride : height * .855
    readonly property real face: contacting ? height : freeFace

    // The silver shell is behind the molded overgrip, never a patch on its face.
    Rectangle {
        objectName: "usbCMetalNose"
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        width: art.width * .64
        height: art.height * .183
        radius: Math.min(height / 2, 2.9 * art.scaleFactor)
        visible: art.showMetalNose && !art.contacting
        border.color: "#443B4A"
        gradient: Gradient {
            GradientStop { position: 0; color: "#77707E" }
            GradientStop { position: .40; color: "#E0D9E1" }
            GradientStop { position: .68; color: "#B4AEB8" }
            GradientStop { position: 1; color: "#65596C" }
        }
    }

    Item {
        id: relief
        objectName: "usbCRubberRelief"
        anchors.horizontalCenter: parent.horizontalCenter
        width: art.width * .49
        height: art.shoulder + 3 * art.scaleFactor
        // The twin rubber jacket exits a narrow molded mouth, then flares
        // into the longer USB strain relief. Match the analog exit footprint.
        readonly property real mouthWidth: Math.min(width, 8.7 * art.scaleFactor)
        Shape {
            anchors.fill: parent
            ShapePath {
                strokeColor: art.moldedTone("#16051F",.18)
                strokeWidth: .65 * art.scaleFactor
                fillGradient: LinearGradient {
                    x1: 0; x2: 0; y1: 0; y2: relief.height
                    GradientStop { position: 0; color: art.moldedTone("#16051F",.21) }
                    GradientStop { position: .42; color: art.moldedTone("#30153E",.43) }
                    GradientStop { position: 1; color: art.moldedTone("#472B56",.64) }
                }
                startX: (relief.width-relief.mouthWidth)/2
                startY: .65 * art.scaleFactor
                PathQuad { x: 0; y: relief.height*.65; controlX: 0; controlY: relief.height*.35 }
                PathLine { x: 0; y: relief.height }
                PathLine { x: relief.width; y: relief.height }
                PathLine { x: relief.width; y: relief.height*.65 }
                PathQuad {
                    x: (relief.width+relief.mouthWidth)/2; y: .65 * art.scaleFactor
                    controlX: relief.width; controlY: relief.height*.35
                }
                PathLine { x: (relief.width-relief.mouthWidth)/2; y: .65 * art.scaleFactor }
            }
        }
        Repeater {
            model: 4
            Item {
                required property int index
                anchors.horizontalCenter: parent.horizontalCenter
                width: relief.mouthWidth*.74 + (relief.width-relief.mouthWidth)*index*.17
                height: 1.5 * art.scaleFactor
                y: parent.height * (.18 + index * .16)
                Rectangle { width: parent.width; height: parent.height * .58; color: art.moldedTone("#16051F",.18); radius: height / 2 }
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: parent.height * .42; color: art.moldedTone("#6B5474",.88); opacity: .58; radius: height / 2 }
            }
        }
    }
    Rectangle {
        objectName: "usbCRubberGrip"
        visible: !art.waistedGrip
        y: art.shoulder
        width: art.width
        height: art.face - y
        radius: 2.8 * art.scaleFactor
        border.color: art.pressed ? Colors.magenta : art.hovered ? Colors.orange : art.moldedTone("#16051F",.18)
        gradient: Gradient {
            GradientStop { position: 0; color: art.moldedTone("#16051F",.21) }
            GradientStop { position: .28; color: art.moldedTone("#30153E",.63) }
            GradientStop { position: .77; color: art.moldedTone("#472B56",.89) }
            GradientStop { position: 1; color: art.moldedTone("#16051F",.38) }
        }
        Rectangle {
            x: parent.width * .13
            y: parent.height * .16
            width: Math.max(.55, art.scaleFactor * .7)
            height: parent.height * .61
            radius: width / 2
            color: art.moldedTone("#79637F",.9)
            opacity: .62
        }
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height * .86
            width: parent.width * .68
            height: Math.max(.55, art.scaleFactor * .7)
            radius: height / 2
            color: art.moldedTone("#79637F",.9)
            opacity: .62
        }
    }
    Item {
        id: waist
        objectName: "hdmiWaistedGrip"
        visible: art.waistedGrip
        x: 0; y: art.shoulder
        width: art.width; height: art.face - y
        Shape {
            anchors.fill: parent
            ShapePath {
                strokeColor: art.pressed ? Colors.magenta : art.hovered ? Colors.orange : art.moldedTone("#16051f",.18)
                strokeWidth: .75 * art.scaleFactor
                joinStyle: ShapePath.RoundJoin
                fillGradient: LinearGradient {
                    // Rounded plastic, lit across the width rather than
                    // as one flat stripe along the length of the plug.
                    x1: 0; y1: waist.height * .40; x2: waist.width; y2: waist.height * .59
                    GradientStop { position: 0; color: art.moldedTone("#1D1025",.29) }
                    GradientStop { position: .15; color: art.moldedTone("#4B3455",.73) }
                    GradientStop { position: .34; color: art.moldedTone("#775F83",.96) }
                    GradientStop { position: .62; color: art.moldedTone("#51355D",.82) }
                    GradientStop { position: .84; color: art.moldedTone("#32203C",.58) }
                    GradientStop { position: 1; color: art.moldedTone("#1A0D22",.29) }
                }
                startX: waist.width*.18; startY: 0
                PathLine { x: waist.width*.82; y: 0 }
                PathQuad { x: waist.width*.95; y: waist.height*.09; controlX: waist.width*.95; controlY: 0 }
                PathLine { x: waist.width*.95; y: waist.height*.21 }
                PathCubic {
                    x: waist.width*.985; y: waist.height*.51
                    control1X: waist.width*.85; control1Y: waist.height*.32
                    control2X: waist.width*.90; control2Y: waist.height*.42
                }
                PathLine { x: waist.width*.985; y: waist.height*.91 }
                PathQuad { x: waist.width*.90; y: waist.height; controlX: waist.width*.985; controlY: waist.height }
                PathLine { x: waist.width*.10; y: waist.height }
                PathQuad { x: waist.width*.015; y: waist.height*.91; controlX: waist.width*.015; controlY: waist.height }
                PathLine { x: waist.width*.015; y: waist.height*.51 }
                PathCubic {
                    x: waist.width*.05; y: waist.height*.21
                    control1X: waist.width*.10; control1Y: waist.height*.42
                    control2X: waist.width*.15; control2Y: waist.height*.32
                }
                PathLine { x: waist.width*.05; y: waist.height*.09 }
                PathQuad { x: waist.width*.18; y: 0; controlX: waist.width*.05; controlY: 0 }
            }
        }
        Shape {
            anchors.fill: parent
            ShapePath {
                strokeColor: Qt.rgba(.86, 1, .93, .30)
                strokeWidth: .72 * art.scaleFactor
                capStyle: ShapePath.RoundCap
                fillColor: "transparent"
                startX: waist.width * .22; startY: waist.height * .075
                PathLine { x: waist.width * .83; y: waist.height * .075 }
            }
            ShapePath {
                strokeColor: Qt.rgba(.02, .09, .05, .56)
                strokeWidth: .84 * art.scaleFactor
                capStyle: ShapePath.RoundCap
                fillColor: "transparent"
                startX: waist.width * .12; startY: waist.height * .925
                PathLine { x: waist.width * .88; y: waist.height * .925 }
            }
        }
        Repeater {
            model: 3
            Rectangle {
                required property int index
                x: waist.width * (.23 + index*.22)
                y: waist.height * .55
                width: Math.max(.75, art.scaleFactor * 1.25)
                height: waist.height * .27
                radius: width / 2
                color: art.moldedTone("#291630",.38)
                border.width: width * .20
                border.color: art.moldedTone("#16051F",.22)
                Rectangle {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(.33, .42 * art.scaleFactor)
                    height: parent.height * .70
                    radius: width / 2
                    color: Qt.rgba(.84, 1, .92, .39)
                }
            }
        }
    }
    PlasticGrain {
        anchors.fill: parent
        strength: .11
        density: .075
        mottleStrength: .040
        clipPolygons: [
            [[width*.365, 2*art.scaleFactor], [width*.635, 2*art.scaleFactor],
             [width*.70, art.shoulder], [width*.30, art.shoulder]],
            art.waistedGrip
                ? [[width*.18, art.shoulder+art.scaleFactor], [width*.82, art.shoulder+art.scaleFactor],
                   [width*.83, art.shoulder+waist.height*.49], [width*.92, art.shoulder+waist.height*.55],
                   [width*.92, art.face-art.scaleFactor], [width*.08, art.face-art.scaleFactor],
                   [width*.08, art.shoulder+waist.height*.55], [width*.17, art.shoulder+waist.height*.49]]
                : [[width*.08, art.shoulder+2*art.scaleFactor], [width*.92, art.shoulder+2*art.scaleFactor],
                   [width*.92, art.face-2*art.scaleFactor], [width*.08, art.face-2*art.scaleFactor]]
        ]
    }
}
