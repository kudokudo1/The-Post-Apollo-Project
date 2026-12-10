import QtQuick
import "GraphTracePaint.js" as TracePaint

// Point-filled detail trace. Hosts own history, grid, labels and translation.
Item {
    id: root
    required property var points
    required property color accent
    required property int slotCount
    property real fillExtra: 0.8
    property real fillOpacity: 0.10
    property real glowWidth: 7
    property real lineWidth: 2
    property real glowOpacity: 0.20

    Canvas {
        id: surface
        objectName: "processDetailTraceCanvas"
        readonly property int bleed: 4
        x: -bleed
        y: -bleed
        width: root.width + bleed * 2
        height: root.height + bleed * 2
        renderTarget: Canvas.Image
        renderStrategy: Canvas.Immediate
        antialiasing: true
        onAvailableChanged: if (available) requestPaint()
        onPaint: {
            const ctx = getContext("2d")
            if (!ctx) return
            ctx.reset()
            ctx.clearRect(0, 0, width, height)
            // Repeater modelData may expose a Qt sequence rather than a JS Array.
            // The painter needs indexed points and length, not Array methods.
            const points = root.points
            if (!root.visible || root.width <= 0 || root.height <= 0 || !points
                    || typeof points === "string" || !Number.isSafeInteger(points.length)
                    || points.length < 0) return
            ctx.translate(bleed, bleed)
            TracePaint.drawPointTrace(ctx, points, root.width, root.height,
                root.slotCount, root.accent, 2.0, root.fillExtra, root.fillOpacity,
                root.glowWidth, root.lineWidth, root.glowOpacity)
        }
    }
    function refresh() {
        if (visible && surface && surface.available) surface.requestPaint()
    }
    onPointsChanged: refresh()
    onAccentChanged: refresh()
    onSlotCountChanged: refresh()
    onFillExtraChanged: refresh()
    onFillOpacityChanged: refresh()
    onGlowWidthChanged: refresh()
    onLineWidthChanged: refresh()
    onGlowOpacityChanged: refresh()
    onWidthChanged: refresh()
    onHeightChanged: refresh()
    onVisibleChanged: refresh()
}
