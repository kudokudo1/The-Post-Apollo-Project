import QtQuick

// Reusable artwork/interaction only. The owner must supply measured signal and
// explicit actions; this component does not discover, poll, or invent data.
Item {
    id: root
    implicitWidth: 186
    implicitHeight: 100
    // The lower telemetry border is y=84.6 in the 186×100 design
    // (translate +10, border at 59+15, half 1.2px stroke). Align the
    // visible face, not the 15px transparent viewBox tail below it.
    readonly property real paintedBottom: Math.ceil(84.6)*height/100

    property color semanticColor: "#55CFCA"
    property color signalColor: semanticColor
    property bool powered: true
    property bool evidenceAvailable: false
    property string diagnosticState: "unverified"
    property string telemetryLabel: ""
    property string telemetryValue: ""
    // Array of {x, y} points in the recovered F37 coordinate system.
    // Owner-supplied points are bounded to x=25..135,y=5..74, not stretched.
    property var signalPoints: []
    property string signalIdentity: ""
    // Explicit artwork study, never a measurement. Off by default.
    property bool illustrativePreview: false
    property string calibrationText: ""
    property bool diagnosticsOpen: false
    property bool diagnosticEnabled: false
    property bool refreshEnabled: false
    property var refreshLifecycle: null
    signal diagnosticRequested()
    signal refreshRequested()

    readonly property int sweepDuration: 1800
    readonly property real trailPersistence: 0.65
    readonly property real lightDotRadius: 1.8
    readonly property real glowRadius: 1.6
    readonly property var examplePoints: [
        {x:25,y:44},{x:44,y:44},{x:50,y:37},{x:56,y:44},{x:64,y:44},
        {x:70,y:54},{x:79,y:19},{x:87,y:60.5},{x:94,y:44},
        {x:104,y:44},{x:109,y:39.05},{x:114,y:44},{x:119,y:35},
        {x:124,y:44},{x:135,y:44}
    ]
    readonly property string effectiveState: !powered ? "offline"
        : (illustrativePreview ? "preview" : (!evidenceAvailable ? "unverified" : diagnosticState))
    readonly property bool hasEvidence: evidenceAvailable && !illustrativePreview
        && effectiveState !== "unverified" && effectiveState !== "offline"
    readonly property string railText: !powered ? "OFFLINE"
        : illustrativePreview ? "PREVIEW // EXAMPLE"
        : (evidenceAvailable && effectiveState !== "unverified" && telemetryLabel.length && telemetryValue.length
           ? telemetryLabel + " // " + telemetryValue
           : (telemetryLabel.length ? telemetryLabel + " // " : "") + effectiveState.toUpperCase())
    readonly property var traceGeometry: buildGeometry(
        illustrativePreview ? examplePoints : (hasEvidence ? signalPoints : []))
    readonly property bool canTrace: visible && powered && traceGeometry.total > 0
        && (effectiveState === "preview" || effectiveState === "live"
            || effectiveState === "scanning" || effectiveState === "reviving")
    property real sweepPhase: 0
    onCanTraceChanged: {
        if (!canTrace) {
            sweep.stop()
            sweepPhase = 0
        } else {
            sweepPhase = 0
            sweep.start()
        }
        trace.requestPaint()
    }
    onSweepPhaseChanged: if (canTrace) trace.requestPaint()
    onTraceGeometryChanged: trace.requestPaint()
    onSignalIdentityChanged: {
        sweep.stop()
        sweepPhase = 0
        if (canTrace) sweep.start()
        trace.requestPaint()
    }
    onSignalColorChanged: trace.requestPaint()
    onSemanticColorChanged: face.requestPaint()

    function buildGeometry(points) {
        // Treat malformed, unordered, or out-of-range data as unverified.
        if (!points || points.length < 2 || points.length > 1024)
            return {segments: [], total: 0}
        let segments = [], distance = 0
        for (let i = 0; i < points.length; ++i) {
            const p = points[i]
            if (!p || typeof p.x !== "number" || typeof p.y !== "number"
                    || !isFinite(p.x) || !isFinite(p.y)
                    || p.x < 25 || p.x > 135 || p.y < 5 || p.y > 74
                    || (i > 0 && p.x < points[i-1].x))
                return {segments: [], total: 0}
            if (i === 0) continue
            const a = points[i-1]
            const length = Math.hypot(p.x-a.x, p.y-a.y)
            if (length > 0) {
                segments.push({a:a, b:p, start:distance, end:distance+length})
                distance += length
            }
        }
        return {segments:segments, total:distance}
    }

    NumberAnimation {
        id: sweep
        target: root
        property: "sweepPhase"
        from: 0
        to: 1 + root.trailPersistence
        duration: Math.round(root.sweepDuration * (1 + root.trailPersistence))
        loops: Animation.Infinite
    }

    Item {
        id: design
        width: 186
        height: 100
        anchors.centerIn: parent
        scale: Math.min(root.width / width, root.height / height)
        // Coordinates in the original SVG's viewBox (-13,-10,186,100).

        Image {
            anchors.fill: parent
            source: "../assets/fluoroscope/f37-t7a-runtime-chassis.svg"
            sourceSize: Qt.size(372, 200)
            fillMode: Image.Stretch
            smooth: true
        }

        Canvas {
            id: face
            anchors.fill: parent
            onPaint: {
                const ctx = getContext("2d")
                ctx.reset()
                ctx.clearRect(0, 0, width, height)
                ctx.translate(13,10)
                const c = root.semanticColor
                ctx.strokeStyle = c
                ctx.fillStyle = "#1B0623"
                function border(x,y,w,h,glow) {
                    ctx.globalAlpha = .13
                    ctx.lineWidth = glow
                    ctx.strokeRect(x,y,w,h)
                    ctx.globalAlpha = 1
                    ctx.fillRect(x,y,w,h)
                    ctx.lineWidth = 1.2
                    ctx.strokeRect(x,y,w,h)
                }
                border(22,29,116,29,5)
                ctx.globalAlpha = .25
                for (let i=0;i<15;++i) {
                    let x=32+i*7
                    ctx.lineWidth = i%4===0 ? .65 : .35
                    ctx.beginPath()
                    ctx.moveTo(x,30);ctx.lineTo(x,57);ctx.stroke()
                }
                for (let y of [37,44,51]) {
                    ctx.lineWidth=.4
                    ctx.beginPath()
                    ctx.moveTo(23,y);ctx.lineTo(137,y);ctx.stroke()
                }
                ctx.globalAlpha=1
                border(22,59,116,15,4)
            }
        }
        SystemSlashText {
            x: 35
            y: 69
            width: 116
            height: 15
            plainValue: root.railText
            color: root.signalColor
            useDataInk: true
            halo: false
            font.pixelSize: 8
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }
        GohuText {
            x: 35; y: 29; width: 116; height: 9
            visible: root.powered && !root.illustrativePreview && root.calibrationText.length > 0
            text: root.calibrationText
            color: Colors.white
            font.pixelSize: 7
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }
        // Separate unclipped foreground layer. T7A requires the waveform to
        // cross both rectangular borders without either hiding it.
        Canvas {
            id: trace
            anchors.fill: parent
            onPaint: {
                const ctx=getContext("2d")
                ctx.reset()
                ctx.clearRect(0,0,width,height)
                if (!root.canTrace || root.sweepPhase <= 0) return
                ctx.translate(13,10)
                const geometry=root.traceGeometry
                const head=root.sweepPhase*geometry.total
                const trail=root.trailPersistence*geometry.total
                const tail=Math.max(0,head-trail)
                const end=Math.min(head,geometry.total)
                ctx.strokeStyle=root.signalColor
                ctx.fillStyle=root.signalColor
                ctx.lineCap="round"
                ctx.lineJoin="round"
                function point(s,d) {
                    const t=(d-s.start)/(s.end-s.start)
                    return {x:s.a.x+(s.b.x-s.a.x)*t,y:s.a.y+(s.b.y-s.a.y)*t}
                }
                for (const s of geometry.segments) {
                    let lo=Math.max(s.start,tail), hi=Math.min(s.end,end)
                    if (hi<=lo) continue
                    // Subdivide long segments so phosphor continuously decays.
                    let count=Math.max(1,Math.ceil((hi-lo)/2))
                    for(let i=0;i<count;++i) {
                        let d0=lo+(hi-lo)*i/count, d1=lo+(hi-lo)*(i+1)/count
                        const a=point(s,d0), b=point(s,d1)
                        const alpha=Math.max(0,1-(head-(d0+d1)/2)/trail)
                        ctx.beginPath();ctx.moveTo(a.x,a.y);ctx.lineTo(b.x,b.y)
                        ctx.globalAlpha=.22*alpha
                        ctx.lineWidth=1.8+2*root.glowRadius;ctx.stroke()
                        ctx.globalAlpha=alpha;ctx.lineWidth=1.8;ctx.stroke()
                    }
                    if (head<=geometry.total && head>=s.start && head<=s.end) {
                        const p=point(s,head)
                        ctx.globalAlpha=.25
                        ctx.beginPath();ctx.arc(p.x,p.y,root.lightDotRadius+root.glowRadius,0,Math.PI*2);ctx.fill()
                        ctx.globalAlpha=1
                        ctx.beginPath();ctx.arc(p.x,p.y,root.lightDotRadius,0,Math.PI*2);ctx.fill()
                    }
                }
                ctx.globalAlpha=1
            }
        }
        MouseArea {
            objectName: "fluoroscopeDiagnosticsCuff"
            x: 17; y: 37; width: 15; height: 35
            enabled: root.powered && root.diagnosticEnabled
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            Accessible.role: Accessible.Button
            Accessible.name: "Diagnostics"
            Accessible.onPressAction: if (enabled) root.diagnosticRequested()
            Rectangle {
                anchors.centerIn: parent
                width: 2; height: 20; radius: 1
                visible: parent.enabled && (parent.containsMouse || parent.pressed || root.diagnosticsOpen)
                color: parent.pressed || root.diagnosticsOpen ? Colors.magenta : Colors.orange
            }
            onClicked: root.diagnosticRequested()
        }
        MouseArea {
            objectName: "fluoroscopeRefreshCuff"
            x: 154; y: 37; width: 15; height: 35
            enabled: root.powered && root.refreshEnabled
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            Accessible.role: Accessible.Button
            Accessible.name: "Refresh / rescan"
            Accessible.onPressAction: if (enabled) root.refreshRequested()
            readonly property string readPhase:root.refreshLifecycle?.phase??"idle"
            Rectangle {
                anchors.centerIn: parent
                width: 2; height: 20; radius: 1
                visible: parent.enabled && (parent.containsMouse || parent.pressed) && parent.readPhase==="idle"
                color: parent.pressed ? Colors.magenta : Colors.orange
            }
            // Actual lifecycle only, not a new permanent face/icon or target.
            Loader {
                anchors.centerIn:parent
                width:13;height:13
                active:root.powered && parent.readPhase!=="idle"
                sourceComponent:LoadingOuroboros {
                    objectName:"fluoroscopeRefreshLifecycleArtwork"
                    anchors.fill:parent
                    phase:root.refreshLifecycle?.phase??"idle"
                    progress:root.refreshLifecycle?.progress??-1
                    ink:Colors.orange
                    failureInk:Colors.red
                }
            }
            onClicked: root.refreshRequested()
        }
    }
}
