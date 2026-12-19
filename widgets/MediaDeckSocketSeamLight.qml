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
        // The emitter is the metal mouth. Fall off quickly in depth, not
        // across the plug's plastic. The wire has its own exit spill and
        // never receives this lamp when the socket is muted.
        const y = height / 2;
        ctx.save();
        ctx.translate(width / 2, y + .2);
        ctx.scale(1, Math.min(.34, height / Math.max(1, width)));
        const radius = width / 2;
        const halo = ctx.createRadialGradient(0, 0, 0, 0, 0, radius);
        halo.addColorStop(0, Qt.alpha(lamp, .88));
        halo.addColorStop(.32, Qt.alpha(lamp, .48));
        halo.addColorStop(.70, Qt.alpha(lamp, .14));
        halo.addColorStop(1, Qt.alpha(lamp, 0));
        ctx.fillStyle = halo;
        ctx.fillRect(-radius, -radius, width, width);
        ctx.restore();
        // A tight highlight just inside the opening leaves both sides of
        // the collar and the surrounding connector material readable.
        const mouth = ctx.createLinearGradient(width * .16, 0, width * .84, 0);
        mouth.addColorStop(0, Qt.alpha(lamp, 0));
        mouth.addColorStop(.23, Qt.alpha(lamp, .81));
        mouth.addColorStop(.53, Qt.alpha(lamp, .96));
        mouth.addColorStop(.77, Qt.alpha(lamp, .81));
        mouth.addColorStop(1, Qt.alpha(lamp, 0));
        ctx.strokeStyle = mouth;
        ctx.lineWidth = 1.15;
        ctx.lineCap = "round";
        ctx.beginPath();
        ctx.moveTo(width * .16, y);
        ctx.lineTo(width * .84, y);
        ctx.stroke();
    }
}

