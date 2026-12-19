import QtQuick
import "../components"

// Optical seam only. It never changes the fixed metal, hit region or cable.
Canvas {
    id: seam
    required property color lamp
    onLampChanged: requestPaint()
    onAvailableChanged: if (available) requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();
        if (lamp.a <= 0) return;
        const y = height / 2;
        ctx.save();
        ctx.translate(width / 2, y + .35);
        ctx.scale(1, .37);
        const radius = width / 2;
        const halo = ctx.createRadialGradient(0, 0, 0, 0, 0, radius);
        halo.addColorStop(0, Qt.alpha(lamp, .91));
        halo.addColorStop(.55, Qt.alpha(lamp, .52));
        halo.addColorStop(1, Qt.alpha(lamp, 0));
        ctx.fillStyle = halo;
        ctx.fillRect(-radius, -radius, width, width);
        ctx.restore();
        ctx.strokeStyle = Qt.alpha(lamp, .95);
        ctx.lineWidth = 1.15;
        ctx.lineCap = "round";
        ctx.beginPath();
        ctx.moveTo(width * .21, y);
        ctx.lineTo(width * .79, y);
        ctx.stroke();
    }
}

