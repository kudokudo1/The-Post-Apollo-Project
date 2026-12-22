import QtQuick
import QtQuick.Shapes
import "MediaCassettePhysical.js" as Physical

// UI-only top-loading transport. The loaded media and playback state belong
// to Hi-Fi's existing controller; this component never sends an audio command.
Item {
    id: bay
    property var media: null // observed playback, not the physical artwork identity
    property var physicalCassette: null
    readonly property bool secondaryBayAction: !!physicalCassette
    signal secondaryRequested(var exact)
    function secondaryTicket() { return physicalCassette; }
    function requestSecondary(exact) {
        if (secondaryBayAction && exact === secondaryTicket()) secondaryRequested(exact);
    }
    property color plastic: "#211B29"
    property color edge: "#584363"
    property color highlight: "#907B9D"
    property color recess: "#0B0610"
    property color ink: "#55CFCA"
    readonly property bool loaded: !!media || !!physicalCassette
    readonly property bool playbackActive: media?.playing === true
    property bool insetFromLeft: false
    property bool flatPane: false
    property real flatPaneWidth: 0
    property bool squarePane: false
    property bool panePresentingScreen: false
    property real squareCoverSeal: 0
    property real joinedLidExtension: 0
    // An unpainted reference for layout only. It lets the shared frame
    // hold its crop while either lid rotates out and stops receiving video.
    readonly property alias closedPaneReference: closedPaneGeometry
    readonly property alias closedCoverReference: closedCoverGeometry
    readonly property Item closedPaneDisplay: flatPane && visible
        && !lidOpen && lidAngle === 0 && !lidPressed ? door.panePaintItem : null
    property string lidName: "cassette"
    // Local Y of the host recess’s rear edge, or -1 for the standalone tray.
    property real rearEdgeY: -1
    property bool lidOpen: false
    property real lidAngle: lidOpen ? 112 : 0
    readonly property bool lidClosed: lidAngle < 0.5
    readonly property bool engaged: loaded && playbackActive && lidClosed
    readonly property real fitScale: Math.max(0, Math.min(width / 280, height / 165))
    readonly property real mechanismScale: physicalCassette?.scale ?? fitScale
    // A square Hi-Fi lid is part of the case, not of the removable tape.
    readonly property real lidScale: flatPane && squarePane ? fitScale : mechanismScale
    function rearOnPlane(planeY, planeHeight, scale) {
        return rearEdgeY < 0 || scale <= 0 ? 9
            : (rearEdgeY - planeY - planeHeight * (1 - scale) / 2) / scale;
    }
    readonly property alias transportItem: transport
    readonly property alias doorItem: door
    readonly property bool lidPressed: flatPane ? flatLatch.pressed : latch.pressed
    readonly property alias cassetteItem: cassetteLoader.item
    readonly property real mechanismRight: plane.x + (plane.width * (1 - mechanismScale) / 2) + (rearEdgeY >= 0 ? 254 : 262) * mechanismScale
    implicitWidth: 280
    implicitHeight: 165

    function mechanismLeft(scale) {
        const spare = Math.max(0, width - plane.width * scale);
        return flatPane ? (width - plane.width) / 2 + 10 * scale
            : insetFromLeft ? Math.min(rearEdgeY >= 0 ? 4 : 10, spare / 2) - plane.width * (1 - scale) / 2
            : (width - plane.width) / 2;
    }
    // Prospective face uses the same center-origin transform as the actual
    // mechanism, without changing the loose receipt's dimensions.
    function physicalFrontAt(scale) {
        const f = Physical.front;
        const centerX = plane.width / 2, centerY = plane.height / 2;
        return Qt.rect(mechanismLeft(scale) + centerX + (f.x-centerX)*scale,
            plane.y + centerY + (f.y-centerY)*scale, f.width*scale, f.height*scale);
    }
    function canFitPhysical(cassette) {
        return Physical.valid(cassette)
            && cassette.width <= Physical.front.width*fitScale + 1
            && cassette.height <= Physical.front.height*fitScale + 1;
    }
    function toggleLid() {
        // During observed playback the latch stays closed. External playback
        // starts close the presentation lid before the mechanical animation.
        if (!visible || playbackActive) return false;
        lidOpen = !lidOpen;
        return true;
    }
    onPlaybackActiveChanged: if (playbackActive && !physicalCassette) lidOpen = false
    Behavior on lidAngle {
        NumberAnimation { duration: 320; easing.type: Easing.InOutCubic }
    }

    Item {
        id: plane
        width: 280; height: 165
        anchors.verticalCenter: parent.verticalCenter
        // Position the entire scaled mechanism inside the left wall. Leave
        // clearance for the perspective expansion of the outward-swinging lid.
        x: bay.mechanismLeft(scale)
        scale: bay.mechanismScale

        // Opaque molded shoulder around an open center. The smoked moving
        // window, tape, and spindles are still separate pieces inside it.
        Shape {
            id: moldedSurround
            objectName: "mediaCassetteMoldedSurround"
            anchors.fill: parent
            // The old undersized shoulder is visible through the closed
            // smoked pane as a second, chamfered aperture. Keep its exposed
            // mechanism look only when a square door has lifted away.
            visible: bay.rearEdgeY >= 0 && !(bay.flatPane && bay.squarePane && bay.lidClosed)
            readonly property real leftEdge: 6
            readonly property real rightEdge: 254
            readonly property real pocketHinge: bay.rearOnPlane(plane.y,plane.height,plane.scale)
            readonly property real topEdge: pocketHinge - 3
            readonly property real bottomEdge: 155

            function chamfer(x1, y1, x2, y2, c) {
                return "M " + (x1 + c) + " " + y1
                    + " L " + (x2 - c) + " " + y1
                    + " L " + x2 + " " + (y1 + c)
                    + " L " + x2 + " " + (y2 - c)
                    + " L " + (x2 - c) + " " + y2
                    + " L " + (x1 + c) + " " + y2
                    + " L " + x1 + " " + (y2 - c)
                    + " L " + x1 + " " + (y1 + c) + " Z ";
            }
            readonly property string outerContour: chamfer(leftEdge, topEdge, rightEdge, bottomEdge, 7)
            readonly property string windowContour: bay.flatPane
                ? chamfer(8, pocketHinge, 252, 155, 3)
                : chamfer(15, pocketHinge, 245, 151, 4)

            ShapePath {
                fillRule: ShapePath.OddEvenFill
                strokeWidth: 0.8
                strokeColor: Qt.darker(bay.edge, 1.45)
                fillGradient: LinearGradient {
                    x1: 12; y1: moldedSurround.topEdge
                    x2: 26; y2: moldedSurround.bottomEdge
                    GradientStop { position: 0; color: Qt.lighter(bay.plastic, 1.48) }
                    GradientStop { position: 0.09; color: Qt.lighter(bay.plastic, 1.20) }
                    GradientStop { position: 0.72; color: bay.plastic }
                    GradientStop { position: 1; color: Qt.darker(bay.plastic, 1.18) }
                }
                PathSvg { path: moldedSurround.outerContour + moldedSurround.windowContour }
            }
            // A raised smoked cap with an actual cut-out. Its thin apron
            // leaves the molded shoulder visible, while the inner shadow
            // seats the lid below the translucent purple-black edge.
            ShapePath {
                objectName: "mediaCassetteSmokedRaisedLip"
                fillRule: ShapePath.OddEvenFill
                strokeWidth: 0.75
                strokeColor: Qt.alpha(Qt.darker(bay.recess, 1.45), 0.9)
                fillGradient: LinearGradient {
                    x1: 12; y1: moldedSurround.topEdge + 1
                    x2: 22; y2: moldedSurround.bottomEdge - 1
                    GradientStop { position: 0; color: Qt.alpha(Qt.tint(bay.recess, Qt.alpha(bay.highlight, 0.29)), 0.83) }
                    GradientStop { position: 0.08; color: Qt.alpha(Qt.tint(bay.recess, Qt.alpha(bay.highlight, 0.16)), 0.91) }
                    GradientStop { position: 0.78; color: Qt.alpha(Qt.tint(bay.recess, Qt.alpha(bay.plastic, 0.56)), 0.94) }
                    GradientStop { position: 1; color: Qt.alpha(Qt.tint(bay.recess, Qt.alpha(bay.highlight, 0.17)), 0.89) }
                }
                PathSvg {
                    path: bay.flatPane ? "" : moldedSurround.chamfer(7.6, moldedSurround.topEdge + 0.7,
                        252.4, moldedSurround.bottomEdge - 0.8, 6.4)
                        + moldedSurround.windowContour
                }
            }
            ShapePath {
                fillColor: "transparent"
                strokeWidth: 1.1
                strokeColor: Qt.alpha(Qt.darker(bay.recess, 1.8), bay.flatPane ? 0.38 : 0.82)
                PathSvg { path: moldedSurround.windowContour }
            }

            // Fine bevel glint, weaker than the moving window's reflection.
            ShapePath {
                fillColor: "transparent"
                strokeWidth: 0.8
                strokeColor: Qt.alpha(bay.highlight, bay.flatPane ? 0.28 : 0.66)
                startX: 14; startY: moldedSurround.topEdge + 1.2
                PathLine { x: 246; y: moldedSurround.topEdge + 1.2 }
                PathLine { x: 252.7; y: moldedSurround.topEdge + 8 }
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
            opacity: bay.flatPane && bay.lidClosed ? (bay.squarePane ? (bay.panePresentingScreen ? 0.34 : 0.9) : 0.34) : 1
            anchors.fill: parent
            active: bay.loaded && bay.visible
            sourceComponent: MediaCassetteArtwork {
                frontOn: true
                physicalCassette: bay.physicalCassette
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
        MouseArea {
            objectName: "mediaCassetteFaceEject"
            x: Physical.front.x; y: Physical.front.y
            width: Physical.front.width; height: Physical.front.height
            enabled: bay.lidAngle >= 105 && bay.secondaryBayAction
            acceptedButtons: Qt.RightButton
            property var ticket
            onPressed: ticket = bay.secondaryTicket()
            onClicked: bay.requestSecondary(ticket)
        }

        MouseArea {
            id: latch
            objectName: bay.flatPane ? "" : "mediaCassetteLidLatch"
            anchors.fill: parent
            visible: !bay.flatPane
            enabled: visible && !bay.playbackActive
            acceptedButtons: Qt.LeftButton
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            activeFocusOnTab: enabled
            Accessible.role: Accessible.Button
            Accessible.name: (bay.lidOpen ? "Close " : "Open ") + bay.lidName + " lid"
            Accessible.checkable: true
            Accessible.checked: bay.lidOpen
            Accessible.onPressAction: bay.toggleLid()
            onClicked: bay.toggleLid()
            Keys.onReturnPressed: event => { if (!event.isAutoRepeat) bay.toggleLid() }
            Keys.onSpacePressed: event => { if (!event.isAutoRepeat) bay.toggleLid() }
        }
    }

    Item {
        id: doorPlane
        width: plane.width; height: plane.height
        anchors.verticalCenter: parent.verticalCenter
        x: bay.mechanismLeft(scale)
        scale: bay.lidScale

        Item {
            id: closedPaneGeometry
            // Keep the shared scene's original frame scale as the visible
            // moving clip grows to the squared glass corners.
            x: door.lidFace.x + door.originalPaneAperture.x
            y: door.lidFace.y + door.originalPaneAperture.y
            width: door.originalPaneAperture.width
            height: door.originalPaneAperture.height
        }
        // The fixed chassis insert follows the closed footprint even when
        // this lid swings. This reference has no drawing or input.
        Item {
            id: closedCoverGeometry
            x: door.lidFace.x + door.capFootprint.x
            y: door.lidFace.y + door.capFootprint.y
            width: door.capFootprint.width
            height: door.capFootprint.height
        }
        MediaCassetteDoor {
            id: door
            anchors.fill: parent
            angle: bay.lidAngle
            fittedToCassette: bay.rearEdgeY >= 0
            flatPane: bay.flatPane
            squarePane: bay.squarePane
            panePresentingScreen: bay.panePresentingScreen
            squareCoverSeal: bay.lidScale > 0 ? bay.squareCoverSeal / bay.lidScale : 0
            flatPaneWidth: bay.flatPaneWidth > 0 && bay.lidScale > 0 ? bay.flatPaneWidth / bay.lidScale : 244
            joinedExtension: bay.lidScale > 0 ? bay.joinedLidExtension / bay.lidScale : 0
            hingeY: bay.rearOnPlane(doorPlane.y,doorPlane.height,doorPlane.scale)
            plastic: bay.plastic; edge: bay.edge; highlight: bay.highlight; ink: bay.ink
        }

    }

    // The display cover is broader than the internal mechanism. Give its
    // actual bay footprint a latch, not just the scaled transport plate.
    MouseArea {
        objectName: "mediaCassetteClosedEject"
        anchors.fill: flatLatch
        enabled: bay.flatPane && bay.lidClosed && bay.secondaryBayAction && bay.loaded
        acceptedButtons: Qt.RightButton
        property var ticket
        onPressed: ticket = bay.secondaryTicket()
        onClicked: bay.requestSecondary(ticket)
    }

    MouseArea {
        id: flatLatch
        objectName: bay.flatPane ? "mediaCassetteLidLatch" : ""
        x: (bay.width - bay.flatPaneWidth) / 2 + Math.min(0,bay.joinedLidExtension)
        y: bay.rearEdgeY
        width: bay.flatPaneWidth + Math.abs(bay.joinedLidExtension)
        height: Math.max(0, door.lidFace.height * bay.lidScale)
        visible: bay.flatPane
        enabled: visible && !bay.playbackActive
        acceptedButtons: Qt.LeftButton
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        activeFocusOnTab: enabled
        Accessible.role: Accessible.Button
        Accessible.name: (bay.lidOpen ? "Close " : "Open ") + bay.lidName + " lid"
        Accessible.description: bay.physicalCassette ? "Right-click or press the menu key to eject the cassette" : ""
        Accessible.checkable: true
        Accessible.checked: bay.lidOpen
        Accessible.onPressAction: bay.toggleLid()
        onClicked: bay.toggleLid()
        Keys.onReturnPressed: event => { if (!event.isAutoRepeat) bay.toggleLid() }
        Keys.onSpacePressed: event => { if (!event.isAutoRepeat) bay.toggleLid() }
        Keys.onMenuPressed: event => {
            if (!event.isAutoRepeat && bay.secondaryBayAction) bay.requestSecondary(bay.secondaryTicket());
        }
    }

}
