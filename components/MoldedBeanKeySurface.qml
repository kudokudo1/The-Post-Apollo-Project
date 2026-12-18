import QtQuick
import QtQuick.Shapes

// A concave plastic cap whose inside edge curves away from the adjacent A.
// Socket paint and pointer containment use the same closed Bézier outline.
Item {
    id: surface
    required property var button
    readonly property alias hitShape: socket

    function outline(w, h) {
        function point(x,y) { return (x*w) + " " + (y*h); }
        return "M " + point(.19,.05)
            + " C " + point(.43,-.05) + " " + point(.83,.02) + " " + point(.94,.27)
            + " C " + point(1.01,.43) + " " + point(1.01,.71) + " " + point(.88,.85)
            + " C " + point(.71,1.01) + " " + point(.35,1.01) + " " + point(.15,.93)
            + " C " + point(-.02,.87) + " " + point(.01,.76) + " " + point(.13,.67)
            + " C " + point(.28,.53) + " " + point(.28,.45) + " " + point(.13,.33)
            + " C " + point(-.01,.21) + " " + point(.02,.11) + " " + point(.19,.05) + " Z";
    }

    Shape {
        id: socket
        objectName: "moldedBeanKeySocket"
        anchors.fill: parent
        containsMode: Shape.FillContains
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: surface.button.plasticFace ? surface.button.plasticMaterial.recess : surface.button.idleFillColor
            strokeColor: surface.button.idleBorderColor
            strokeWidth: 1
            PathSvg { path: surface.outline(socket.width, socket.height) }
        }
    }

    Shape {
        id: cap
        objectName: "moldedBeanKeyFace"
        x: surface.button.plasticSideInset
        y: surface.button.plasticFaceTop
        width: surface.button.artworkFaceWidth
        height: surface.button.artworkFaceHeight
        preferredRendererType: Shape.CurveRenderer
        readonly property color ink: surface.button.plasticFace
            ? surface.button.plasticMaterial.base : surface.button.idleFillColor
        readonly property color reflection: surface.button.plasticFace
            ? surface.button.plasticMaterial.highlight : surface.button.idleBorderColor
        ShapePath {
            strokeWidth: 1
            strokeColor: surface.button.moldedRimFeedbackActive ? surface.button.activeBorderColor : surface.button.idleBorderColor
            fillGradient: LinearGradient {
                x1: 0; y1: 0; x2: 0; y2: cap.height
                GradientStop { position: 0; color: Qt.tint(cap.ink, Qt.alpha(cap.reflection, surface.button.available && !surface.button.pressed ? 0.24 : 0.09)) }
                GradientStop { position: 0.28; color: surface.button.pressed ? Qt.darker(cap.ink, 1.48) : cap.ink }
                GradientStop { position: 0.85; color: Qt.darker(cap.ink, surface.button.pressed ? 1.65 : 1.13) }
                GradientStop { position: 1; color: Qt.darker(cap.ink, 1.65) }
            }
            PathSvg { path: surface.outline(cap.width, cap.height) }
        }
    }
}
