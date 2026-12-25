import QtQuick

// Shared PX6 Shift-style brushed cap material. Paint only.
Canvas {
    required property color metal
    property bool engaged: false
    property bool hovered: false
    property bool circular: false
    property bool flatMetal: false
    onCircularChanged: requestPaint()
    onFlatMetalChanged: requestPaint()
    onMetalChanged: requestPaint()
    onEngagedChanged: requestPaint()
    onHoveredChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onAvailableChanged: if (available) requestPaint()
    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();
        if (width < 2 || height < 2) return;
        if (circular) {
            ctx.beginPath();
            ctx.arc(width / 2, height / 2, Math.min(width, height) / 2, 0, 2 * Math.PI);
            ctx.clip();
        }
        function shine(amount) {
            return Qt.tint(metal, Qt.rgba(0.66, 0.59, 0.72, amount));
        }
        const sheen = ctx.createLinearGradient(0, 0, width * 0.30, height);
        sheen.addColorStop(0, shine(engaged ? 0.05 : hovered ? 0.18 : 0.13));
        sheen.addColorStop(0.15, shine(engaged ? 0.02 : 0.07));
        sheen.addColorStop(0.82, shine(engaged ? 0 : 0.03));
        sheen.addColorStop(1, shine(engaged ? 0.02 : 0.09));
        ctx.fillStyle = flatMetal ? shine(0.08) : sheen;
        ctx.fillRect(0, 0, width, height);
        for (let y = 2; y < height - 1; y += 2) {
            ctx.fillStyle = Qt.rgba(0.94, 0.92, 1, (y * 17 % 43) / 650);
            ctx.fillRect(1, y, width - 2, 1);
        }
    }
}
