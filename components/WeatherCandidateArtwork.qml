import QtQuick
import QtQuick.Effects
import "../services/weather/WeatherCandidatePolicy.js" as CandidatePolicy

// Presentation-only opt-in preview. Legacy siblings remain authoritative
// until a selected local SVG actually loads. No polling or network access.
Item {
    id: artwork
    property var conditionState: null
    property var reading: null
    property var cycle: null
    property string legacyMode: "weather"
    property bool dockArtwork: false
    property bool dockOpen: false
    // Last-known art for a stale reading: dimmed so it never reads as live.
    // Readouts keep their own stale/unavailable text and color.
    property bool stale: false
    readonly property real staleOpacity: 0.45
    opacity: stale ? staleOpacity : 1
    // Keep SVG raster requests independent of live widget geometry. Qt scales
    // the cached texture while resizing; a genuine asset change still reloads.
    readonly property size artworkRasterSize: dockArtwork ? Qt.size(144,128) : Qt.size(288,256)
    readonly property bool dockCloud: dockArtwork && (/^(cloud-[123]|rain-(light|moderate|heavy))$/.test(candidate) || /^(live\/)?partly-sunny-/.test(candidate))
    readonly property bool dockMagenta: dockCloud && dockOpen
    // Tint the composed foreground, moon and star planes together. Colorization
    // retains alpha and luminance, so dark masking and outlines stay dark.
    // Keep the existing SVG open variants as the software backend fallback.
    readonly property bool dockTintActive: dockArtwork && dockOpen && available
        && Window.window !== null && GraphicsInfo.api !== GraphicsInfo.Software
    layer.enabled: dockTintActive
    layer.effect: MultiEffect {
        colorization: 1
        colorizationColor: Colors.magenta
        autoPaddingEnabled: false
    }
    readonly property bool clearNightStars: candidate === CandidatePolicy.CLEAR_NIGHT_STARS
    readonly property string foregroundAsset: clearNightStars ? "night/stars.svg"
        : (dockCloud ? (dockMagenta ? "dock/open/" : "dock/") : "") + (compositeNight ? "night/" : "") + candidate + ".svg"
    readonly property string starAsset: dockMagenta ? "dock/open/glow/white-stars.svg" : "glow/" + (attenuatedStars ? candidate + "-stars.svg" : "white-stars.svg")
    readonly property string nightStarAsset: dockMagenta ? "dock/open/night/stars.svg" : "night/" + (attenuatedStars ? candidate + "-stars.svg" : "stars.svg")
    readonly property string semanticAsset: clearNightStars ? "" : (dockMagenta ? "dock/open/glow/" : "glow/semantic/") + candidate + ".svg"
    readonly property string moonAsset: (dockMagenta ? "dock/open/night/" : "night/") + lunarCandidate + ".svg"
    readonly property string moonGlowAsset: (dockMagenta ? "dock/open/glow/" : "glow/semantic/") + lunarCandidate + ".svg"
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
        && (semanticAsset === "" || semanticGlow.status === Image.Ready)
    readonly property bool attenuatedStars: ["mist","fog","fog-dense","haze-light","haze-moderate","haze-dense","smoke","smoke-dense","blizzard"].indexOf(candidate) !== -1
    visible: available
    // RGB-preserving native blur, never a single-color shadow of the
    // filled artwork. Existing SVG halos remain the software fallback.
    readonly property bool nativeGlowEnabled: !dockArtwork && available
        && visible && Window.window !== null
        && GraphicsInfo.api !== GraphicsInfo.Software
    readonly property real nativeGlowStrength: 0.9
    readonly property real nativeGlowBlur: Math.max(0.18,Math.min(0.65,width/220))
    readonly property bool nativeGlowReady: nativeStarHalo.item !== null
        && (semanticAsset === "" || nativeConditionHalo.item !== null)
        && (!compositeNight || nativeMoonHalo.item !== null)

    component InkHalo: MultiEffect {
        property Item safeSource: null
        readonly property bool sourceAttached: safeSource !== null
            && safeSource.Window.window !== null
        source: sourceAttached ? safeSource : null
        visible: sourceAttached
        blurEnabled: true
        blurMax: 16
        blur: artwork.nativeGlowBlur
        opacity: artwork.nativeGlowStrength
        autoPaddingEnabled: true
    }

    Loader {
        id: nativeStarHalo
        anchors.fill: starGlow
        active: artwork.nativeGlowEnabled && starGlow.status === Image.Ready
        sourceComponent: InkHalo { safeSource: starGlow }
    }
    // White halo is a separate vector plane behind the original drawing.
    // The original foreground masks/occlusion and semantic inks stay intact.
    Image {
        id: starGlow
        anchors.fill: parent
        source: artwork.candidate !== ""
            ? Qt.resolvedUrl("../BUILD/assets/weather/w1-candidates/" + artwork.starAsset)
            : ""
        fillMode: Image.PreserveAspectFit
        sourceSize: artwork.artworkRasterSize
        asynchronous: true
        visible: artwork.available && status === Image.Ready
    }
    Image {
        id: nightStars
        anchors.fill: parent
        source: artwork.compositeNight ? Qt.resolvedUrl("../BUILD/assets/weather/w1-candidates/" + artwork.nightStarAsset) : ""
        fillMode: Image.PreserveAspectFit
        sourceSize: artwork.artworkRasterSize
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
        Loader {
            id: nativeMoonHalo
            anchors.fill: nightMoonGlow
            active: artwork.nativeGlowEnabled && artwork.compositeNight
                && nightMoonGlow.status === Image.Ready
            sourceComponent: InkHalo { safeSource: nightMoonGlow }
        }
        Image {
            id: nightMoonGlow
            anchors.fill: parent
            source: artwork.lunarCandidate !== "" ? Qt.resolvedUrl("../BUILD/assets/weather/w1-candidates/" + artwork.moonGlowAsset) : ""
            fillMode: Image.PreserveAspectFit
            sourceSize: artwork.artworkRasterSize
            asynchronous: true
        }
        Image {
            id: nightMoon
            anchors.fill: parent
            source: artwork.lunarCandidate !== "" ? Qt.resolvedUrl("../BUILD/assets/weather/w1-candidates/" + artwork.moonAsset) : ""
            fillMode: Image.PreserveAspectFit
            sourceSize: artwork.artworkRasterSize
            asynchronous: true
        }
    }
    // Original-color halo: no tinting of either the stars or the condition.
    Loader {
        id: nativeConditionHalo
        anchors.fill: semanticGlow
        scale: artwork.compositeNight ? 0.78 : 1
        transform: Translate { x: artwork.compositeNight ? artwork.width * 0.10 : 0; y: artwork.compositeNight ? artwork.height * 0.12 : 0 }
        active: artwork.nativeGlowEnabled && semanticGlow.status === Image.Ready
        sourceComponent: InkHalo { safeSource: semanticGlow }
    }
    Image {
        id: semanticGlow
        anchors.fill: parent
        scale: artwork.compositeNight ? 0.78 : 1
        transform: Translate { x: artwork.compositeNight ? artwork.width * 0.10 : 0; y: artwork.compositeNight ? artwork.height * 0.12 : 0 }
        source: artwork.candidate !== "" && artwork.semanticAsset !== ""
            ? Qt.resolvedUrl("../BUILD/assets/weather/w1-candidates/" + artwork.semanticAsset)
            : ""
        fillMode: Image.PreserveAspectFit
        sourceSize: artwork.artworkRasterSize
        asynchronous: true
        visible: artwork.available && status === Image.Ready
    }
    Image {
        id: image
        anchors.fill: parent
        scale: artwork.compositeNight ? 0.78 : 1
        transform: Translate { x: artwork.compositeNight ? artwork.width * 0.10 : 0; y: artwork.compositeNight ? artwork.height * 0.12 : 0 }
        source: artwork.candidate !== ""
            ? Qt.resolvedUrl("../BUILD/assets/weather/w1-candidates/" + artwork.foregroundAsset)
            : ""
        fillMode: Image.PreserveAspectFit
        sourceSize: artwork.artworkRasterSize
        asynchronous: true
    }
}
