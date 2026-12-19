import QtQuick

// UI-only top-loading transport. The loaded media and playback state belong
// to Hi-Fi's existing controller; this component never sends an audio command.
Item {
    id: bay
    property var media: null
    property color plastic: "#211B29"
    property color edge: "#584363"
    property color highlight: "#907B9D"
    property color recess: "#0B0610"
    property color ink: "#55CFCA"
    readonly property bool loaded: !!media
    readonly property bool playbackActive: media?.playing === true
    property bool insetFromLeft: false
    // Local Y of the host recess’s rear edge, or -1 for the standalone tray.
    property real rearEdgeY: -1
    property bool lidOpen: false
    property real lidAngle: lidOpen ? 112 : 0
    readonly property bool lidClosed: lidAngle < 0.5
    readonly property bool engaged: loaded && playbackActive && lidClosed
    readonly property real fitScale: Math.max(0, Math.min(width / 280, height / 165))
    readonly property alias transportItem: transport
    readonly property alias doorItem: door
    readonly property alias cassetteItem: cassetteLoader.item
    readonly property real mechanismRight: plane.x + (plane.width * (1 - fitScale) / 2) + (rearEdgeY >= 0 ? 254 : 262) * fitScale
    implicitWidth: 280
    implicitHeight: 165

    function toggleLid() {
        // During observed playback the latch stays closed. External playback
        // starts close the presentation lid before the mechanical animation.
        if (!visible || playbackActive) return false;
        lidOpen = !lidOpen;
        return true;
    }
    onPlaybackActiveChanged: if (playbackActive) lidOpen = false
    Behavior on lidAngle {
        NumberAnimation { duration: 320; easing.type: Easing.InOutCubic }
    }

    Item {
        id: plane
        width: 280; height: 165
        anchors.verticalCenter: parent.verticalCenter
        // Position the entire scaled mechanism inside the left wall. Leave
        // clearance for the perspective expansion of the outward-swinging lid.
        readonly property real spareWidth: Math.max(0, bay.width - width * scale)
        x: bay.insetFromLeft
            ? Math.min(bay.rearEdgeY >= 0 ? 4 : 10, spareWidth / 2) - width * (1 - scale) / 2
            : (bay.width - width) / 2
        scale: bay.fitScale

        // Stationary clear-plastic side seats let the moving lid keep the
        // tape's proportions while the left edge reaches the glass recess.
        Repeater {
            model: bay.rearEdgeY >= 0 ? 2 : 0
            delegate: Rectangle {
                required property int index
                objectName: index === 0 ? "mediaCassetteGlassFlangeLeft" : "mediaCassetteGlassFlangeRight"
                x: index === 0 ? 6 : 244
                y: door.hingeY
                width: 10
                height: Math.max(0, 151 - y)
                radius: 2
                border.width: 0.7
                border.color: Qt.alpha(bay.highlight, 0.48)
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: Qt.alpha(bay.highlight, index === 0 ? 0.24 : 0.10) }
                    GradientStop { position: 0.48; color: Qt.alpha(bay.ink, 0.07) }
                    GradientStop { position: 1; color: Qt.alpha(bay.highlight, index === 0 ? 0.10 : 0.24) }
                }
            }
        }

        MediaCassetteTransport {
            id: transport
            anchors.fill: parent
            plastic: bay.plastic; edge: bay.edge; highlight: bay.highlight; recess: bay.recess
            showsStandaloneTray: bay.rearEdgeY < 0
            engaged: bay.engaged
        }

        Loader {
            id: cassetteLoader
            objectName: "mediaCassetteSeatedArtwork"
            anchors.fill: parent
            active: bay.loaded && bay.visible
            sourceComponent: MediaCassetteArtwork {
                frontOn: true
                cassettePalette: "apollo"
                mediaIdentity: bay.media?.identity || ""
                trackTitle: bay.media?.title || ""
                artist: bay.media?.artist || ""
                album: bay.media?.album || ""
                positionSeconds: bay.media?.positionSeconds ?? -1
                durationSeconds: bay.media?.durationSeconds ?? -1
                playing: bay.engaged
            }
        }
        // The visible metal tips share the artwork's reel axes and angular
        // phase. They sit in the hub holes, above the removable cassette face.
        Repeater {
            model: bay.loaded ? transport.reelCenters : []
            delegate: Item {
                required property int index
                required property int modelData
                width: 8; height: 8
                x: modelData - width / 2; y: transport.reelY - height / 2
                rotation: index === 0 ? (cassetteLoader.item?.supplyAngle ?? 0)
                                      : (cassetteLoader.item?.takeupAngle ?? 0)
                Rectangle {
                    anchors.fill: parent; radius: 4
                    color: "#ABA8B3"; border.color: "#4A4751"; border.width: 0.8
                }
                Rectangle {
                    anchors.centerIn: parent; width: 5; height: 1.2
                    color: "#5E5B67"
                }
            }
        }
        Repeater {
            model: bay.loaded ? transport.locatingCenters : []
            delegate: Rectangle {
                required property int modelData
                x: modelData - 2.3; y: transport.locatingY - 2.3
                width: 4.6; height: 4.6; radius: 2.3
                color: "#B9B5C0"; border.color: "#6C6974"; border.width: 0.6
            }
        }
        MediaCassetteDoor {
            id: door
            anchors.fill: parent
            angle: bay.lidAngle
            fittedToCassette: bay.rearEdgeY >= 0
            hingeY: bay.rearEdgeY < 0 || bay.fitScale <= 0 ? 9
                : (bay.rearEdgeY - plane.y - plane.height * (1 - bay.fitScale) / 2) / bay.fitScale
            plastic: bay.plastic; edge: bay.edge; highlight: bay.highlight; ink: bay.ink
        }

        MouseArea {
            id: latch
            objectName: "mediaCassetteLidLatch"
            anchors.fill: parent
            enabled: bay.visible && !bay.playbackActive
            acceptedButtons: Qt.LeftButton
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            activeFocusOnTab: enabled
            Accessible.role: Accessible.Button
            Accessible.name: bay.lidOpen ? "Close cassette lid" : "Open cassette lid"
            Accessible.checkable: true
            Accessible.checked: bay.lidOpen
            Accessible.onPressAction: bay.toggleLid()
            onClicked: bay.toggleLid()
            Keys.onReturnPressed: event => { if (!event.isAutoRepeat) bay.toggleLid() }
            Keys.onSpacePressed: event => { if (!event.isAutoRepeat) bay.toggleLid() }
        }
    }
}
