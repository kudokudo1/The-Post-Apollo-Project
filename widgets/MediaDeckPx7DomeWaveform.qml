import QtQuick

// No pointer object, glow shader, audio node, or timer. This only repaints
// a small physical well trace when its bounded signed PCM receipt changes.
Canvas {
    id: trace
    objectName: "mediaDeckPx7DomeWaveform"
    required property var samples
    required property bool activeTrace
    required property color traceInk
    visible: activeTrace && samples?.length > 0
    enabled: false
    clip: true
    onSamplesChanged: if (visible) requestPaint()
    onTraceInkChanged: if (visible) requestPaint()
    onVisibleChanged: if (visible) requestPaint()
    onAvailableChanged: if (available && visible) requestPaint()
    onWidthChanged: if (visible) requestPaint()
    onHeightChanged: if (visible) requestPaint()
    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();
        if (!visible || !samples.length) return;
        const mid = height * .5;
        const amplitude = Math.max(0, mid - 2), step = width / samples.length;
        ctx.strokeStyle = traceInk;
        ctx.lineWidth = 1.2;
        ctx.beginPath();
        for (let i=0; i<samples.length; i++) {
            const x = (i + .5) * step;
            const high = samples[i][1], low = samples[i][0];
            const top = mid - amplitude * high / 32768;
            const bottom = mid - amplitude * low / 32768;
            ctx.moveTo(x,top);
            ctx.lineTo(x,Math.max(top + .65,bottom));
        }
        ctx.stroke();
    }
}
