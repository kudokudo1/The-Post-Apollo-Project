import QtQuick
import "../components"

// Keep the same plastic-face light on the seated barrel and its drag preview.
Canvas {
    id: accent
    property bool pressedPaint: false
    property color hoverTint: Colors.orange
    readonly property color ink: pressedPaint ? Colors.magenta : hoverTint
    anchors.margins: -5
    onInkChanged: if (visible) requestPaint()
    onVisibleChanged: if (visible) requestPaint()
    onAvailableChanged: if (available && visible) requestPaint()
    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();
        if (!visible) return;
        ctx.translate(5, 5);
        ctx.lineJoin = "round";
        for (const outline of [
            [[5,7],[25,7],[27,10],[27,26.5],[23,31.5],[7,31.5],[3,26.5],[3,10]],
            [[10.6,33],[19.4,33],[19.4,36.5],[18.5,38.5],[19.4,40],[18.4,42],[19.1,43.7],
             [18.8,45.5],[11.2,45.5],[10.9,43.7],[11.6,42],[10.6,40],[11.5,38.5],[10.6,36.5]]
        ]) {
            ctx.beginPath();
            ctx.moveTo(outline[0][0], outline[0][1]);
            for (let i = 1; i < outline.length; ++i)
                ctx.lineTo(outline[i][0], outline[i][1]);
            ctx.closePath();
            const top = outline[0][1];
            const wash = ctx.createLinearGradient(0, top, 0, top + (top < 10 ? 25 : 13));
            const strength = pressedPaint ? 1.25 : 1.0;
            wash.addColorStop(0, Qt.alpha(ink, .28 * strength));
            wash.addColorStop(.43, Qt.alpha(ink, .17 * strength));
            wash.addColorStop(1, Qt.alpha(ink, .24 * strength));
            ctx.fillStyle = wash;
            ctx.fill();
            for (const [width, alpha] of [[9,.035],[7,.055],[5,.09],[3.2,.14],[1.5,.22]]) {
                ctx.lineWidth = width;
                ctx.strokeStyle = Qt.alpha(ink, alpha);
                ctx.stroke();
            }
        }
    }
}
