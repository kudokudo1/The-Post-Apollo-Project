import QtQuick
import "../components"

// Paint only. The recorder owns eligibility and exact successful receipts.
Canvas {
    id: ring
    required property real apertureRadius
    property int feedback: 0 // 0 neutral, 1 armed, 2 confirmed
    visible: feedback > 0
    onFeedbackChanged: requestPaint()
    onApertureRadiusChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onAvailableChanged: if (available) requestPaint()
    onPaint: {
        const ctx = getContext("2d"), r = apertureRadius;
        ctx.reset();
        if (!feedback || r < 6) return;
        ctx.translate(width/2, height/2);
        const strength = feedback === 2 ? .82 : .27;
        const rim = r * .98;
        ctx.beginPath(); ctx.arc(0,0,rim,0,2*Math.PI); ctx.clip();
        const glow = ctx.createRadialGradient(0,0,r*.90,0,0,rim);
        glow.addColorStop(0, Qt.alpha(Colors.red, 0));
        glow.addColorStop(.73, Qt.alpha(Colors.red, strength*.25));
        glow.addColorStop(1, Qt.alpha(Colors.red, strength*.58));
        ctx.fillStyle = glow; ctx.fillRect(-r,-r,r*2,r*2);
        ctx.beginPath(); ctx.arc(0,0,rim-.9,0,2*Math.PI);
        ctx.strokeStyle = Qt.alpha(Colors.red, strength); ctx.lineWidth = feedback === 2 ? 1.8 : .9; ctx.stroke();
    }
}
