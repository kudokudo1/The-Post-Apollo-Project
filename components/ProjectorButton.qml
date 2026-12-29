import QtQuick
import QtQuick.Effects

// Reusable Projector control. The caller owns the formatting policy and state;
// this button never starts a classifier, rewrites text or changes a palette.
ActionButton {
    id: root
    objectName: "projectorButton"
    implicitWidth: 44
    implicitHeight: 44
    width: implicitWidth
    height: implicitHeight
    label: ""
    showLabel: false
    accentColor: Colors.cyan
    acceptedButtons: Qt.LeftButton
    keyboardActivationSignal: "leftClicked"
    property string entryAccessibleName: "Projector"
    property url alternateArtworkSource: ""
    // Optional RGB/local-color halo. The crisp Image remains unchanged and
    // above it; its actual transparent gaps never become a painted mask.
    property url alternateArtworkGlowSource: ""
    readonly property bool alternateArtworkGlowReady: alternateGlow.active
        && !!alternateGlow.item && (alternateGlow.item.status === undefined
            || alternateGlow.item.status === Image.Ready)
    property real alternateArtworkInset: 6
    readonly property bool alternateArtworkReady: alternateLoader.active
        && !!alternateLoader.item && alternateLoader.item.status === Image.Ready
    Accessible.name: entryAccessibleName
    Accessible.description: "Control semantic presentation in this context"
    contentGlowEnabled: false
    contentGlowSource: null
    property real beamGlowRadius: 3
    property bool beamGlowEnabled: true

    ProjectorArtwork {
        visible: root.alternateArtworkSource.toString() === ""
        anchors.centerIn: parent
        width: Math.max(0, Math.min(root.width, root.height))
        height: width
        beamGlowEnabled: visible && root.beamGlowEnabled && root.available
        beamGlowRadius: root.beamGlowRadius
        beamGlowOpacity: root.effectiveContentGlowOpacity
    }

    Loader {
        id: alternateGlow
        objectName: "alternateProjectorArtworkGlow"
        anchors.fill: alternateLoader
        active: root.alternateArtworkGlowSource.toString() !== ""
            && root.alternateArtworkReady && root.available && root.visible
        opacity: root.effectiveContentGlowOpacity
        // WeatherCandidateArtwork's native RGB-preserving blur pattern,
        // with a single source texture and no whole-icon tint. Software
        // backend uses a generated color-local vector fallback.
        sourceComponent: GraphicsInfo.api === GraphicsInfo.Software
            ? vectorGlow : rgbGlow
    }
    Component {
        id: vectorGlow
        Image {
            objectName: "alternateProjectorArtworkGlowVector"
            source: root.alternateArtworkGlowSource
            sourceSize: Qt.size(Math.round(width * 3), Math.round(height * 3))
            fillMode: Image.PreserveAspectFit
            smooth: true
            cache: true
        }
    }
    Component {
        id: rgbGlow
        MultiEffect {
            objectName: "alternateProjectorArtworkGlowRGB"
            source: alternateLoader.item
            blurEnabled: true
            blurMax: 12
            blur: 0.32
            autoPaddingEnabled: true
        }
    }
    Loader {
        id: alternateLoader
        anchors.centerIn: parent
        width: Math.max(0, Math.min(root.width, root.height) - root.alternateArtworkInset)
        height: width
        active: root.alternateArtworkSource.toString() !== ""
        sourceComponent: Image {
            objectName: "alternateProjectorArtwork"
            source: root.alternateArtworkSource
            fillMode: Image.PreserveAspectFit
            sourceSize: Qt.size(Math.round(width * 3), Math.round(height * 3))
            smooth: true
        }
    }
}
