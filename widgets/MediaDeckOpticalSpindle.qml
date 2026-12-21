import QtQuick
import QtQuick.Shapes
import "../components"

// Exposed spindle presentation only. A caller supplies typed, square disc art;
// it owns pickup/drop and media state. No drive, transport or input area here.
Item {
    id: bay
    objectName: "mediaDeckOpticalSpindleBay"
    property color plastic: "#211B29"
    property color edge: "#584363"
    property color highlight: "#907B9D"
    property color recess: "#0B0610"
    property color ink: "#55CFCA"
    property string discKind: ""
    property real portableDiameter: 0
    property real hubRetract: 0
    property Component discArtwork
    property real spindleAngle: 0
    // These inputs describe the observed optical player, never a request.
    property string motorSeatKey: ""
    property string motorMode: "stop"
    property bool motorOnscreen: false
    readonly property real runningSpeed: 3960 // degrees per second, 660 rpm
    readonly property int spinUpMs: 2400
    property real motorSpeed: 0
    property real spinPhase: 0
    readonly property real displayedAngle: spindleAngle + spinPhase % 360

    function advanceRotor(seconds) {
        if (seconds > 0) spinPhase += seconds * motorSpeed;
    }

    function rampMotor(speed, milliseconds) {
        if (motorRamp.running && motorRamp.to === speed) return;
        motorRamp.stop();
        if (Math.abs(motorSpeed - speed) < .1) { motorSpeed = speed; return; }
        motorRamp.easing.type = speed > motorSpeed ? Easing.InQuad : Easing.OutQuad;
        motorRamp.from = motorSpeed;
        motorRamp.to = speed;
        motorRamp.duration = Math.max(70, Math.round(milliseconds * Math.abs(motorSpeed - speed) / runningSpeed));
        motorRamp.start();
    }
    function motorStateChanged() {
        pauseCoast.stop();
        if (!motorSeatKey || motorMode === "eject") {
            motorRamp.stop();
            motorSpeed = 0;
        } else if (motorMode === "play") {
            rampMotor(runningSpeed, spinUpMs);
        } else if (motorMode === "pause") {
            if (motorSpeed > 0 || motorRamp.running) pauseCoast.start();
        } else {
            rampMotor(0, 210);
        }
    }
    onMotorSeatKeyChanged: {
        motorRamp.stop();
        motorSpeed = 0;
        if (motorSeatKey) spinPhase = 0; // A different disc, not a transport edge.
        motorStateChanged();
    }
    onMotorModeChanged: motorStateChanged()
    NumberAnimation {
        id: motorRamp
        target: bay
        property: "motorSpeed"
    }
    Timer {
        id: pauseCoast
        interval: 550
        onTriggered: if (bay.motorMode === "pause") bay.rampMotor(0, 340)
    }
    FrameAnimation {
        running: bay.motorOnscreen && bay.visible && discPlane.active && bay.motorSpeed > 0
        onTriggered: bay.advanceRotor(frameTime)
    }
    readonly property real scalePerMillimetre: fullDiameter / 120
    // The current mount is inset below the status/title. Use the actual
    // surrounding chassis for BC-1 proportions while preserving that header
    // and the deck's 30-pixel bottom control row on short outputs.
    readonly property real chassisWidth: parent?.width ?? width
    readonly property real chassisHeight: parent?.height ?? height
    readonly property real rightClearance: Math.max(4, chassisWidth * .03)
    readonly property real bottomControlKeepout: 34
    readonly property real referenceFullDiameter: 195
    readonly property real fullDiameter: Math.max(0, Math.floor(Math.min(referenceFullDiameter,
        chassisWidth * .675, chassisHeight - y - bottomControlKeepout)))
    readonly property real miniDiameter: fullDiameter * (80 / 120)
    readonly property real centerHoleDiameter: fullDiameter * (15 / 120)
    readonly property real outerHubDiameter: centerHoleDiameter * .94
    readonly property real centerPinDiameter: outerHubDiameter * .34
    function fitsVoicePostcard(diameter) {
        // 152.4 mm on the same ruler; the SVG uses a 6/160 bore.
        return Number.isFinite(diameter) && Math.abs(diameter - fullDiameter*1.27) < .75
            && diameter*6/160 > centerPinDiameter
            && y + spindleCenter.y - diameter/2 >= 0
            && y + spindleCenter.y + diameter/2 <= chassisHeight - bottomControlKeepout;
    }
    readonly property point spindleCenter: Qt.point(
        Math.max(chassisWidth * .64, Math.min(chassisWidth * .69,
            chassisWidth - rightClearance - fullDiameter / 2)) - x,
        Math.max(fullDiameter / 2, Math.min(chassisHeight - y - bottomControlKeepout - fullDiameter / 2,
            chassisHeight * .35 - y)))
    readonly property rect seatedDiscRect: discRectFor(discKind, portableDiameter)
    visible: fullDiameter >= 40

    function fitsPortableDiameter(diameter) {
        return Number.isFinite(diameter) && diameter >= 32 && diameter <= fullDiameter;
    }
    function discRectFor(kind, exactDiameter = 0) {
        const size = kind === "voice-o-graph" ? (fitsVoicePostcard(exactDiameter) ? exactDiameter : 0)
            : kind === "mini-cd"
            ? exactDiameter ? (fitsPortableDiameter(exactDiameter) ? exactDiameter : 0) : miniDiameter
            : ["cd", "dvd", "blu-ray"].includes(kind) ? fullDiameter : 0;
        return Qt.rect(spindleCenter.x - size / 2, spindleCenter.y - size / 2, size, size);
    }

    // Two cutouts in the case, not a round tray under the disc. They remain
    // visible at diagonal tangents when the full-size disc is seated.
    component FingerPocket: Rectangle {
        width: bay.fullDiameter * .202
        height: width
        radius: width / 2
        antialiasing: true
        border.width: 1
        border.color: Qt.alpha(bay.highlight,.34)
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.darker(bay.recess,1.25) }
            GradientStop { position: .24; color: bay.recess }
            GradientStop { position: .78; color: Qt.tint(bay.plastic,Qt.alpha(bay.highlight,.17)) }
            GradientStop { position: 1; color: Qt.tint(bay.plastic,Qt.alpha(bay.highlight,.46)) }
        }
    }
    FingerPocket {
        objectName: "mediaDeckOpticalUpperFingerPocket"
        x: bay.spindleCenter.x + bay.fullDiameter * .376 - width / 2
        y: bay.spindleCenter.y - bay.fullDiameter * .382 - height / 2
    }
    FingerPocket {
        objectName: "mediaDeckOpticalLowerFingerPocket"
        x: bay.spindleCenter.x - bay.fullDiameter * .375 - width / 2
        y: bay.spindleCenter.y + bay.fullDiameter * .374 - height / 2
    }

    // BC-1's irregular black top plate: low left shelf, high raised
    // shoulder, then a short right chamfer ending above the hub.
    Item {
        id: mechanism
        objectName: "mediaDeckOpticalSteppedMechanism"
        readonly property real d: bay.fullDiameter
        x: bay.spindleCenter.x - d * .626
        y: bay.spindleCenter.y - d * .367
        width: d * .775
        height: d * .512
        component HolderContour: Shape {
            id: contour
            property color upper: "#26242a"
            property color middle: "#2b282f"
            property color lower: "#1b191e"
            property color edgeInk: "#0d0b10"
            property real edgeWidth: 1
            width: mechanism.width; height: mechanism.height
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: contour.edgeInk
                strokeWidth: contour.edgeWidth
                joinStyle: ShapePath.RoundJoin
                fillGradient: LinearGradient {
                    x1: 0; y1: 0; x2: mechanism.width * .38; y2: mechanism.height
                    GradientStop { position: 0; color: contour.upper }
                    GradientStop { position: .57; color: contour.middle }
                    GradientStop { position: 1; color: contour.lower }
                }
                startX: mechanism.d * .028; startY: mechanism.height
                PathLine { x: 0; y: mechanism.d * .474 }
                PathLine { x: 0; y: mechanism.d * .242 }
                PathLine { x: mechanism.d * .097; y: mechanism.d * .143 }
                PathLine { x: mechanism.d * .327; y: mechanism.d * .143 }
                PathLine { x: mechanism.d * .327; y: mechanism.d * .013 }
                PathQuad { x: mechanism.d * .342; y: 0; controlX: mechanism.d * .330; controlY: 0 }
                PathLine { x: mechanism.d * .565; y: 0 }
                PathLine { x: mechanism.d * .681; y: mechanism.d * .113 }
                PathLine { x: mechanism.d * .681; y: mechanism.d * .224 }
                PathLine { x: mechanism.width; y: mechanism.d * .361 }
                PathLine { x: mechanism.d * .675; y: mechanism.height }
                PathLine { x: mechanism.d * .028; y: mechanism.height }
            }
        }
        // The outline is cut into the housing; the broad matte insert sits
        // proud within that cut. The second contour is the actual sidewall.
        HolderContour {
            objectName: "mediaDeckOpticalPickupCut"
            x: -.75; y: 1.8
            edgeWidth: 3.1
            edgeInk: "#130f16"
            upper: "#17131a"; middle: "#1b171e"; lower: "#3d3442"
        }
        HolderContour {
            objectName: "mediaDeckOpticalPickupSidewall"
            x: -1.15; y: 1.5
            edgeInk: "#1a141d"
            upper: "#463e4a"; middle: "#2a242e"; lower: "#141117"
        }
        HolderContour {
            objectName: "mediaDeckOpticalPickupRaisedFace"
            y: -.7
            edgeInk: "#251f2a"
            upper: "#35323a"; middle: "#2b282f"; lower: "#201d24"
        }
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillColor: "transparent"
                strokeColor: "#504857"
                strokeWidth: .95
                joinStyle: ShapePath.RoundJoin
                startX: .45; startY: mechanism.d * .253
                PathLine { x: .45; y: mechanism.d * .468 }
                PathLine { x: mechanism.d * .031; y: mechanism.height - .6 }
            }
            ShapePath {
                fillColor: "transparent"
                strokeColor: "#5b535f"
                strokeWidth: .85
                startX: mechanism.d * .568; startY: mechanism.d * .009
                PathLine { x: mechanism.d * .680; y: mechanism.d * .113 }
            }
        }
        Rectangle {
            id: slot
            objectName: "mediaDeckOpticalPickupAperture"
            x: mechanism.d * .029; y: mechanism.d * .332
            width: mechanism.d * .480; height: Math.max(3,mechanism.d * .071)
            color: "#0a0d14"
            border.width: 1
            border.color: "#41414b"
            gradient: Gradient {
                GradientStop { position: 0; color: "#080a11" }
                GradientStop { position: .34; color: "#0f1420" }
                GradientStop { position: 1; color: "#1b202a" }
            }
            Rectangle {
                objectName: "mediaDeckOpticalPickupGuideRail"
                x: 3; y: parent.height - 2
                width: Math.max(0,parent.width - 6); height: .74
                color: "#5e606a"
            }
            Rectangle {
                x: 3; y: 2
                width: Math.max(0,parent.width * .65); height: .72
                color: "#303743"
            }
            Rectangle {
                objectName: "mediaDeckOpticalLensCarriage"
                x: parent.width * .63
                width: parent.width * .26; height: parent.height - 3
                anchors.verticalCenter: parent.verticalCenter
                radius: 1
                border.width: .76
                border.color: "#62636d"
                gradient: Gradient {
                    GradientStop { position: 0; color: "#4a4a55" }
                    GradientStop { position: .56; color: "#32343e" }
                    GradientStop { position: 1; color: "#262630" }
                }
                Rectangle {
                    x: 2; anchors.verticalCenter: parent.verticalCenter
                    width: 2.5; height: 1.4; radius: .3
                    color: "#8a8378"
                }
                Rectangle {
                    x: parent.width - 4; anchors.verticalCenter: parent.verticalCenter
                    width: 1.6; height: 2.5; radius: .3
                    color: "#171924"
                }
                Rectangle {
                    objectName: "mediaDeckOpticalPickupLens"
                    anchors.centerIn: parent
                    width: Math.max(3,parent.height * .79); height: width
                    radius: width / 2
                    color: "#182333"
                    border.width: .8
                    border.color: "#8c8e9e"
                    Rectangle {
                        x: parent.width * .30; y: parent.height * .24
                        width: parent.width * .29; height: width; radius: width/2
                        color: "#838c9a"
                    }
                }
            }
        }
    }

    Rectangle {
        objectName: "mediaDeckOpticalSpindleLanding"
        width: bay.fullDiameter * .286; height: width
        x: bay.spindleCenter.x - width / 2; y: bay.spindleCenter.y - height / 2
        radius: width / 2
        antialiasing: true
        color: "#18151b"
        border.width: 1.5
        border.color: "#08070a"
        Rectangle {
            anchors.fill: parent; anchors.margins: 3
            radius: width / 2; color: "transparent"
            border.width: 1; border.color: "#403a44"
        }
    }

    Loader {
        id: seatedLip
        objectName: "mediaDeckOpticalUndersideLip"
        // The platter and label spin; the underside remains the lower edge
        // in room coordinates, not a dark decal carried around by the motor.
        active: discPlane.status === Loader.Ready && discPlane.item !== null
            && (discPlane.item.status === undefined || discPlane.item.status === Image.Ready)
        x: bay.seatedDiscRect.x; y: bay.seatedDiscRect.y
        width: bay.seatedDiscRect.width; height: bay.seatedDiscRect.height
        sourceComponent: MediaDiscUndersideLip {}
    }

    // One scene transform for both moving parts. The loader, center hole
    // and hub keep their normal local frames; the case and controls are
    // outside the rotating group and do not depend on its angle.
    Item {
        objectName: "mediaDeckOpticalRotor"
        anchors.fill: parent
        transform: Rotation {
            origin.x: bay.spindleCenter.x
            origin.y: bay.spindleCenter.y
            angle: bay.discKind === "voice-o-graph" ? 0 : bay.displayedAngle
        }
        Loader {
            id: discPlane
            objectName: "mediaDeckOpticalArtworkPlane"
            active: bay.visible && !!bay.discArtwork && bay.seatedDiscRect.width > 0
            x: bay.seatedDiscRect.x; y: bay.seatedDiscRect.y
            width: bay.seatedDiscRect.width; height: bay.seatedDiscRect.height
            sourceComponent: bay.discArtwork
            onLoaded: if ("undersideLipEnabled" in item) item.undersideLipEnabled = false
        }

        Rectangle {
            objectName: "mediaDeckOpticalCenterSpindle"
            x: bay.spindleCenter.x - width / 2
            y: bay.spindleCenter.y - height / 2
            width: bay.outerHubDiameter; height: width
            // The moving lock-ring slides into the well; the artwork then
            // occludes it. The pilot pin does not travel with this tier.
            scale: 1 - .14 * bay.hubRetract
            opacity: 1 - bay.hubRetract
            z: bay.hubRetract < .88 ? 1 : -1
            radius: width / 2
            border.width: 1
            border.color: "#625668"
            gradient: Gradient {
                GradientStop { position: 0; color: "#47434b" }
                GradientStop { position: .49; color: "#29262d" }
                GradientStop { position: 1; color: "#0c0a10" }
            }
            Repeater {
                model: 3
                delegate: Item {
                    required property int index
                    anchors.fill: parent
                    rotation: 120 * index
                    Rectangle {
                        objectName: "mediaDeckOpticalRetentionRelief" + index
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: parent.height * .10
                        width: Math.max(2,parent.width * .22)
                        height: Math.max(2,parent.width * .22)
                        radius: width / 3
                        color: "#17131a"
                        border.width: .5; border.color: "#514a56"
                        Rectangle {
                            objectName: "mediaDeckOpticalRetentionCatch" + index
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: .28
                            width: parent.width * .58; height: parent.height * .60
                            radius: width * .24
                            gradient: Gradient {
                                GradientStop { position: 0; color: "#a19ca6" }
                                GradientStop { position: .48; color: "#797481" }
                                GradientStop { position: 1; color: "#4c4754" }
                            }
                        }
                    }
                }
            }
        }
        Rectangle {
            objectName: "mediaDeckOpticalNarrowPin"
            x: bay.spindleCenter.x - width / 2; y: bay.spindleCenter.y - height / 2
            width: bay.centerPinDiameter; height: width
            radius: width / 2
            color: "#09080b"
            border.width: bay.hubRetract * .7
            border.color: "#81788a"
            z: 2
        }
    }
}
