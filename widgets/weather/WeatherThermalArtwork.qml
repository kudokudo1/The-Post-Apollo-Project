import QtQuick
import QtQuick.Shapes
import "../../components" as Components
import "../../services/weather/WeatherThermalArtworkPolicy.js" as Thermal
import "../../services/weather/WeatherDockPolicy.js" as Dock

// Standalone renderer; caller owns placement and explicit frost observation.
// The recovered SVGs remain immutable. Never infer frost from air temperature.
Item {
    id: artwork
    property var fahrenheit: null
    property bool fresh: false
    property bool reportGlow: false
    readonly property bool reportGlowReady: reportGlow && available && visible && GraphicsInfo.api !== GraphicsInfo.Software
    readonly property color reportHaloColor: liquidColor
    property string variant: "thermometer-preview"
    readonly property var temperature: Dock.temperatureState(fahrenheit, fresh)
    readonly property bool supported: ["thermometer-preview", "heat", "heat-extreme",
        "cold", "cold-extreme", "frost", "frost-heavy"].indexOf(variant) !== -1
    readonly property bool available: supported && back.status === Image.Ready
        && front.status === Image.Ready
    readonly property real liquidSurface: Thermal.meniscus(temperature)
    readonly property color liquidColor: {
        switch (temperature.color) {
        case "cyan": return "#55cfca";
        case "blue": return "#649cff";
        case "magenta": return "#ff55cc";
        case "yellow": return "#ffe45c";
        case "orange": return "#ffb746";
        case "red": return "#ff5058";
        default: return "#ffffff";
        }
    }
    visible: available
    Item {
        id: stage
        width: 144
        height: 128
        anchors.centerIn: parent
        scale: Math.min(artwork.width / width, artwork.height / height)
        Loader {
            anchors.fill:back;z:-1
            active:artwork.reportGlowReady
            sourceComponent:Components.ArtworkHashGlow { safeSource:back }
        }
        Image {
            id: back
            anchors.fill: parent
            source: artwork.supported ? Qt.resolvedUrl("../../BUILD/assets/weather/w1-candidates/thermal-live/" + artwork.variant + "-back.svg") : ""
            asynchronous: true
            sourceSize.width: Math.max(144, Math.ceil(144 * stage.scale))
            sourceSize.height: Math.max(128, Math.ceil(128 * stage.scale))
        }
        Item {
            x: 72 - 8.5 * 2.31
            y: 58 - 17.5 * 2.31
            width: 17
            height: 35
            scale: 2.31
            transformOrigin: Item.TopLeft
            Item {
                y: artwork.liquidSurface
                width: 17
                height: Math.max(0, 30.6 - y)
                clip: true
                visible: artwork.temperature.valid && height > 0
                Shape {
                    y: -parent.y
                    width: 17
                    height: 35
                    ShapePath {
                        strokeWidth: 0
                        strokeColor: "transparent"
                        fillColor: artwork.liquidColor
                        PathSvg { path: Thermal.fullLiquidPath() }
                    }
                }
            }
        }
        Loader {
            anchors.fill:front;z:-1
            active:artwork.reportGlowReady && artwork.temperature.valid
            sourceComponent:Components.TextHashGlow {
                safeSource:front;foregroundColor:Components.Colors.white;preferredGlowColor:artwork.reportHaloColor
            }
        }
        Image {
            id: front
            anchors.fill: parent
            source: artwork.supported ? Qt.resolvedUrl("../../BUILD/assets/weather/w1-candidates/thermal-live/" + artwork.variant + "-front.svg") : ""
            asynchronous: true
            sourceSize.width: back.sourceSize.width
            sourceSize.height: back.sourceSize.height
        }
    }
}
