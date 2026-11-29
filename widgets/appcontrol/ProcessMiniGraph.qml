import QtQuick
import "../../components"

// AppControl's existing mini-history scene graph, shared by both Kill hosts.
// Host owns sampling, identity resolution and metric ranges; this owns only
// isolated display snapshots, animation, grid, fill and line geometry.
Item {
    id: root
    required property var geometry
    required property var readHistory
    required property var readMetricHistory
    required property var metricRange
    property bool showingTask: true
    property string taskIdentity: ""
    property int historyRevision: -1
    property string metricKey: "normal"
    property bool combiView: false
    property real graphRange: 5
    property int historyLimit: 48
    property int scrollDuration: 1080
    property color accent: Colors.magenta
    property bool graphReady: false
    property real graphScrollOffset: 0
    readonly property var emptyCombiHistories: ({cpu: [], mem: [], io: [], age: []})
    property var historyFrame: ({values: [], combi: emptyCombiHistories})
    readonly property var historyValues: historyFrame.values
    readonly property var combiHistories: historyFrame.combi
    readonly property var combiSeries: [
        {metric:"cpu",label:"CPU",accent:Colors.orange},
        {metric:"mem",label:"MEM",accent:Colors.magenta},
        {metric:"io",label:"I/O",accent:Colors.cyan},
        {metric:"age",label:"AGE",accent:Colors.white}
    ]
    clip: true
    NumberAnimation {
        id: motion
        target: root
        property: "graphScrollOffset"
        to: 0
        duration: root.scrollDuration
        easing.type: Easing.Linear
    }
    function snapshotCombiHistory() {
        if (!combiView) return emptyCombiHistories
        const cpu=readMetricHistory("cpu"), mem=readMetricHistory("mem")
        const io=readMetricHistory("io"), age=readMetricHistory("age")
        const n=Math.min(cpu.length,mem.length,io.length,age.length)
        return n>0 ? {cpu:cpu.slice(-n),mem:mem.slice(-n),io:io.slice(-n),age:age.slice(-n)}
                   : emptyCombiHistories
    }
    function refreshHistory(animate) {
        if (!graphReady) return
        // Hidden recipients must not clone histories or animate graphs. Keep
        // collection in KillStore; read the latest frame when shown again.
        if (!showingTask || !root.visible) {
            if (historyValues.length>0 || combiHistories!==emptyCombiHistories) {
                motion.stop()
                graphScrollOffset = 0
                historyFrame = {values: [], combi: emptyCombiHistories}
            }
            return
        }
        const next = readHistory()
        const combi = snapshotCombiHistory()
        motion.stop()
        graphScrollOffset = animate && historyValues.length >= 1
            ? width / Math.max(1, historyLimit - 1) : 0
        if (graphScrollOffset>0) motion.restart()
        historyFrame = {values:Array.isArray(next)?next.slice():[],combi:combi}
    }
    onHistoryRevisionChanged: refreshHistory(true)
    onVisibleChanged: refreshHistory(false)
    onShowingTaskChanged: refreshHistory(false)
    onTaskIdentityChanged: refreshHistory(false)
    onMetricKeyChanged: refreshHistory(false)
    onCombiViewChanged: refreshHistory(false)
    Component.onCompleted: { graphReady=true; refreshHistory(false) }
    // Keep the same three-quarter grid used by MEMORY HISTORY
    // so every mini graph has a stable visual scale reference.
    Repeater {
        model: 3
        delegate: Rectangle {
            x: 0
            y: root.height * (index + 1) / 4
            width: root.width
            height: 1
            color: root.accent
            opacity: 0.13
            z: 0
        }
    }

    readonly property var graphPoints: {
        const values = historyValues;

        // Always render against the final 48-sample timeline.
        // Startup samples stay at the right side instead of being
        // stretched across the whole box and then reflowing every
        // refresh. That reflow was the source of the early fill
        // overhang. Background preloading fills this timeline before
        // the user normally reaches KILL/FAVORITES.
        const slots = root.historyLimit;

        return root.geometry.linePoints(
            values,
            width,
            height,
            root.graphRange,
            slots,
            2,
            3
        );
    }

    readonly property bool fillReady:
        graphPoints.length >= 2

    // Build point arrays once per published frame. The small raster trace
    // replaces per-sample QML items; animation translates the already-painted
    // surface rather than repainting it on every animation tick.
    readonly property var combiPoints: {
        if (!combiView) return []
        return combiSeries.map(function(series) {
            const values = root.combiHistories[series.metric]
            return {accent: series.accent, points: root.geometry.linePoints(
                Array.isArray(values) ? values : [], root.width, root.height,
                root.metricRange(series.metric), root.historyLimit, 2, 3)}
        })
    }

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

    function drawNormalTrace(ctx, points, w, h, color) {
        ctx.fillStyle = color
        ctx.globalAlpha = 0.20
        for (let i = 0; i + 1 < points.length; i++) {
            const p1 = points[i], p2 = points[i + 1]
            if (!Number.isFinite(p1.x) || !Number.isFinite(p1.y)
                    || !Number.isFinite(p2.x) || !Number.isFinite(p2.y)) continue
            const leftX = Math.max(0, Math.min(p1.x, p2.x))
            const rightX = Math.min(w, Math.max(p1.x, p2.x))
            const topY = Math.max(0, Math.min(h - 1, Math.min(p1.y, p2.y)))
            const fillWidth = Math.max(0, rightX - leftX + 0.8)
            const fillHeight = Math.max(0, h - topY - 1)
            if (fillWidth > 0 && fillHeight > 0)
                ctx.fillRect(leftX, topY, fillWidth, fillHeight)
        }
        drawSegments(ctx, points, color, 6, 2, 0.20)
    }

    function drawCombiTrace(ctx, points, w, h, slots, color) {
        ctx.fillStyle = color
        ctx.globalAlpha = 0.055
        const fillWidth = Math.max(1.5, w / Math.max(2, slots - 1) + 0.8)
        for (let i = 0; i < points.length; i++) {
            const p = points[i]
            if (!Number.isFinite(p.x) || !Number.isFinite(p.y)) continue
            const fillHeight = Math.max(0, h - p.y - 1)
            if (fillHeight > 0)
                ctx.fillRect(p.x - fillWidth / 2, p.y, fillWidth, fillHeight)
        }
        drawSegments(ctx, points, color, 4, 1.5, 0.18)
    }

    // The original grid remains stationary; only the trace translates.
    Item {
        id: miniTraceLayer
        anchors.fill: parent
        transform: Translate {
            x: root.graphScrollOffset
        }

        Canvas {
            id: miniTraceCanvas
            objectName: "processMiniTraceCanvas"
            // Preserve the old root-level clipping during translation:
            // allow glow geometry to extend past the trace's unshifted edge.
            readonly property int bleed: 4
            x: -bleed
            y: -bleed
            width: parent.width + bleed * 2
            height: parent.height + bleed * 2
            renderTarget: Canvas.Image
            renderStrategy: Canvas.Immediate
            antialiasing: true
            onAvailableChanged: if (available) requestPaint()
            onPaint: {
                const ctx = getContext("2d")
                if (!ctx) return
                ctx.reset()
                ctx.clearRect(0, 0, width, height)
                if (!root.showingTask || !root.visible) return
                ctx.translate(bleed, bleed)
                if (root.combiView) {
                    const series = root.combiPoints
                    for (let i = 0; i < series.length; i++)
                        root.drawCombiTrace(ctx, series[i].points, root.width,
                                            root.height, root.historyLimit, series[i].accent)
                } else if (root.fillReady) {
                    root.drawNormalTrace(ctx, root.graphPoints, root.width, root.height, root.accent)
                }
            }
            Connections {
                target: root
                function onGraphPointsChanged() { miniTraceCanvas.requestPaint() }
                function onCombiPointsChanged() { miniTraceCanvas.requestPaint() }
                function onCombiViewChanged() { miniTraceCanvas.requestPaint() }
                function onAccentChanged() { miniTraceCanvas.requestPaint() }
                function onVisibleChanged() { if (root.visible) miniTraceCanvas.requestPaint() }
                function onShowingTaskChanged() { miniTraceCanvas.requestPaint() }
            }
        }
    }
}
