import QtQuick

Canvas {
    id: cable
    required property string run
    property real endScale: 1
    property real startScale: 1
    property point pathShift: Qt.point(0, 0)
    onPathShiftChanged: requestPaint()
    property color cordRubberEdge: "#16051F"
    property color cordRubberLight: "#432354"
    property real cordStrandWidth: 3
    // Optional seam-local cast from recessed hardware, not a cord fade.
    property rect contactShadowClip: Qt.rect(0, 0, 0, 0)
    onContactShadowClipChanged: requestPaint()
    onStartScaleChanged: requestPaint()
    visible: !!run

    Path {
        id: route
        PathSvg { path: cable.run }
    }

    onRunChanged: requestPaint()
    onEndScaleChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onVisibleChanged: if (visible) requestPaint()
    onAvailableChanged: if (available) requestPaint()

    function rubberShade(profile) {
        const t = 1 - Math.abs(2 * profile - 1);
        const edge = cable.cordRubberEdge, light = cable.cordRubberLight;
        return Qt.rgba(edge.r + (light.r - edge.r) * t, edge.g + (light.g - edge.g) * t,
            edge.b + (light.b - edge.b) * t, 1);
    }

    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();
        if (!visible || width <= 0 || height <= 0) return;
        ctx.translate(pathShift.x, pathShift.y);

        // Carry the plug's rubber cross-section along the path normal,
        // including at the folds, rather than painting a screen-space gradient.
        const steps = Math.max(96, Math.min(720, Math.ceil((width + height) / 4)));
        const samples = [];
        let total = 0;
        for (let n = 0; n <= steps; ++n) {
            const p = route.pointAtPercent(n / steps);
            if (samples.length) {
                const prev = samples[samples.length - 1];
                const distance = Math.hypot(p.x - prev.x, p.y - prev.y);
                if (distance < 0.001) continue;
                total += distance;
            }
            samples.push({ x: p.x, y: p.y, distance: total });
        }
        const last = samples.length - 1;
        if (last < 1) return;
        for (let n = 0; n <= last; ++n) {
            const p = samples[n];
            const a = samples[Math.max(0, n - 1)], b = samples[Math.min(last, n + 1)];
            const dx = b.x - a.x, dy = b.y - a.y;
            const length = Math.hypot(dx, dy) || 1;
            const t = 1 - Math.min(1, (total - p.distance) / 30);
            const strand = cable.cordStrandWidth * (startScale + (endScale - startScale) * t * t * (3 - 2 * t));
            p.nx = -dy / length * strand;
            p.ny = dx / length * strand;
        }

        function follow(offset, reverse, move) {
            for (let n = 0; n <= last; ++n) {
                const p = samples[reverse ? last - n : n];
                const x = p.x + offset * p.nx, y = p.y + offset * p.ny;
                if (move && n === 0) ctx.moveTo(x, y);
                else ctx.lineTo(x, y);
            }
        }
        function ribbon(low, high, pigment) {
            ctx.beginPath();
            follow(low, false, true);
            follow(high, true, false);
            ctx.closePath();
            ctx.fillStyle = pigment;
            ctx.fill();
        }
        const shadowClip = cable.contactShadowClip;
        if (shadowClip.width > 0 && shadowClip.height > 0) {
            ctx.save();
            ctx.beginPath();
            ctx.rect(shadowClip.x, shadowClip.y, shadowClip.width, shadowClip.height);
            ctx.clip();
            ctx.translate(0, 2);
            ribbon(-1.2, 1.2, Qt.rgba(32 / 255, 14 / 255, 41 / 255, 0.55));
            ctx.restore();
        }

        ribbon(-1, 1, cable.cordRubberEdge);
        for (let strand = -1; strand < 1; ++strand) {
            for (let band = 0; band < 6; ++band) {
                const low = band / 6, high = (band + 1) / 6;
                ribbon(strand + Math.max(0, low - 0.04), strand + high,
                    rubberShade((low + high) / 2));
            }
        }
    }
}