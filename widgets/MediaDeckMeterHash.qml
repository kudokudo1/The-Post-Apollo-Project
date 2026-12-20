import QtQuick
import "../components"

// A small hash-style local wash, beneath the original sharply drawn lenses.
// Painting one canvas per active meter keeps shader cost independent of the
// number of LEDs and works in both accelerated and software deck rendering.
Item {
    id: spill
    required property int segmentCount
    required property int litCount
    required property var segmentBox
    property bool signalVisible: false
    property real emissionGain: 1

    readonly property var inks: [Colors.green, Colors.yellow, Colors.red]
    readonly property var thresholds: [0, Math.ceil(segmentCount * 3 / 7), Math.ceil(segmentCount * 5 / 7)]
    readonly property real hashRadius: VisualLanguage.textHashRadius * 0.36
    readonly property var boxes: Array.from({length: segmentCount}, (_, index) => segmentBox(index))
    readonly property int activeCount: signalVisible ? Math.max(0, Math.min(segmentCount, litCount)) : 0

    function zoneFor(indexFromBottom) {
        return indexFromBottom >= thresholds[2] ? 2 : indexFromBottom >= thresholds[1] ? 1 : 0;
    }
    function inkFor(indexFromBottom) {
        if (indexFromBottom === 0) return Colors.omnitrix;
        // Only the warm step nearest red changes; leave a real yellow step.
        if (indexFromBottom === thresholds[2] - 1 && indexFromBottom > thresholds[1])
            return Colors.orange;
        return inks[zoneFor(indexFromBottom)];
    }
    function spillGain(indexFromBottom) {
        // Raise the reflected intensity, not its radius, as the level climbs.
        return 0.24 + 0.55 * indexFromBottom / Math.max(1, segmentCount - 1);
    }

    Canvas {
        id: diffuse
        objectName: "mediaDeckMeterHashPaint"
        anchors.fill: parent
        anchors.margins: -Math.ceil(spill.hashRadius)
        visible: spill.activeCount > 0
        onAvailableChanged: if (available) requestPaint()
        onVisibleChanged: if (visible) requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Connections {
            target: spill
            function onActiveCountChanged() { if (diffuse.visible) diffuse.requestPaint(); }
            function onEmissionGainChanged() { if (diffuse.visible) diffuse.requestPaint(); }
            function onBoxesChanged() { if (diffuse.visible) diffuse.requestPaint(); }
        }
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            ctx.clearRect(0, 0, width, height);
            const margin = Math.ceil(spill.hashRadius);
            for (let index = 0; index < spill.activeCount; ++index) {
                const box = spill.boxes[index];
                const hue = spill.inkFor(index);
                const strength = Math.min(.95, 0.55 * spill.spillGain(index) * spill.emissionGain);
                // Compressed vertically by the cut so the physical rows never
                // blend into a featureless bar, even at peak hold.
                ctx.save();
                ctx.translate(margin + box.x + box.width / 2, margin + box.y + box.height / 2);
                ctx.scale(box.width / 2 + spill.hashRadius,
                          box.height / 2 + 0.66 * spill.hashRadius);
                const hash = ctx.createRadialGradient(0, 0, 0, 0, 0, 1);
                hash.addColorStop(0, Qt.alpha(hue, strength));
                hash.addColorStop(0.32, Qt.alpha(hue, strength * 0.70));
                hash.addColorStop(0.59, Qt.alpha(hue, strength * 0.31));
                hash.addColorStop(0.82, Qt.alpha(hue, strength * 0.09));
                hash.addColorStop(1, Qt.alpha(hue, 0));
                ctx.fillStyle = hash;
                ctx.fillRect(-1, -1, 2, 2);
                ctx.restore();
            }
        }
    }
}
