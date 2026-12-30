import QtQuick
import "../../components"
import "GraphTracePaint.js" as TracePaint

// AppControl's existing mini-history scene graph, shared by both Kill hosts.
// Host owns sampling, identity resolution and metric ranges; this owns only
// isolated display snapshots, animation, grid, fill and line geometry.
Item {
    id: root
    required property var geometry
    required property var readHistory
    required property var readMetricHistory
    required property var metricRange
    // Optional explicit time geometry. Default fixed-cadence callers are unchanged.
    property bool explicitTimeMode: false
    property string explicitPaintFrame: ""
    property var explicitPaintObserver: null
    property bool showingTask: true
    property string taskIdentity: ""
    property int historyRevision: -1
    property string metricKey: "normal"
    property bool combiView: false
    property real graphRange: 5
    property int historyLimit: 48
    property int scrollDuration: 1080
    property color accent: Colors.magenta
    // Optional presentation-only style. Defaults preserve every existing graph caller.
    property int gridLineCount: 3
    property real gridOpacity: 0.13
    property var gridColorOverride: null
    property real traceFillOpacity: 0.20
    property var traceFillColorOverride: null
    property real traceLineWidth: 2
    property real traceGlowWidth: 6
    property real traceGlowOpacity: 0.20
    property string traceFillShape: "segment"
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
        if (!graphReady || explicitTimeMode) return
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
        model: Math.max(0,Math.min(12,root.gridLineCount))
        delegate: Rectangle {
            x: 0
            y: root.height * (index + 1) / (Math.max(0,Math.min(12,root.gridLineCount))+1)
            width: root.width
            height: 1
            color: root.gridColorOverride??root.accent
            opacity: root.gridOpacity
            z: 0
        }
    }

    // Unknown intervals remain visible without painting fabricated values.
    Repeater {
        model: root.explicitTimeMode ? Math.ceil(root.width/7) : 0
        delegate: Rectangle {
            required property int index
            x: index*7
            y: root.height/2
            width: 3
            height: 1
            color: "#555555"
        }
    }

    readonly property var graphPoints: {
        if (explicitTimeMode) return [];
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
        if (explicitTimeMode || !combiView) return []
        return combiSeries.map(function(series) {
            const values = root.combiHistories[series.metric]
            return {accent: series.accent, points: root.geometry.linePoints(
                Array.isArray(values) ? values : [], root.width, root.height,
                root.metricRange(series.metric), root.historyLimit, 2, 3)}
        })
    }

    function drawNormalTrace(ctx, points, w, h, color) {
        ctx.fillStyle = root.traceFillColorOverride??color
        ctx.globalAlpha = root.traceFillOpacity
        if(root.traceFillShape==="point") {
            const fw=Math.max(1.5,w/Math.max(2,root.historyLimit-1)+.8);
            for(const p of points){if(!p||!Number.isFinite(p.x)||!Number.isFinite(p.y))continue;
                const fh=Math.max(0,h-p.y-1);if(fh>0)ctx.fillRect(p.x-fw/2,p.y,fw,fh);}
        }else for (let i = 0; i + 1 < points.length; i++) {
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
        TracePaint.drawSegments(ctx, points, color, root.traceGlowWidth, root.traceLineWidth, root.traceGlowOpacity)
    }

    function drawCombiTrace(ctx, points, w, h, slots, color) {
        TracePaint.drawPointTrace(ctx, points, w, h, slots, color,
                                  1.5, 0.8, 0.055, 4, 1.5, 0.18)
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
                if (root.explicitTimeMode) {
                    if (!root.explicitPaintFrame) return;
                    const observer=root.explicitPaintObserver;
                    const startedMs=typeof observer==="function" ? Date.now() : null;
                    try {
                        const frame=JSON.parse(root.geometry.segmentTimeFrame(root.explicitPaintFrame,root.width,root.historyLimit));
                        for (const run of frame.runs) {
                            const color=run.value===false ? "#888888" : root.accent;
                            root.drawNormalTrace(ctx,run.points,root.width,root.height,color);
                        }
                        for (const mark of frame.marks) {
                            ctx.fillStyle=mark.selected ? Colors.yellow : Colors.white;
                            ctx.fillRect(mark.x,2,1,16);
                        }
                    } finally {
                        if(startedMs!==null) observer(startedMs);
                    }
                } else if (root.combiView) {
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
                function onExplicitPaintFrameChanged() { if (root.explicitTimeMode && miniTraceCanvas.available) miniTraceCanvas.requestPaint() }
                function onGraphPointsChanged() { miniTraceCanvas.requestPaint() }
                function onCombiPointsChanged() { miniTraceCanvas.requestPaint() }
                function onCombiViewChanged() { miniTraceCanvas.requestPaint() }
                function onAccentChanged() { miniTraceCanvas.requestPaint() }
                function onTraceFillOpacityChanged(){miniTraceCanvas.requestPaint()}
                function onTraceFillColorOverrideChanged(){miniTraceCanvas.requestPaint()}
                function onTraceLineWidthChanged(){miniTraceCanvas.requestPaint()}
                function onTraceGlowWidthChanged(){miniTraceCanvas.requestPaint()}
                function onTraceGlowOpacityChanged(){miniTraceCanvas.requestPaint()}
                function onTraceFillShapeChanged(){miniTraceCanvas.requestPaint()}
                function onVisibleChanged() { if (root.visible) miniTraceCanvas.requestPaint() }
                function onShowingTaskChanged() { miniTraceCanvas.requestPaint() }
            }
        }
    }
}
