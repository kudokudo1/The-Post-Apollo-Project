import QtQuick
import QtQuick.Shapes
import "../components/MediaDeckCelestialStar.js" as CelestialStar
import "../components"

// Exposed spindle presentation only. A caller supplies typed, square disc art;
// it owns pickup/drop and media state. The lens gesture emits an owned seek intent.
Item {
    id: bay
    objectName: "mediaDeckOpticalSpindleBay"
    property color plastic: "#211B29"
    property color edge: "#584363"
    property color highlight: "#907B9D"
    property color recess: "#0B0610"
    property color ink: "#55CFCA"
    property var sceneLight: null
    readonly property real secondaryAngle: Math.atan2(sceneLight?.y ?? -.82,sceneLight?.x ?? .57)
    property string discKind: ""
    property real portableDiameter: 0
    property real hubRetract: 0
    property Component discArtwork
    // Optional same-window host for the existing rotor paint only. Its
    // coordinates are identical to this bay; the case and controls remain
    // clipped to their original reveal and ownership stays here.
    property Item rotorUnderlapHost: null
    property string scrubTicket: ""
    property real scrubDuration: 0
    property real scrubPosition: 0
    signal scrubRequested(string ticket, real fraction)
    readonly property rect scrubRect: carriage.available
        ? Qt.rect(carriage.x,carriage.y,carriage.width,carriage.height) : Qt.rect(0,0,0,0)
    readonly property real indicatedPosition: carriageScrub.pressed && carriageScrub.gestureTicket
        ? carriageScrub.previewFraction * scrubDuration : scrubPosition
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
    property real nominalRulerWidth: chassisWidth
    readonly property real referenceFullDiameter: 195
    readonly property real fullDiameter: Math.max(0, Math.floor(Math.min(referenceFullDiameter,
        nominalRulerWidth * .675, chassisHeight - y - bottomControlKeepout)))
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
    readonly property real pickupLowerEdge: y + mechanism.y + mechanism.height
    readonly property rect seatedDiscRect: discRectFor(discKind, portableDiameter)
    visible: fullDiameter >= 40

    function fitsPortableDiameter(diameter) {
        return Number.isFinite(diameter) && diameter >= 32 && diameter <= fullDiameter;
    }
    function discRectFor(kind, exactDiameter = 0) {
        const size = kind === "voice-o-graph" ? (fitsVoicePostcard(exactDiameter) ? exactDiameter : 0)
            : kind === "mini-cdr" || kind === "data-cdr" ? (fitsPortableDiameter(exactDiameter) ? exactDiameter : 0)
            : kind === "mini-cd"
            ? exactDiameter ? (fitsPortableDiameter(exactDiameter) ? exactDiameter : 0) : miniDiameter
            : ["cd", "dvd", "blu-ray"].includes(kind) ? fullDiameter : 0;
        return Qt.rect(spindleCenter.x - size / 2, spindleCenter.y - size / 2, size, size);
    }

    // Two cutouts in the case, not a round tray under the disc. They remain
    // visible at diagonal tangents when the full-size disc is seated.
    component FingerPocket: Canvas {
        width: bay.fullDiameter * .202
        height: width
        antialiasing: true
        readonly property color faceInk: bay.plastic
        readonly property color wallInk: bay.recess
        readonly property color rimInk: bay.highlight
        readonly property real lampAngle: bay.secondaryAngle
        onLampAngleChanged: requestPaint()
        onFaceInkChanged: requestPaint()
        onWallInkChanged: requestPaint()
        onRimInkChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onAvailableChanged: if (available) requestPaint()
        onPaint: {
            const c=getContext("2d"); c.reset();
            const cx=width/2,cy=height/2,r=Math.min(cx,cy);
            if (r<3) return;
            // A concave well: the high wall is dark near the upper-right
            // lamp, with a broad, soft transition to the opposite face.
            c.save();
            c.beginPath(); c.arc(cx,cy,r-.5,0,Math.PI*2); c.clip();
            const lx=Math.cos(lampAngle),ly=Math.sin(lampAngle);
            const cavity=c.createLinearGradient(cx+r*lx,cy+r*ly,cx-r*lx,cy-r*ly);
            cavity.addColorStop(0,Qt.darker(wallInk,1.45));
            cavity.addColorStop(.39,wallInk);
            cavity.addColorStop(.73,Qt.tint(faceInk,Qt.alpha(wallInk,.32)));
            cavity.addColorStop(1,Qt.tint(faceInk,Qt.alpha(rimInk,.25)));
            c.fillStyle=cavity; c.fillRect(0,0,width,height);
            const shading=c.createRadialGradient(cx+r*.66*lx,cy+r*.66*ly,0,cx+r*.66*lx,cy+r*.66*ly,r*1.35);
            shading.addColorStop(0,Qt.alpha(Colors.black,.48));
            shading.addColorStop(.54,Qt.alpha(Colors.black,.22));
            shading.addColorStop(1,"transparent");
            c.fillStyle=shading;c.fillRect(0,0,width,height);
            c.restore();
            // Two distinct directional edge catches, never a full outline.
            // The dark wall is inset; the white glint sits on the outer lip.
            function lip(rad,angle,ink,strength,lineWidth) {
                const n=64,step=Math.PI*2/n;
                c.lineWidth=lineWidth;
                for (let i=0;i<n;i++) {
                    const theta=(i+.5)*step;
                    const light=Math.pow(Math.max(0,Math.cos(theta-angle)),1.7);
                    if (light<.025) continue;
                    c.strokeStyle=Qt.alpha(ink,strength*light);
                    c.beginPath();c.arc(cx,cy,rad,i*step,(i+1.08)*step);c.stroke();
                }
            }
            lip(r-1.7,lampAngle,"#08030c",.92,1.3);
            lip(r-.65,lampAngle+Math.PI,Qt.tint(Colors.white,Qt.alpha(rimInk,.18)),.77,1.05);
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

    // Raised fixed pickup frame. The fitted cover and rail carrier sit
    // inside this contour and are separate from the spindle's moving tiers.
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
            upper: "#332e38"; middle: "#26222b"; lower: "#1f1b25"
        }
        // The cover and guide rails sit above a molded inner floor. The
        // floor remains visible in their seams rather than exposing the deck.
        Shape {
            objectName: "mediaDeckOpticalPickupSeamFloor"
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: "#17141d"; strokeWidth: .85
                joinStyle: ShapePath.RoundJoin
                fillGradient: LinearGradient {
                    x1: 0; y1: mechanism.d*.180; x2: 0; y2: mechanism.d*.473
                    GradientStop { position: 0; color: "#24202a" }
                    GradientStop { position: .48; color: "#191620" }
                    GradientStop { position: 1; color: "#24202a" }
                }
                startX: mechanism.d*.015; startY: mechanism.d*.258
                PathLine { x: mechanism.d*.109; y: mechanism.d*.164 }
                PathLine { x: mechanism.d*.340; y: mechanism.d*.164 }
                PathLine { x: mechanism.d*.350; y: mechanism.d*.042 }
                PathLine { x: mechanism.d*.542; y: mechanism.d*.042 }
                PathLine { x: mechanism.d*.664; y: mechanism.d*.133 }
                PathLine { x: mechanism.d*.663; y: mechanism.d*.218 }
                PathLine { x: mechanism.d*.722; y: mechanism.d*.337 }
                PathLine { x: mechanism.d*.651; y: mechanism.d*.465 }
                PathLine { x: mechanism.d*.053; y: mechanism.d*.465 }
                PathLine { x: mechanism.d*.015; y: mechanism.d*.421 }
                PathLine { x: mechanism.d*.015; y: mechanism.d*.258 }
            }
        }
        Shape {
            objectName: "mediaDeckOpticalPickupShield"
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: "#14111a"; strokeWidth: 1.15
                joinStyle: ShapePath.RoundJoin
                fillGradient: LinearGradient {
                    x1: 0; y1: mechanism.d*.040; x2: mechanism.d*.25; y2: mechanism.d*.31
                    GradientStop { position: 0; color: "#5d5663" }
                    GradientStop { position: .47; color: "#433c49" }
                    GradientStop { position: 1; color: "#302a38" }
                }
                startX: mechanism.d*.356; startY: mechanism.d*.020
                PathLine { x: mechanism.d*.548; y: mechanism.d*.020 }
                PathLine { x: mechanism.d*.650; y: mechanism.d*.122 }
                PathLine { x: mechanism.d*.650; y: mechanism.d*.190 }
                PathLine { x: mechanism.d*.592; y: mechanism.d*.244 }
                PathLine { x: mechanism.d*.390; y: mechanism.d*.244 }
                PathLine { x: mechanism.d*.352; y: mechanism.d*.275 }
                PathLine { x: mechanism.d*.117; y: mechanism.d*.275 }
                PathLine { x: mechanism.d*.083; y: mechanism.d*.242 }
                PathLine { x: mechanism.d*.122; y: mechanism.d*.190 }
                PathLine { x: mechanism.d*.320; y: mechanism.d*.190 }
                PathLine { x: mechanism.d*.356; y: mechanism.d*.160 }
                PathLine { x: mechanism.d*.356; y: mechanism.d*.020 }
            }
            ShapePath {
                strokeColor: "#766979"; strokeWidth: .75; fillColor: "transparent"
                startX: mechanism.d*.360; startY: mechanism.d*.027
                PathLine { x: mechanism.d*.545; y: mechanism.d*.027 }
                PathLine { x: mechanism.d*.643; y: mechanism.d*.124 }
            }
            ShapePath {
                strokeColor: "#554b5d"; strokeWidth: .8; fillColor: "transparent"
                startX: mechanism.d*.125; startY: mechanism.d*.197
                PathLine { x: mechanism.d*.322; y: mechanism.d*.197 }
                PathLine { x: mechanism.d*.355; y: mechanism.d*.173 }
            }
        }
        Shape {
            objectName: "mediaDeckOpticalRailCarrier"
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: "#0e0d15"; strokeWidth: 1.15
                joinStyle: ShapePath.RoundJoin
                fillGradient: LinearGradient {
                    x1: 0; y1: mechanism.d*.303; x2: 0; y2: mechanism.d*.457
                    GradientStop { position: 0; color: "#514b59" }
                    GradientStop { position: .59; color: "#363342" }
                    GradientStop { position: 1; color: "#23212c" }
                }
                startX: mechanism.d*.019; startY: mechanism.d*.304
                PathLine { x: mechanism.d*.482; y: mechanism.d*.304 }
                PathLine { x: mechanism.d*.503; y: mechanism.d*.318 }
                PathLine { x: mechanism.d*.551; y: mechanism.d*.318 }
                PathLine { x: mechanism.d*.572; y: mechanism.d*.340 }
                PathLine { x: mechanism.d*.572; y: mechanism.d*.419 }
                PathLine { x: mechanism.d*.521; y: mechanism.d*.454 }
                PathLine { x: mechanism.d*.090; y: mechanism.d*.454 }
                PathLine { x: mechanism.d*.070; y: mechanism.d*.434 }
                PathLine { x: mechanism.d*.019; y: mechanism.d*.434 }
                PathLine { x: mechanism.d*.019; y: mechanism.d*.304 }
            }
            ShapePath {
                fillColor: "transparent"; strokeColor: "#766c7d"; strokeWidth: .75
                startX: mechanism.d*.025; startY: mechanism.d*.310
                PathLine { x: mechanism.d*.478; y: mechanism.d*.310 }
                PathLine { x: mechanism.d*.497; y: mechanism.d*.325 }
            }
        }
        component Mount: Rectangle {
            required property real centerX
            required property real centerY
            width: mechanism.d*.025; height: width
            x: centerX - width/2; y: centerY - height/2
            radius: width/2
            color: "#201c27"
            border.width: .65; border.color: "#746878"
            Rectangle {
                anchors.centerIn: parent
                width: parent.width*.45; height: .55; rotation: -25
                color: "#a498a9"
            }
        }
        component Relief: Rectangle {
            radius: Math.min(width,height)*.31
            color: "#15141c"; border.color: "#433e48"; border.width: .65
            Rectangle {
                x: .65; y: .8
                width: Math.max(.45,parent.width*.25); height: Math.max(.8,parent.height-1.7)
                radius: width*.4; color: "#0c0b12"
            }
            Rectangle {
                x: .9; y: parent.height-.85
                width: Math.max(.6,parent.width-1.65); height: .48; color: "#6b6170"
            }
        }
        Relief {
            objectName: "mediaDeckOpticalShieldMount"
            x: mechanism.d*.558; y: mechanism.d*.116
            width: mechanism.d*.016; height: mechanism.d*.036
        }
        Relief {
            objectName: "mediaDeckOpticalShieldReliefRight"
            x: mechanism.d*.618; y: mechanism.d*.161
            width: mechanism.d*.015; height: mechanism.d*.046
        }
        Relief {
            objectName: "mediaDeckOpticalShieldKeyway"
            x: mechanism.d*.1065; y: mechanism.d*.161
            width: mechanism.d*.024; height: mechanism.d*.022
            radius: .45
        }
        Relief {
            objectName: "mediaDeckOpticalShieldServiceCut"
            x: mechanism.d*.4865; y: mechanism.d*.158
            width: mechanism.d*.019; height: mechanism.d*.021
            radius: .45
        }
        Mount { objectName: "mediaDeckOpticalRailMount"; centerX: mechanism.d*.137; centerY: mechanism.d*.429 }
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
                startX: mechanism.d * .348; startY: mechanism.d * .008
                PathLine { x: mechanism.d * .563; y: mechanism.d * .008 }
                PathLine { x: mechanism.d * .675; y: mechanism.d * .116 }
                PathLine { x: mechanism.d * .675; y: mechanism.d * .193 }
            }
            ShapePath {
                fillColor: "transparent"; strokeColor: "#5b535f"; strokeWidth: .82
                startX: mechanism.d * .009; startY: mechanism.d * .242
                PathLine { x: mechanism.d * .099; y: mechanism.d * .151 }
                PathLine { x: mechanism.d * .330; y: mechanism.d * .151 }
                PathQuad { x: mechanism.d * .334; y: mechanism.d * .131
                    controlX: mechanism.d * .336; controlY: mechanism.d * .151 }
                PathLine { x: mechanism.d * .334; y: mechanism.d * .020 }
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
                color: "#787987"
            }
            Rectangle {
                x: 3; y: 2
                width: Math.max(0,parent.width - 6); height: .72
                color: "#485160"
            }
            // Three separately fitted surfaces behind the original aperture.
            // This wall ends at the vertical steel hanger, not under the lens.
            Rectangle {
                objectName: "mediaDeckOpticalDarkChannelWall"
                x: 2; y: 2.7; width: Math.max(0,parent.width*.58-2)
                height: Math.max(1,parent.height-5.2)
                gradient: Gradient {
                    GradientStop { position: 0; color: "#111520" }
                    GradientStop { position: .56; color: "#20273a" }
                    GradientStop { position: 1; color: "#1a2130" }
                }
            }
            Item {
                id: carriage
                objectName: "mediaDeckOpticalLensCarriage"
                readonly property real parkedX: slot.width*.595
                readonly property real startX: slot.width*.11
                readonly property bool available: !!bay.scrubTicket && bay.scrubDuration > 0
                // Keep the actionable carriage visible in front of the
                // seated disc. The fixed track and housing remain behind it.
                parent: available ? bay : slot
                z: available ? 4 : 0
                x: !available ? parkedX : mechanism.x + slot.x + startX + (parkedX-startX)
                    * (carriageScrub.pressed && carriageScrub.gestureTicket
                        ? carriageScrub.previewFraction : Math.max(0, Math.min(1,bay.scrubPosition/bay.scrubDuration)))
                y: available ? mechanism.y + slot.y : 0
                width: slot.width*.265; height: slot.height-.8
                Rectangle {
                    anchors { fill: parent; leftMargin: 1; topMargin: 1.05; bottomMargin: .6 }
                    radius: .6
                    border.width: .65; border.color: "#25232c"
                    gradient: Gradient {
                        GradientStop { position: 0; color: "#b7b8c2" }
                        GradientStop { position: .34; color: "#818591" }
                        GradientStop { position: .65; color: "#4b515e" }
                        GradientStop { position: 1; color: "#303641" }
                    }
                }
                Rectangle {
                    objectName: "mediaDeckOpticalPickupUpperHanger"
                    x: .7; y: -1.45
                    width: parent.width*.87; height: Math.max(2,mechanism.d*.017)
                    radius: .65
                    gradient: Gradient {
                        GradientStop { position: 0; color: "#8d8992" }
                        GradientStop { position: .47; color: "#d4d2d4" }
                        GradientStop { position: 1; color: "#625d68" }
                    }
                    Rectangle {
                        anchors.centerIn: parent
                        width: Math.max(1.5,parent.height*.54); height: width; radius: width/2
                        color: "#3e3c45"
                        Rectangle {
                            anchors.centerIn: parent
                            width: parent.width*.63; height: .45
                            rotation: 28; color: "#b1adb5"
                        }
                    }
                }
                Rectangle {
                    x: .9; y: 1.2; width: 1.15; height: Math.max(2,parent.height-2.3)
                    color: "#9e9eaa"
                }
                Rectangle {
                    x: parent.width-1.75; y: 1.2; width: 1.05; height: Math.max(2,parent.height-2.3)
                    color: "#9a9da8"
                }
                Rectangle {
                    objectName: "mediaDeckOpticalPickupLens"
                    anchors.centerIn: parent; anchors.verticalCenterOffset: .95
                    width: Math.max(3,parent.height*.69); height: width
                    radius: width/2; color: "#19222d"
                    border.width: 1; border.color: "#acabb6"
                    Rectangle {
                        anchors.centerIn: parent
                        width: parent.width*.6; height: width; radius: width/2
                        color: "#293841"; border.color: "#637687"; border.width: .55
                    }
                    Rectangle {
                        x: parent.width*.27; y: parent.height*.26
                        width: parent.width*.23; height: width; radius: width/2
                        color: "#a8bcc3"
                    }
                }
                MouseArea {
                    id: carriageScrub
                    objectName: "mediaDeckOpticalCarriageScrub"
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton
                    enabled: !!bay.scrubTicket && bay.scrubDuration > 0
                    cursorShape: enabled ? Qt.SizeHorCursor : Qt.ArrowCursor
                    preventStealing: true
                    property string gestureTicket: ""
                    property real offset: 0
                    property real startingFraction: 0
                    property real previewFraction: 0
                    function update(mx) {
                        if (!gestureTicket || gestureTicket !== bay.scrubTicket) return;
                        const rail = carriage.parkedX - carriage.startX;
                        if (rail <= 0) return;
                        previewFraction = Math.max(0, Math.min(1,
                            (mapToItem(slot,mx,0).x - offset - carriage.startX)/rail));
                    }
                    onPressed: mouse => {
                        if (!enabled) { mouse.accepted = false; return; }
                        offset = mouse.x;
                        previewFraction = Math.max(0, Math.min(1,bay.scrubPosition/bay.scrubDuration));
                        startingFraction = previewFraction;
                        gestureTicket = bay.scrubTicket;
                    }
                    onPositionChanged: mouse => { if (pressed) update(mouse.x); }
                    onReleased: mouse => {
                        const intent = gestureTicket;
                        gestureTicket = "";
                        if (intent && intent === bay.scrubTicket && Math.abs(startingFraction-previewFraction) > .005)
                            bay.scrubRequested(intent,previewFraction);
                    }
                    onCanceled: gestureTicket = ""
                    Connections {
                        target: bay
                        function onScrubTicketChanged() { carriageScrub.gestureTicket = ""; }
                    }
                }
            }
            Rectangle {
                objectName: "mediaDeckOpticalSpindleSideTerminal"
                x: slot.width*.877; y: 1.3
                width: slot.width*.123; height: Math.max(1,slot.height-2.5)
                radius: .5; border.width: .55; border.color: "#17151d"
                gradient: Gradient {
                    GradientStop { position: 0; color: "#42414b" }
                    GradientStop { position: .47; color: "#292731" }
                    GradientStop { position: 1; color: "#14131b" }
                }
                Rectangle {
                    x: .55; y: 1; width: .65; height: parent.height-2
                    color: "#6a6472"
                }
                Rectangle {
                    x: 1; width: Math.max(.65,parent.width-1)
                    y: parent.height-2.15; height: .85; color: "#6d6877"
                }
            }
        }
        GohuText {
            objectName: "mediaDeckOpticalPickupMicroLegend"
            x: mechanism.d*.164; y: mechanism.d*.204
            width: mechanism.d*.268; height: mechanism.d*.035
            text: "CAPTURE PICKUP"
            color: "#918a99"
            font.pixelSize: Math.max(4,Math.floor(mechanism.d*.032))
            elide: Text.ElideRight
        }
        GohuText {
            id: lowerBrand
            objectName: "mediaDeckOpticalLowerBrandText"
            x: mechanism.d*.177; y: mechanism.d*.417
            width: mechanism.d*.278; height: mechanism.d*.037
            text: "Post Apollo"
            color: "#918a99"
            font.pixelSize: Math.max(4,Math.floor(mechanism.d*.035))
            elide: Text.ElideRight
        }
        Canvas {
            objectName: "mediaDeckOpticalLowerBrandStar"
            x: lowerBrand.x + lowerBrand.contentWidth + mechanism.d*.016
            y: lowerBrand.y + (lowerBrand.height-height)/2
            width: mechanism.d*.032; height: width
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onAvailableChanged: if (available) requestPaint()
            onPaint: {
                const ctx=getContext("2d");
                ctx.reset();
                const radius=Math.max(0,width/2-.4);
                CelestialStar.fill(ctx,width/2,height/2+.4,radius,"#2b2632");
                CelestialStar.fill(ctx,width/2,height/2,radius,"#91889a");
            }
        }
    }

    // A stationary cast shoulder has an interrupted outer edge at the cut;
    // the landing ahead of it occludes the recessed bottom of the notch.
    Shape {
        id: backing
        objectName: "mediaDeckOpticalStationarySpindleShoulder"
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        readonly property real outerR: bay.fullDiameter*.165
        readonly property real innerR: bay.fullDiameter*.139
        readonly property real cutR: bay.fullDiameter*.144
        function point(r,a) {
            const angle=a*Math.PI/180;
            return Qt.point(bay.spindleCenter.x+r*Math.cos(angle),bay.spindleCenter.y+r*Math.sin(angle));
        }
        ShapePath {
            strokeColor: "#141219"; strokeWidth: 1
            joinStyle: ShapePath.RoundJoin
            fillGradient: LinearGradient {
                x1: bay.spindleCenter.x; y1: bay.spindleCenter.y-backing.outerR
                x2: bay.spindleCenter.x+backing.outerR; y2: bay.spindleCenter.y+backing.outerR
                GradientStop { position: 0; color: "#665d69" }
                GradientStop { position: .52; color: "#3f3844" }
                GradientStop { position: 1; color: "#1e1a23" }
            }
            startX: backing.point(backing.outerR,-77).x
            startY: backing.point(backing.outerR,-77).y
            PathArc { x:backing.point(backing.outerR,-59).x; y:backing.point(backing.outerR,-59).y
                radiusX:backing.outerR; radiusY:backing.outerR }
            PathLine { x:backing.point(backing.cutR,-52).x; y:backing.point(backing.cutR,-52).y }
            PathArc { x:backing.point(backing.cutR,-36).x; y:backing.point(backing.cutR,-36).y
                radiusX:backing.cutR; radiusY:backing.cutR }
            PathLine { x:backing.point(backing.outerR,-30).x; y:backing.point(backing.outerR,-30).y }
            PathArc { x:backing.point(backing.outerR,71).x; y:backing.point(backing.outerR,71).y
                radiusX:backing.outerR; radiusY:backing.outerR }
            PathLine { x:backing.point(backing.innerR,65).x; y:backing.point(backing.innerR,65).y }
            PathArc { x:backing.point(backing.innerR,-74).x; y:backing.point(backing.innerR,-74).y
                radiusX:backing.innerR; radiusY:backing.innerR; direction:PathArc.Counterclockwise }
            PathLine { x:backing.point(backing.outerR,-77).x; y:backing.point(backing.outerR,-77).y }
        }
        ShapePath {
            // A selective catch defines the notch; don't outline the whole wheel.
            strokeColor: "#918591"; strokeWidth: .65; fillColor: "transparent"
            startX: backing.point(backing.outerR-.65,-75).x
            startY: backing.point(backing.outerR-.65,-75).y
            PathArc { x:backing.point(backing.outerR-.65,-59).x; y:backing.point(backing.outerR-.65,-59).y
                radiusX:backing.outerR-.65; radiusY:backing.outerR-.65 }
            PathLine { x:backing.point(backing.cutR-.55,-52).x; y:backing.point(backing.cutR-.55,-52).y }
            PathArc { x:backing.point(backing.cutR-.55,-36).x; y:backing.point(backing.cutR-.55,-36).y
                radiusX:backing.cutR-.55; radiusY:backing.cutR-.55 }
            PathLine { x:backing.point(backing.outerR-.65,-30).x; y:backing.point(backing.outerR-.65,-30).y }
            PathArc { x:backing.point(backing.outerR-.65,-6).x; y:backing.point(backing.outerR-.65,-6).y
                radiusX:backing.outerR-.65; radiusY:backing.outerR-.65 }
        }
    }

    Rectangle {
        objectName: "mediaDeckOpticalSpindleLanding"
        width: bay.fullDiameter * .286; height: width
        x: bay.spindleCenter.x - width / 2; y: bay.spindleCenter.y - height / 2
        radius: width / 2
        antialiasing: true
        color: "#333039"
        border.width: 1.5
        border.color: "#08070a"
        Rectangle {
            anchors.fill: parent; anchors.margins: 3
            radius: width / 2; color: "transparent"
            border.width: 1; border.color: "#68606b"
        }
    }

    Loader {
        id: seatedLip
        objectName: "mediaDeckOpticalUndersideLip"
        parent: bay.rotorUnderlapHost ?? bay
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
        parent: bay.rotorUnderlapHost ?? bay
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

        // Keep the monitor and off-screen lamp in room coordinates while
        // the artwork and spindle rotate. No replacement label, no extra
        // disc geometry, and no pointer surface; noncircular postcards retain
        // their own authored material.
        Loader {
            objectName: "mediaDeckOpticalDiscLight"
            x: discPlane.x; y: discPlane.y
            width: discPlane.width; height: discPlane.height
            rotation: -bay.displayedAngle
            active: discPlane.status===Loader.Ready && discPlane.item!==null
                && (discPlane.item.status===undefined || discPlane.item.status===Image.Ready)
                && bay.discKind!=="voice-o-graph"
            sourceComponent: Canvas {
                readonly property real angle: bay.secondaryAngle
                readonly property bool secondary: !!bay.sceneLight
                onAngleChanged: requestPaint()
                onSecondaryChanged: requestPaint()
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                onAvailableChanged: if (available) requestPaint()
                onPaint: {
                    const c=getContext("2d"); c.reset();
                    const cx=width/2,cy=height/2,r=Math.min(cx,cy);
                    if (r<3) return;
                    c.save();
                    c.beginPath();c.arc(cx,cy,r-.5,0,Math.PI*2);
                    c.moveTo(cx+r*.125,cy);
                    c.arc(cx,cy,r*.125,0,Math.PI*2,true);c.clip();
                    // Strong broad front fill is the primary light. The
                    // existing art already supplies its pigment and diffuse
                    // exposure; this low-opacity finish supplies gloss only.
                    const frontal=c.createRadialGradient(cx,cy,r*.2,cx,cy,r);
                    frontal.addColorStop(0,Qt.rgba(1,1,1,.047));
                    frontal.addColorStop(.67,Qt.rgba(1,1,1,.039));
                    frontal.addColorStop(1,Qt.rgba(1,1,1,.012));
                    c.fillStyle=frontal;c.fillRect(0,0,width,height);
                    if (secondary) {
                        const lx=Math.cos(angle),ly=Math.sin(angle);
                        const sheen=c.createLinearGradient(cx-r*lx,cy-r*ly,cx+r*lx,cy+r*ly);
                        sheen.addColorStop(0,"transparent");
                        sheen.addColorStop(.52,"transparent");
                        sheen.addColorStop(.82,Qt.rgba(.88,.94,1,.025));
                        sheen.addColorStop(1,Qt.rgba(.88,.94,1,.081));
                        c.fillStyle=sheen;c.fillRect(0,0,width,height);
                        c.lineWidth=.65;
                        const step=Math.PI*2/64;
                        for(let i=0;i<64;i++) {
                            const intensity=Math.pow(Math.max(0,Math.cos((i+.5)*step-angle)),2);
                            if(intensity<.03) continue;
                            c.strokeStyle=Qt.rgba(.88,.94,1,.27*intensity);
                            c.beginPath();c.arc(cx,cy,r-1.1,i*step,(i+1.05)*step);c.stroke();
                        }
                    }
                    c.restore();
                }
            }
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
                GradientStop { position: 0; color: "#68636e" }
                GradientStop { position: .49; color: "#4b4650" }
                GradientStop { position: 1; color: "#24212b" }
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
            // The black seat does not travel with the outer locking
            // collar; a separate-looking silver center is its fixed tip.
            color: "#09080b"
            border.width: bay.hubRetract * .7
            border.color: "#81788a"
            z: 2
            Rectangle {
                objectName: "mediaDeckOpticalMetalPilotTip"
                anchors.centerIn: parent
                width: parent.width*.63; height: width
                radius: width/2
                border.width: .4; border.color: "#6d6575"
                gradient: Gradient {
                    GradientStop { position: 0; color: "#c6c2cd" }
                    GradientStop { position: .48; color: "#97919f" }
                    GradientStop { position: 1; color: "#625b6c" }
                }
            }
        }
    }
}
