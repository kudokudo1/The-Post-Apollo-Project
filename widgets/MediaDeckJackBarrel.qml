import QtQuick
import "../components"
import "MediaDeckJackDimensions.js" as JackDimensions

// Shared plug body. The chassis-mounted collar is intentionally not in this layer.
Item {
    id: barrel
    property string grainObjectName: ""
    property url artworkSource: "../assets/icons/hifi-underbody-jack.svg"
    property real naturalHeadHeight: 47
    // Playback light reaches the two-strand exit, not the plastic face.
    // Muted is deliberately not a supported exit state.
    property bool liveExit: false
    readonly property int status: plugArtwork.status
    Loader {
        objectName: "mediaDeckJackExitStatus"
        z: 1
        anchors.horizontalCenter: parent.horizontalCenter
        y: barrel.naturalHeadHeight - 4
        width: 11
        height: 6
        active: barrel.liveExit && barrel.status === Image.Ready
        visible: active
        sourceComponent: MediaDeckSocketSeamLight { lamp: Colors.green }
    }
    Item {
        y: JackDimensions.barrelClipShoulder
        width: parent.width
        height: Math.max(0, parent.height - y)
        clip: true
        Image {
            id: plugArtwork
            objectName: "mediaDeckJackBarrelArt"
            source: visible ? barrel.artworkSource : ""
            y: -parent.y
            width: parent.width
            height: barrel.naturalHeadHeight
            sourceSize: Qt.size(width * 2, height * 2)
            fillMode: Image.PreserveAspectFit
        }
    }
    PlasticGrain {
        objectName: grainObjectName
        anchors.fill: parent
        visible: parent.status === Image.Ready
        strength: 0.11
        density: 0.075
        mottleStrength: 0.040
        // Restrict grain to the plastic; keep the metal and cord clear.
        clipPolygons: [
            [[4.8, 6.6], [25.2, 6.6], [27, 9.5], [27, 26.8],
             [22.8, 32], [7.2, 32], [3, 26.8], [3, 9.5]],
            [[10.4, 33], [19.6, 33], [19.75, 36.6], [18.68, 38.5],
             [19.52, 40.1], [18.42, 41.85], [19.16, 43.7], [18.88, 45.9],
             [11.12, 45.9], [10.84, 43.7], [11.58, 41.85], [10.48, 40.1],
             [11.32, 38.5], [10.25, 36.6]]
        ]
    }

}
