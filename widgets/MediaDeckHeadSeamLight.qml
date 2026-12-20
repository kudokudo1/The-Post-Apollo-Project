import QtQuick
import "../components"

Canvas {
    id: emissions
    objectName: "mediaDeckApolloSongSeamEmission"
    property real bodyWidth: parent.width
    property real bodyHeight: parent.height
    property real scaleFactor: 1
    property real front: 6 * scaleFactor
    property real rear: bodyHeight
    property bool frontAtBottom: false
    property bool held: false
    property bool hovered: false
    property color ink: held ? Colors.magenta : hovered ? Colors.orange : "transparent"
    readonly property real margin: Math.ceil(14 * scaleFactor)
    readonly property real axis: frontAtBottom ? -1 : 1
    x: -margin; y: -margin
    width: bodyWidth + 2 * margin; height: bodyHeight + 2 * margin
    z: -1
    visible: ink.a > 0
    onVisibleChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onAvailableChanged: if (available) requestPaint()
    onFrontChanged: requestPaint()
    onFrontAtBottomChanged: requestPaint()
    onRearChanged: requestPaint()
    onInkChanged: requestPaint()
    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();
        if (!visible) return;
        const x = width / 2;
        function spill(seam, direction, wide, strength) {
            const y = margin + seam;
            const r = Math.max(1, margin * wide);
            ctx.save();
            ctx.beginPath();
            ctx.rect(0, direction < 0 ? 0 : y, width, direction < 0 ? y : height - y);
            ctx.clip();
            const light = ctx.createRadialGradient(x, y, 0, x, y, r);
            light.addColorStop(0, Qt.alpha(ink, strength));
            light.addColorStop(.40, Qt.alpha(ink, strength * .45));
            light.addColorStop(1, Qt.alpha(ink, 0));
            ctx.fillStyle = light;
            ctx.fillRect(0, 0, width, height);
            ctx.restore();
        }
        spill(front, -axis, .85, .65);
        spill(rear, axis, .85, .60);
    }
}
