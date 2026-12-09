import QtQuick
import "../services/weather/WeatherCandidatePolicy.js" as CandidatePolicy

// Presentation-only opt-in preview. Legacy siblings remain authoritative
// until a selected local SVG actually loads. No polling or network access.
Item {
    id: artwork
    property var conditionState: null
    property var reading: null
    property var cycle: null
    property string legacyMode: "weather"
    readonly property string candidate: CandidatePolicy.select(conditionState, reading, cycle, legacyMode)
    readonly property bool available: candidate !== "" && image.status === Image.Ready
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
    // Original-color halo: no tinting of either the stars or the condition.
    Image {
        id: semanticGlow
        anchors.fill: parent
        source: artwork.candidate !== ""
            ? Qt.resolvedUrl("../BUILD/assets/weather/w1-candidates/glow/semantic/" + artwork.candidate + ".svg")
            : ""
        fillMode: Image.PreserveAspectFit
        sourceSize.width: image.sourceSize.width
        sourceSize.height: image.sourceSize.height
        asynchronous: true
        visible: artwork.available && status === Image.Ready
    }
    Image {
        id: image
        anchors.fill: parent
        source: artwork.candidate !== ""
            ? Qt.resolvedUrl("../BUILD/assets/weather/w1-candidates/" + artwork.candidate + ".svg")
            : ""
        fillMode: Image.PreserveAspectFit
        sourceSize.width: Math.max(1, Math.ceil(width))
        sourceSize.height: Math.max(1, Math.ceil(height))
        asynchronous: true
    }
}
