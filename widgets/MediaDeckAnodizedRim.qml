import QtQuick
import "../components"

Item {
    id: rim
    required property Item metalFace
    required property color ink
    required property bool lit
    property string rimName: ""
    property string glowName: ""
    property var rightRail: null
    onRightRailChanged: engravedRim.requestPaint()

    Canvas {
        id: engravedRim
        objectName: rim.rimName
        anchors.fill: parent
        readonly property color ink: rim.ink
        readonly property real inkStrength: rim.lit ? 0.86 : 0.58
        onInkChanged: requestPaint()
        onInkStrengthChanged: requestPaint()
        onAvailableChanged: if (available) requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            if (width <= 20 || height <= 20) return;
            rim.metalFace.outline(ctx, width, height, 1.25, rim.rightRail);
            ctx.lineWidth = 1.35;
            ctx.strokeStyle = Qt.alpha(ink, inkStrength);
            ctx.stroke();
        }
    }
    TextHashGlow {
        objectName: rim.glowName
        safeSource: engravedRim
        foregroundColor: rim.ink
        opacity: rim.lit ? VisualLanguage.textHashOpacity : 0.42
    }
}
