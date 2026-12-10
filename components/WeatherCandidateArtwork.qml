import QtQuick
import QtQuick.Shapes
import "../services/weather/WeatherCandidatePolicy.js" as CandidatePolicy

// Presentation-only opt-in preview. Legacy siblings remain authoritative
// until a selected local SVG actually loads. No polling or network access.
Item {
    id: artwork
    property var conditionState: null
    property var reading: null
    property var cycle: null
    property string legacyMode: "weather"
    property color interiorBackgroundColor: "#100b19"
    readonly property bool dynamicRainInterior: compositeNight && candidate === "rain-light"
    readonly property color rainInteriorColor: Qt.rgba(interiorBackgroundColor.r, interiorBackgroundColor.g, interiorBackgroundColor.b, 0.75)
    readonly property string nightForeground: CandidatePolicy.nightForeground(conditionState, reading, cycle, legacyMode)
    readonly property bool compositeNight: nightForeground !== ""
    readonly property string candidate: compositeNight ? nightForeground
        : CandidatePolicy.select(conditionState, reading, cycle, legacyMode)
    readonly property string lunarCandidate: compositeNight ? CandidatePolicy.moon(cycle.moonPhase) : ""
    readonly property bool available: candidate !== "" && image.status === Image.Ready
        && (!compositeNight || (nightMoon.status === Image.Ready && nightMoonGlow.status === Image.Ready && nightStars.status === Image.Ready))
    // Diagnostic readiness includes optional glow planes; availability still
    // preserves the crisp source and the legacy fallback contract.
    readonly property bool layersReady: available && starGlow.status === Image.Ready
        && semanticGlow.status === Image.Ready
    readonly property bool attenuatedStars: ["mist","fog","fog-dense","haze-light","haze-moderate","haze-dense","smoke","smoke-dense","blizzard"].indexOf(candidate) !== -1
    visible: available
    // White halo is a separate vector plane behind the original drawing.
    // The original foreground masks/occlusion and semantic inks stay intact.
    Image {
        id: starGlow
        anchors.fill: parent
        source: artwork.candidate !== ""
            ? Qt.resolvedUrl("../BUILD/assets/weather/w1-candidates/glow/" + (artwork.attenuatedStars ? artwork.candidate + "-stars.svg" : "white-stars.svg"))
            : ""
        fillMode: Image.PreserveAspectFit
        sourceSize.width: image.sourceSize.width
        sourceSize.height: image.sourceSize.height
        asynchronous: true
        visible: artwork.available && status === Image.Ready
    }
    Image {
        id: nightStars
        anchors.fill: parent
        source: artwork.compositeNight ? Qt.resolvedUrl("../BUILD/assets/weather/w1-candidates/night/" + (artwork.attenuatedStars ? artwork.candidate + "-stars.svg" : "stars.svg")) : ""
        fillMode: Image.PreserveAspectFit
        asynchronous: true
        visible: artwork.available && artwork.compositeNight && status === Image.Ready
    }
    // Compose a recovered lunar disk behind the condition, without duplicating stars.
    Item {
        id: lunarStage
        anchors.fill: parent
        visible: artwork.compositeNight && artwork.available
        scale: 0.78
        transform: Translate { x: -artwork.width * 0.13; y: -artwork.height * 0.14 }
        Image {
            id: nightMoonGlow
            anchors.fill: parent
            source: artwork.lunarCandidate !== "" ? Qt.resolvedUrl("../BUILD/assets/weather/w1-candidates/glow/semantic/" + artwork.lunarCandidate + ".svg") : ""
            fillMode: Image.PreserveAspectFit
            asynchronous: true
        }
        Image {
            id: nightMoon
            anchors.fill: parent
            source: artwork.lunarCandidate !== "" ? Qt.resolvedUrl("../BUILD/assets/weather/w1-candidates/night/" + artwork.lunarCandidate + ".svg") : ""
            fillMode: Image.PreserveAspectFit
            asynchronous: true
        }
    }
    // Original-color halo: no tinting of either the stars or the condition.
    Image {
        id: semanticGlow
        anchors.fill: parent
        scale: artwork.compositeNight ? 0.78 : 1
        transform: Translate { x: artwork.compositeNight ? artwork.width * 0.10 : 0; y: artwork.compositeNight ? artwork.height * 0.12 : 0 }
        source: artwork.candidate !== ""
            ? Qt.resolvedUrl("../BUILD/assets/weather/w1-candidates/glow/semantic/" + artwork.candidate + ".svg")
            : ""
        fillMode: Image.PreserveAspectFit
        sourceSize.width: image.sourceSize.width
        sourceSize.height: image.sourceSize.height
        asynchronous: true
        visible: artwork.available && status === Image.Ready
    }
    // Same 144x128 viewBox and transform as the crisp night SVG.
    // Native shape updates its fill without rerasterizing the SVG on hover.
    Item {
        anchors.fill: parent
        visible: artwork.available && artwork.dynamicRainInterior
        scale: 0.78
        transform: Translate { x: artwork.width * 0.10; y: artwork.height * 0.12 }
        Item {
            anchors.centerIn: parent
            width: 144
            height: 128
            scale: Math.min(parent.width / 144, parent.height / 128)
            Shape {
                x: 72
                y: 58
                ShapePath {
                    strokeWidth: -1
                    fillColor: artwork.rainInteriorColor
                    PathSvg { path: "M-36 5 C-51 5 -51 -15 -35 -15 A14 14 0 0 1 -12 -25.72 C-7 -44 20 -45 29 -25 C33 -17 32 -12 31 -10 C47 -12 52 5 36 5 Z" }
                }
            }
        }
    }
    Image {
        id: image
        anchors.fill: parent
        scale: artwork.compositeNight ? 0.78 : 1
        transform: Translate { x: artwork.compositeNight ? artwork.width * 0.10 : 0; y: artwork.compositeNight ? artwork.height * 0.12 : 0 }
        source: artwork.candidate !== ""
            ? Qt.resolvedUrl("../BUILD/assets/weather/w1-candidates/" + (artwork.compositeNight ? "night/" : "") + artwork.candidate + ".svg")
            : ""
        fillMode: Image.PreserveAspectFit
        sourceSize.width: Math.max(1, Math.ceil(width))
        sourceSize.height: Math.max(1, Math.ceil(height))
        asynchronous: true
    }
}
