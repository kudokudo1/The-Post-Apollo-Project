import QtQuick

// Canonical Ethernet ECG artwork: inputs are paint state, not network authority.
Canvas {
    id: ethernetWave

    property bool connected: false
    property bool animate: true
    property color ink: Colors.white
    readonly property bool linkAnimating: visible && animate && connected
    onInkChanged: if (visible) requestPaint()

    property real phase: 0

    onPaint: {
        const ctx = getContext("2d");

        ctx.clearRect(0, 0, width, height);

        const centerY = height / 2;
        const amplitude = height * 0.42;

        ctx.beginPath();

        for (let x = 0; x <= width; x++) {
            const t = (x + phase) % width;

            let y = centerY;

            if (!ethernetWave.connected) {
                y = centerY;
            } else if (t >= 5 && t < 8) {
                y = centerY - amplitude * 0.15;
            } else if (t >= 8 && t < 10) {
                y = centerY - amplitude;
            } else if (t >= 10 && t < 12) {
                y = centerY + amplitude * 0.55;
            } else if (t >= 12 && t < 15) {
                y = centerY;
            } else if (t >= 15 && t < 19) {
                y = centerY - amplitude * 0.25;
            } else if (t >= 19 && t < 23) {
                y = centerY + amplitude * 0.20;
            }

            if (x === 0)
                ctx.moveTo(x, y);
            else
                ctx.lineTo(x, y);
        }

        ctx.strokeStyle = ethernetWave.ink;
        ctx.lineWidth = 1.5;
        ctx.stroke();
    }

    NumberAnimation on phase {
        from: 0
        to: ethernetWave.width
        duration: 900
        loops: Animation.Infinite
        running: ethernetWave.linkAnimating
    }

    onConnectedChanged: if (visible) requestPaint()
    onWidthChanged: if (visible) requestPaint()
    onHeightChanged: if (visible) requestPaint()
    onPhaseChanged: if (visible) requestPaint()
    onLinkAnimatingChanged: if (visible) requestPaint()
    onVisibleChanged: if (visible) requestPaint()
    onAvailableChanged: if (available && visible) requestPaint()
}
