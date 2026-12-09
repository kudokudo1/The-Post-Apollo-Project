import QtQuick
import QtQuick.Window
import Quickshell
import "widgets/weather" as Weather

ShellRoot {
    id: root
    property int phase: 0
    property int ticks: 0
    property bool capturing: false
    property bool finished: false
    readonly property var variants: ["thermometer-preview", "heat", "heat-extreme",
        "cold", "cold-extreme", "frost", "frost-heavy"]
    readonly property var readings: [45, 82, 110, 25, -10, 30, 10]
    function fail(reason) {
        if (finished) return;
        finished = true;
        console.error("W1_THERMAL_FAIL // " + reason);
        Qt.quit();
    }
    Window {
        id: gallery
        visible: true
        width: 1008
        height: 160
        color: "#100b19"
        Row {
            Repeater {
                id: cards
                model: root.variants
                delegate: Item {
                    required property int index
                    required property string modelData
                    width: 144
                    height: 160
                    property alias artwork: thermal
                    Weather.WeatherThermalArtwork {
                        id: thermal
                        width: 144
                        height: 128
                        variant: modelData
                        fresh: root.phase !== 2
                        fahrenheit: root.phase === 0 ? root.readings[index] : 110
                    }
                    Text {
                        anchors.bottom: parent.bottom
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: modelData
                        color: "white"
                        font.pixelSize: 10
                    }
                }
            }
        }
    }
    Timer {
        interval: 200
        repeat: true
        running: !root.finished
        onTriggered: {
            if (++root.ticks > 125) return root.fail("TIMEOUT");
            if (root.capturing) return;
            if (cards.count !== 7) return root.fail("COUNT");
            for (let i = 0; i < cards.count; ++i) {
                const card = cards.itemAt(i);
                if (!card || !card.artwork.available) return;
                const art = card.artwork;
                const expected = root.phase === 2 ? 30.6 : root.phase === 1 ? 3.2
                    : 30.6 - 27.4 * (root.readings[i] + 20) / 130;
                if (Math.abs(art.liquidSurface - expected) > 0.00001)
                    return root.fail("LEVEL " + i + " " + art.liquidSurface);
                if (art.temperature.valid !== (root.phase !== 2))
                    return root.fail("VALIDITY " + i);
            }
            root.capturing = true;
            const capturePhase = root.phase;
            if (!gallery.contentItem.grabToImage(function(result) {
                if (!result || !result.saveToFile("/tmp/weather-w1-thermal-" + capturePhase + ".png"))
                    return root.fail("CAPTURE " + capturePhase);
                if (capturePhase === 2) {
                    root.finished = true;
                    console.log("W1_THERMAL_PASS // 7_VARIANTS_3_STATES");
                    Qt.quit();
                } else {
                    root.phase++;
                    root.capturing = false;
                }
            }, Qt.size(gallery.width, gallery.height))) root.fail("GRAB");
        }
    }
}
