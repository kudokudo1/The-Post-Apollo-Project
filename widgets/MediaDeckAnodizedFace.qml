import QtQuick
import "../components"

// Shared brushed aluminum face. Input, moving cast shadows and reactive
// rim lighting belong to the calling chassis.
Canvas {
    property real cornerCut: 10
    onCornerCutChanged: requestPaint()
    property color alloy: Colors.black
    onAlloyChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    function outline(ctx, w, h, inset, rightRail = null) {
        const corner = cornerCut;
        ctx.beginPath();
        ctx.moveTo(corner, inset);
        ctx.lineTo(w - corner, inset);
        ctx.lineTo(w - inset, corner);
        // Optional turned section is part of the same engraved stroke,
        // not a second overlay. Keep the original bevels and other sides.
        if (rightRail && rightRail.top > corner && rightRail.bottom < h-corner
                && rightRail.bottom > rightRail.top) {
            const x=w-rightRail.inset;
            ctx.lineTo(w-inset,rightRail.top);
            ctx.lineTo(x,rightRail.top);
            ctx.lineTo(x,rightRail.bottom);
            ctx.lineTo(w-inset,rightRail.bottom);
        }
        ctx.lineTo(w - inset, h - corner);
        ctx.lineTo(w - corner, h - inset);
        ctx.lineTo(corner, h - inset);
        ctx.lineTo(inset, h - corner);
        ctx.lineTo(inset, corner);
        ctx.closePath();
    }

    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();
        if (width <= 2 * cornerCut || height <= 2 * cornerCut)
            return;
        const w = width, h = height;
        const metal = alloy;

        ctx.save();
        outline(ctx, w, h, 0);
        ctx.clip();
        const face = ctx.createLinearGradient(0, 0, 0, h);
        face.addColorStop(0, Qt.lighter(metal, 1.34));
        face.addColorStop(0.23, Qt.tint(metal, "#24677585"));
        face.addColorStop(0.5, metal);
        face.addColorStop(1, Qt.darker(metal, 1.22));
        ctx.fillStyle = face;
        ctx.fillRect(0, 0, w, h);

        // Aligned fine marks, not the deck plastic's speckles.
        for (let y = 2; y < h - 2; y += 2) {
            const variation = (y * 37 % 61) / 61;
            ctx.fillStyle = Qt.rgba(0.72, 0.75, 0.82, 0.018 + variation * 0.042);
            const x = (y * 23 % 103) * w / 230;
            const extent = w * (0.50 + variation * 0.46);
            ctx.fillRect(x, y, Math.min(extent, w - x), 1);
        }
        ctx.restore();

        const rim = ctx.createLinearGradient(0, 0, w * 0.35, h);
        rim.addColorStop(0, "#7F738B");
        rim.addColorStop(0.38, "#554B62");
        rim.addColorStop(1, "#2B2334");
        outline(ctx, w, h, 0.75);
        ctx.lineWidth = 1.5;
        ctx.strokeStyle = rim;
        ctx.stroke();
    }
}
