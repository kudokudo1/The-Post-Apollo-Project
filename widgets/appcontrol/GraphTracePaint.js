.pragma library

// Shared trace paint geometry; no telemetry, animation or history ownership.
function drawCapsule(ctx, length, thickness, radius) {
    // Match the old rotated Rectangle: the origin is its left midpoint.
    if (!(length > 0)) return
    const y = -thickness / 2
    const r = Math.min(radius, thickness / 2, length / 2)
    ctx.beginPath()
    ctx.moveTo(r, y)
    ctx.lineTo(length - r, y)
    ctx.quadraticCurveTo(length, y, length, y + r)
    ctx.lineTo(length, y + thickness - r)
    ctx.quadraticCurveTo(length, y + thickness, length - r, y + thickness)
    ctx.lineTo(r, y + thickness)
    ctx.quadraticCurveTo(0, y + thickness, 0, y + thickness - r)
    ctx.lineTo(0, y + r)
    ctx.quadraticCurveTo(0, y, r, y)
    ctx.closePath()
    ctx.fill()
}

function drawSegments(ctx, points, color, glowWidth, lineWidth, glowOpacity) {
    ctx.fillStyle = color
    for (let i = 0; i + 1 < points.length; i++) {
        const p1 = points[i], p2 = points[i + 1]
        if (!p1 || !p2) continue
        const dx = p2.x - p1.x, dy = p2.y - p1.y
        const length = Math.sqrt(dx * dx + dy * dy)
        if (!Number.isFinite(p1.x) || !Number.isFinite(p1.y)
                || !Number.isFinite(length) || length <= 0) continue
        ctx.save()
        ctx.translate(p1.x, p1.y)
        ctx.rotate(Math.atan2(dy, dx))
        ctx.globalAlpha = glowOpacity
        drawCapsule(ctx, length, glowWidth, glowWidth / 2)
        ctx.globalAlpha = 1.0
        drawCapsule(ctx, length, lineWidth, lineWidth / 2)
        ctx.restore()
    }
}

function drawPointTrace(ctx, points, w, h, slots, color, minWidth, extraWidth, fillOpacity, glowWidth, lineWidth, glowOpacity) {
    ctx.fillStyle = color
    ctx.globalAlpha = fillOpacity
    const fillWidth = Math.max(minWidth, w / Math.max(2, slots - 1) + extraWidth)
    for (let i = 0; i < points.length; i++) {
        const p = points[i]
        if (!p || !Number.isFinite(p.x) || !Number.isFinite(p.y)) continue
        const fillHeight = Math.max(0, h - p.y - 1)
        if (fillHeight > 0)
            ctx.fillRect(p.x - fillWidth / 2, p.y, fillWidth, fillHeight)
    }
    drawSegments(ctx, points, color, glowWidth, lineWidth, glowOpacity)
}
