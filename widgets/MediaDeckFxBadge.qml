import QtQuick
import "../components"

// The tiny FX cutout owns its own press paint; the circular key retains input.
Canvas {
    id: fxBadge
    required property bool warmBadge
    required property bool engaged
    required property string markText
    readonly property color color: engaged ? "#08050b" : warmBadge ? Colors.orange : "#0b080e"
    readonly property color markInk: engaged ? (warmBadge ? Colors.orange : Colors.white) : warmBadge ? "#211326" : Colors.white
    antialiasing: true
    onAvailableChanged: if (available) requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onColorChanged: requestPaint()
    onMarkInkChanged: requestPaint()
    onEngagedChanged: requestPaint()
    onWarmBadgeChanged: requestPaint()
    onMarkTextChanged: requestPaint()

    function rounded(ctx, left, top, right, bottom, r) {
        ctx.beginPath();
        ctx.moveTo(left + r, top);
        ctx.lineTo(right - r, top);
        ctx.quadraticCurveTo(right, top, right, top + r);
        ctx.lineTo(right, bottom - r);
        ctx.quadraticCurveTo(right, bottom, right - r, bottom);
        ctx.lineTo(left + r, bottom);
        ctx.quadraticCurveTo(left, bottom, left, bottom - r);
        ctx.lineTo(left, top + r);
        ctx.quadraticCurveTo(left, top, left + r, top);
        ctx.closePath();
    }
    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();
        if (width < 10 || height < 9) return;
        const w = width, h = height;
        const warmBadge = fxBadge.warmBadge;

        // A cut in the cap, not an applied badge. The inward
        // top/right wall is dark; the opposite lip catches light.
        const well = ctx.createLinearGradient(w * 0.76, 0, w * 0.24, h);
        well.addColorStop(0, "#08040b");
        well.addColorStop(0.46, fxBadge.engaged ? "#100715" : "#2b1b32");
        well.addColorStop(1, fxBadge.engaged ? "#ce9cda" : "#9d8aa9");
        rounded(ctx, 0.2, 0.2, w - 0.2, h - 0.2, 2.1);
        ctx.fillStyle = well;
        ctx.fill();
        const inset = fxBadge.engaged ? 2.15 : 1.5;
        rounded(ctx, inset, inset, w - inset, h - inset, 1.15);
        ctx.fillStyle = fxBadge.color;
        ctx.fill();

        // Draw the Roman grooves as vector cuts. All shading
        // is clipped inside the letter, with no raised halo.
        const n = fxBadge.markText.length;
        const serif = Math.min(1.9, w / 8);
        const stem = Math.min(1.15, serif - 0.55);
        const top = Math.max(2.8, h * 0.24);
        const bottom = h - top;
        for (let i = 0; i < n; ++i) {
            const x = w / 2 + (i - (n - 1) / 2) * (2 * serif + 1);
            const left = x - serif, right = x + serif;
            ctx.save();
            ctx.beginPath();
            ctx.moveTo(left, top); ctx.lineTo(right, top);
            ctx.lineTo(right, top + 1); ctx.lineTo(x + stem, top + 1);
            ctx.lineTo(x + stem, bottom - 1); ctx.lineTo(right, bottom - 1);
            ctx.lineTo(right, bottom); ctx.lineTo(left, bottom);
            ctx.lineTo(left, bottom - 1); ctx.lineTo(x - stem, bottom - 1);
            ctx.lineTo(x - stem, top + 1); ctx.lineTo(left, top + 1);
            ctx.closePath();
            if (fxBadge.engaged) {
                // Held state: the small inset rectangle darkens and its cut
                // numeral emits light, not the outer round metal key.
                ctx.shadowColor = warmBadge ? Colors.orange : Colors.cyan;
                ctx.shadowBlur = 2.4;
                ctx.fillStyle = fxBadge.markInk;
                ctx.fill();
                ctx.restore();
                continue;
            }
            ctx.clip();
            const groove = ctx.createLinearGradient(right, top, left, bottom);
            groove.addColorStop(0, warmBadge ? "#08050b" : "#302238");
            groove.addColorStop(0.29, warmBadge ? "#110b15" : "#8a7991");
            groove.addColorStop(0.66, fxBadge.markInk);
            groove.addColorStop(1, warmBadge ? "#463344" : "#f1e8f6");
            ctx.fillStyle = groove;
            ctx.fillRect(left, top, 2 * serif, bottom - top);
            ctx.fillStyle = warmBadge ? "rgba(255,222,186,0.56)" : "rgba(255,249,255,0.85)";
            ctx.fillRect(left, bottom - 0.55, 2 * serif, 0.55);
            ctx.restore();
        }
    }
}
