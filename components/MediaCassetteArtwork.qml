import QtQuick
import Qt5Compat.GraphicalEffects
import "MediaCassetteMotion.js" as Motion
import "MediaCassettePhysical.js" as Physical

// Render-only media cassette. The owner supplies observed state and local artwork.
// Unlike ForestCassetteArtwork, this is the approved full MP3 hardware geometry.
Item {
    id: cassette
    property string cassettePalette: "apollo"
    property string mediaIdentity: "" // presentation identity for an uncartridged track
    property var physicalCassette: null
    // Only actual filesystem folder carriers use the personalized shell.
    // Playback artwork and reference/format examples keep their MP3 printing.
    property bool filesystemCarrier: !!physicalCassette
    property string filesystemParent: physicalCassette ? Physical.parentFolderName(physicalCassette.folder) : ""
    property string filesystemSize: physicalCassette ? Physical.allocatedSizeLabel(physicalCassette) : "SIZE NOT MEASURED"
    readonly property bool filesystemPrint: frontOn && filesystemCarrier
    readonly property string faceIdentity: physicalCassette?.id || mediaIdentity
    readonly property string faceTitle: physicalCassette ? physicalCassette.label : trackTitle
    readonly property string faceArtist: physicalCassette ? Physical.contentsLabel(physicalCassette) : artist
    readonly property string faceAlbum: physicalCassette ? "" : album
    readonly property string facePalette: physicalCassette?.palette ?? cassettePalette
    property url coverArt: "" // owner-resolved local artwork or cached thumbnail
    property string trackTitle: ""
    property string artist: ""
    property string album: ""
    property real positionSeconds: -1
    property real durationSeconds: -1
    property bool playing: false
    property real playbackRate: 1
    readonly property real progress: Motion.progress(positionSeconds, durationSeconds)
    readonly property var tapeRadii: Motion.radii(progress)
    readonly property real supplyRadius: tapeRadii[0]
    readonly property real takeupRadius: tapeRadii[1]
    readonly property real motionRate: Number.isFinite(playbackRate)
        ? Math.max(-4, Math.min(4, playbackRate)) : 0
    readonly property bool rotating: visible && playing && motionRate !== 0
        && (progress < 0 || (motionRate > 0 ? progress < 1 : progress > 0))
    readonly property real supplyAngle: reelClock.leftAngle
    readonly property real takeupAngle: reelClock.rightAngle
    readonly property bool artworkReady: cover.status === Image.Ready
    implicitWidth: 280
    implicitHeight: 165
    Accessible.name: filesystemPrint ? "Folder cassette: "+faceTitle
        +(filesystemParent?" / Parent: "+filesystemParent:"")+" / "+filesystemSize
        : faceTitle.length ? "MP3 cassette: " + faceTitle : "MP3 cassette"

    onFaceIdentityChanged: {
        if (!reelClock) return
        reelClock.leftAngle = 0
        reelClock.rightAngle = 0
        reelClock.previousPosition = -1
    }
    Component.onCompleted: reelClock.previousPosition = positionSeconds
    onPositionSecondsChanged: {
        if (!reelClock) return
        const previous = reelClock.previousPosition
        reelClock.previousPosition = positionSeconds
        if (!Number.isFinite(previous) || !Number.isFinite(positionSeconds)
                || previous < 0 || positionSeconds < 0) return
        const delta = positionSeconds - previous
        // Ordinary playing updates do not double-count the rotation timer.
        // A paused seek, or a discontinuity in either direction, moves the hubs once.
        if (!rotating || Math.abs(delta) > 2 || delta * motionRate < 0) {
            reelClock.leftAngle = Motion.advance(reelClock.leftAngle, supplyRadius, delta, 1)
            reelClock.rightAngle = Motion.advance(reelClock.rightAngle, takeupRadius, delta, 1)
        }
    }

    Timer {
        id: reelClock
        property real leftAngle: 0
        property real rightAngle: 0
        property real previousPosition: -1
        property real lastFrame: 0
        interval: 33
        repeat: true
        running: cassette.rotating
        onRunningChanged: lastFrame = Date.now()
        onTriggered: {
            const now = Date.now()
            const dt = Math.max(0, Math.min(0.1, (now - lastFrame) / 1000))
            lastFrame = now
            leftAngle = Motion.advance(leftAngle, cassette.supplyRadius, dt, cassette.motionRate)
            rightAngle = Motion.advance(rightAngle, cassette.takeupRadius, dt, cassette.motionRate)
        }
    }

    // The detailed icon includes a right-side extrusion beyond the front face.
    // The seated cassette is viewed straight on; keep that depth for other uses.
    property bool frontOn: false
    // The actual exposed outline in the shared 280 × 165 front SVG, including
    // its outer stroke. Removable hosts fit this, not the artwork's blank canvas.
    readonly property rect frontPaintBounds: Qt.rect(Physical.front.x,Physical.front.y,Physical.front.width,Physical.front.height)

    // All front-on coats participate: sleeve thumbnails, both original
    // SVG fills, hub backing, rotating teeth and the depth-only shadow.
    // Put one subtractive mask on their final paint instead of painting
    // over the white hubs. These are visual bores only, never input holes.
    Image {
        id: reelApertures
        anchors.centerIn: parent
        width: 280; height: 165
        source: cassette.frontOn ? Qt.resolvedUrl("../assets/media/mp3-cassette-reel-apertures.svg") : ""
        sourceSize: Qt.size(560, 330)
        visible: false
    }

    // All layers use the original approved 280x165 coordinate system.
    Item {
        id: face
        width: 280; height: 165
        anchors.centerIn: parent
        scale: Math.max(0, Math.min(cassette.width / width, cassette.height / height))
        // Qt Quick software cannot run the mask shader; keep the ordinary
        // artwork visible rather than hiding the entire cassette on it.
        layer.enabled: cassette.frontOn && cassette.visible && scale > 0
            && GraphicsInfo.api !== GraphicsInfo.Software && reelApertures.status === Image.Ready
        layer.textureSize: Qt.size(560, 330)
        layer.effect: OpacityMask {
            maskSource: reelApertures
            invert: true
        }
        Item {
            width: cassette.frontOn ? 243 : face.width
            height: face.height
            clip: cassette.frontOn
            Image {
                width: face.width; height: face.height
                objectName: "mediaCassetteFrontShell"
                visible: cassette.frontOn
                source: !cassette.frontOn ? "" : Qt.resolvedUrl(cassette.filesystemPrint
                    ? (cassette.facePalette === "retro-apollo" ? "../assets/media/folder-retro-apollo-cassette-front.svg" : "../assets/media/folder-apollo-cassette-front.svg")
                    : (cassette.facePalette === "retro-apollo" ? "../assets/media/mp3-retro-apollo-cassette-front.svg" : "../assets/media/mp3-apollo-cassette-front.svg"))
                sourceSize: Qt.size(560, 330)
            }
            MediaCassetteIcon {
                visible: !cassette.frontOn
                width: face.width
                height: face.height
                detailed: true
                cassettePalette: cassette.facePalette
            }
        }
        Item {
            x: 29; y: 29; width: 202; height: 91
            clip: true
            // Do not retain or decode extra cover images while the widget is hidden.
            Image {
                id: cover
                anchors.fill: parent
                source: cassette.visible ? cassette.coverArt : ""
                sourceSize: Qt.size(512,512)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: cassette.frontOn
                visible: !cassette.frontOn && status === Image.Ready
            }
            // Draw front-on sleeve art around, not across, the real aperture.
            // These four clipped views share the same cached local source and scale.
            Repeater {
                model: cassette.frontOn && cassette.artworkReady ? [
                    Qt.rect(0, 0, 202, 29.7), Qt.rect(0, 55.3, 202, 35.7),
                    Qt.rect(0, 29.7, 70.7, 25.6), Qt.rect(131.3, 29.7, 70.7, 25.6)
                ] : []
                delegate: Item {
                    required property rect modelData
                    x: modelData.x; y: modelData.y
                    width: modelData.width; height: modelData.height
                    clip: true
                    Image {
                        x: -parent.modelData.x; y: -parent.modelData.y
                        width: 202; height: 91
                        source: cover.source
                        sourceSize: cover.sourceSize
                        fillMode: Image.PreserveAspectCrop
                    }
                }
            }
        }
        // Preserve all approved hardware and printed markings above custom art.
        Image {
            anchors.fill: parent
            source: Qt.resolvedUrl(cassette.frontOn ? "../assets/media/mp3-cassette-label-hardware-front.svg"
                : "../assets/media/mp3-cassette-label-hardware.svg")
            visible: cassette.artworkReady
        }
        // The window clips the actual two wound rolls, not fake linear bars.
        Rectangle {
            x: 99.7; y: 58.7; width: 60.6; height: 25.6
            color: cassette.frontOn ? "transparent" : "#e8e4eb"
            clip: true
            Repeater {
                model: [cassette.supplyRadius, cassette.takeupRadius]
                delegate: Rectangle {
                    id: tapeRoll
                    required property int index
                    required property real modelData
                    // Reel centers are x=79 and x=181; window origin is x=99.7.
                    width: 2 * modelData; height: width; radius: modelData
                    x: (index === 0 ? 79 : 181) - 99.7 - modelData
                    y: 72 - 58.7 - modelData
                    color: "#392b26"
                    border.color: "#91765f"
                    border.width: 0.7
                    Repeater {
                        model: 6
                        delegate: Rectangle {
                            required property int index
                            readonly property real ringRadius: tapeRoll.modelData - (index + 1) * 2.4
                            visible: ringRadius > Motion.hubRadius()
                            width: Math.max(0, 2 * ringRadius); height: width; radius: width / 2
                            anchors.centerIn: parent
                            color: "transparent"
                            border.color: index % 2 ? "#49382c" : "#725442"
                            border.width: 0.5
                        }
                    }
                }
            }
        }
        Repeater {
            model: [79,181]
            delegate: Item {
                id: hub
                required property int index
                required property int modelData
                x: modelData - 13; y: 59; width: 26; height: 26
                // Fixed sockets mask the original static hubs before rotation.
                Rectangle {
                    anchors.fill: parent; radius: width/2
                    color: "#17141c"; border.color: "#9691a1"; border.width: 1.3
                }
                Image {
                    anchors.fill: parent
                    source: Qt.resolvedUrl("../assets/media/mp3-cassette-reel.svg")
                    rotation: hub.index === 0 ? cassette.supplyAngle : cassette.takeupAngle
                }
            }
        }
        Image {
            objectName: "mediaCassetteMoldedDepth"
            anchors.fill: parent
            source: cassette.frontOn ? Qt.resolvedUrl("../assets/media/mp3-cassette-molded-depth.svg") : ""
            sourceSize: Qt.size(560, 330)
            visible: cassette.frontOn && status === Image.Ready
        }
        // The two real labels sit inside the former B / MP3 printing
        // region, independently eliding before they can overlap hardware.
        Text {
            objectName: "mediaCassetteParentInk"
            visible: cassette.filesystemPrint
            x: 34; y: 29; width: 80; height: 23
            text: cassette.filesystemParent
            textFormat: Text.PlainText; color: "#DCF3FA"
            font.pixelSize: 12; font.bold: true
            horizontalAlignment: Text.AlignLeft; verticalAlignment: Text.AlignVCenter
            elide: Text.ElideMiddle; clip: true
        }
        Text {
            objectName: cassette.filesystemPrint ? "mediaCassetteTitleInk" : ""
            visible: cassette.filesystemPrint
            x: 117; y: 29; width: 109; height: 23
            text: cassette.faceTitle
            textFormat: Text.PlainText; color: "#DCF3FA"
            font.pixelSize: 16; font.bold: true
            horizontalAlignment: Text.AlignRight; verticalAlignment: Text.AlignVCenter
            elide: Text.ElideMiddle; clip: true
        }
        Rectangle {
            x: 29; y: 92; width: 202; height: 28
            visible: cassette.filesystemPrint || cassette.faceTitle.length > 0 || cassette.faceArtist.length > 0 || cassette.faceAlbum.length > 0
            color: "#24212b"; opacity: 0.94
        }
        Column {
            x: 34; y: 94; width: 192; spacing: 1
            Text {
                objectName: cassette.filesystemPrint ? "mediaCassetteSizeInk" : "mediaCassetteTitleInk"
                width: parent.width; text: cassette.filesystemPrint ? cassette.filesystemSize : cassette.faceTitle
                visible: text.length > 0
                font.pixelSize: 10; font.bold: true
                textFormat: Text.PlainText; color: "#DCF3FA"; elide: Text.ElideRight
            }
            Text {
                objectName: "mediaCassetteMetadataInk"
                width: parent.width
                text: [cassette.faceArtist, cassette.faceAlbum].filter(s => s.length > 0).join(" / ")
                visible: text.length > 0
                font.pixelSize: 8; textFormat: Text.PlainText
                color: "#55CFCA"; elide: Text.ElideRight
            }
        }
    }
}
