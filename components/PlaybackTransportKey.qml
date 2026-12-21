import QtQuick
import QtQuick.Shapes
import QtQuick.Effects

// Visual switch only. Mini Forest and Hi-Fi keep their own action custody.
DeckButton {
    id: key
    property string symbol: "play"
    property color symbolInk: symbol === "play" ? Colors.green : Colors.white
    property var compactMaterial: null
    property color compactCapColor: compactMaterial?.base ?? "transparent"
    property color compactInnerEdgeHighlight: "transparent"
    property bool deeperCompactGlyph: false
    property string compactSeekBadge: ""
    property bool compactSeekBadgeLeading: false
    property real compactGlyphVerticalOffset: 0
    property color compactSeekAccentInk: "transparent"
    property color compactSeekAccentGlow: "transparent"
    readonly property bool compactSeekAccented: compactSeekBadge.length > 0 && compactSeekAccentGlow.a > 0
    readonly property int compactBadgeOffset: compactSeekBadgeLeading ? -11 : 11
    // Hi-Fi-only illuminated keys. Other compact users retain their paint.
    property bool compactStateSpill: false
    // Optional readiness lamp. A passive observer must not make the cap
    // blink off, even when the owner temporarily gates the physical input.
    property bool compactReadyCue: false
    readonly property bool compactPaintPowered: available || compactReadyCue
    readonly property bool compactUnpowered: compactStateSpill && !compactPaintPowered
    readonly property bool readyBreathing: visible && compactReadyCue && restingAccent
    property real readyGlow: 1
    SequentialAnimation {
        running: key.readyBreathing
        loops: Animation.Infinite
        NumberAnimation { target: key; property: "readyGlow"; from: 1; to: 0.70; duration: 900; easing.type: Easing.InOutSine }
        NumberAnimation { target: key; property: "readyGlow"; from: 0.70; to: 1; duration: 900; easing.type: Easing.InOutSine }
    }
    readonly property color unavailableInkFloor: Colors.black
    readonly property color unavailableInkWall: "#040207"
    property bool compactBrushedMetal: false
    property bool compactFlatMetal: false
    property bool compactCircular: false
    property int compactCircularCapInset: 3
    property var compactSceneLight: null
    // Gain on the broad face only; keep direction, edge and shadow independent.
    property real compactSceneFaceLight: 0.54
    property bool compactLatched: false
    property bool compactKeyboardPress: false
    property bool compactSmallGlyph: false
    property color compactChannelInk: "transparent"
    property color compactChannelPreviewInk: "transparent"
    readonly property bool compactChannelFeedback: compactChannelInk.a > 0 && compactChannelPreviewInk.a > 0
    readonly property bool compactHeld: pressed || compactKeyboardPress
    readonly property bool compactEngaged: compactHeld || compactLatched
    property bool compactChannelTransportIdle: false
    readonly property bool compactChannelSocketFeedback: compactChannelFeedback && !compactChannelTransportIdle
    readonly property bool compactSpillActive: compactStateSpill && available
        && (hovered || compactEngaged || compactChannelSocketFeedback)
    // Match ActionButton’s molded geometry only on the Hi-Fi transport.
    readonly property int hiFiCapInset: compactCircular ? compactCircularCapInset : 3
    readonly property int hiFiCapRest: Math.min(2, hiFiCapInset)
    readonly property int hiFiCapTravel: 4
    readonly property bool compactTransport: compactMaterial !== null
    readonly property bool restingAccent: compactStateSpill && compactPaintPowered && !hovered && !compactEngaged
        && (symbol === "play" || symbol === "pause" || symbol === "stop" || compactSeekAccented
            || (compactChannelTransportIdle && compactChannelFeedback))
    readonly property color restingAccentInk: symbol === "play" ? Colors.omnitrix
        : symbol === "stop" ? Colors.red : Colors.yellow
    readonly property color restingGlowInk: compactSeekAccented ? compactSeekAccentGlow : restingAccentInk
    readonly property color compactInk: compactUnpowered ? unavailableInkFloor
        : !compactPaintPowered || compactHeld ? Colors.black
        : compactLatched ? Colors.magenta
        : compactChannelInk.a > 0 ? compactChannelInk
        : compactSeekAccented ? compactSeekAccentInk
        : hovered ? Colors.orange : restingAccent ? restingAccentInk : Colors.white
    readonly property color compactRim: compactChannelFeedback && available
        ? (compactHeld ? compactChannelPreviewInk : compactChannelInk)
        : compactEngaged ? Colors.magenta
        : hovered ? (compactStateSpill ? Colors.yellow : Colors.cyan)
        : compactTransport ? compactMaterial.edge : "transparent"

    artwork: Loader {
        anchors.fill: parent
        active: !key.compactTransport
        sourceComponent: MediaTransportGlyph {
            symbol: key.symbol
            ink: key.symbolInk
        }
    }

    alternateFace: compactTransport ? compactHousing : null

    // A short straight 45-degree cut on the physical surface. The
    // inherited rectangular input region and travel are unchanged.
    component HardKeySurface: Item {
        id: hardFace
        property color color: "transparent"
        property real chamfer: 2
        property color edgeInk: "transparent"
        property real edgeWidth: 0
        property var sceneLight: null
        LinearGradient {
            id: angledFill
            x1: hardFace.width * (0.5 + (hardFace.sceneLight?.x ?? 0) * 0.64)
            y1: hardFace.height * (0.5 + (hardFace.sceneLight?.y ?? 0) * 0.53)
            x2: hardFace.width - x1
            y2: hardFace.height - y1
            GradientStop { position: 0; color: hardFace.sceneLight ? Qt.tint(hardFace.color, Qt.alpha(hardFace.sceneLight.ink, 0.24 * key.compactSceneFaceLight)) : hardFace.color }
            GradientStop { position: 0.54; color: hardFace.sceneLight ? Qt.tint(hardFace.color, Qt.alpha(hardFace.sceneLight.ink, 0.08 * (0.55 + 0.45 * key.compactSceneFaceLight))) : hardFace.color }
            GradientStop { position: 1; color: Qt.darker(hardFace.color, 1.09) }
        }
        Rectangle {
            objectName: "mediaDeckTransportCircleFace"
            anchors.fill: parent
            visible: key.compactCircular
            radius: Math.min(width, height) / 2
            antialiasing: true
            color: hardFace.color
            border.color: hardFace.edgeInk
            border.width: hardFace.edgeWidth
        }
        Shape {
            visible: !key.compactCircular
            anchors.fill: parent
            ShapePath {
                id: contour
                startX: r
                startY: e
                strokeColor: hardFace.edgeInk
                strokeWidth: hardFace.edgeWidth > 0 ? hardFace.edgeWidth : -1
                fillColor: hardFace.color
                fillGradient: hardFace.sceneLight ? angledFill : null
                joinStyle: ShapePath.MiterJoin
                readonly property real e: hardFace.edgeWidth / 2
                readonly property real r: Math.min(hardFace.chamfer, hardFace.width / 2, hardFace.height / 2)
                readonly property real w: hardFace.width - e
                readonly property real h: hardFace.height - e
                PathPolyline {
                    path: [Qt.point(contour.r, contour.e), Qt.point(contour.w-contour.r, contour.e),
                           Qt.point(contour.w, contour.r), Qt.point(contour.w, contour.h-contour.r),
                           Qt.point(contour.w-contour.r, contour.h), Qt.point(contour.r, contour.h),
                           Qt.point(contour.e, contour.h-contour.r), Qt.point(contour.e, contour.r),
                           Qt.point(contour.r, contour.e)]
                }
            }
        }
    }

    Component {
        id: compactHousing
        HardKeySurface {
            objectName: "mediaDeckTransportSocket"
            chamfer: 3
            // Socket depth belongs to the housing, not to the action state.
            color: key.compactStateSpill ? Qt.darker(key.compactMaterial.recess, 2.6) : key.compactMaterial.recess
            edgeWidth: 1
            edgeInk: key.compactStateSpill ? Qt.darker(key.compactMaterial.recess, 1.7) : key.compactMaterial.edge
            // Sample only a hard-cut outline behind the solid socket. The
            // glow can spill beyond it without washing the recessed plastic.
            Loader {
                objectName: "mediaDeckTransportRimSpill"
                anchors.fill: parent
                z: -1
                active: key.compactSpillActive && key.visible
                visible: active
                sourceComponent: HardKeySurface {
                    chamfer: 3
                    edgeInk: key.compactRim
                    edgeWidth: 1
                    layer.enabled: true
                    layer.effect: MultiEffect {
                        shadowEnabled: true
                        blurMax: 12
                        shadowBlur: key.compactEngaged ? 0.52 : 0.47
                        shadowColor: key.compactRim
                        shadowOpacity: key.compactEngaged ? 0.57 : key.hovered ? 0.52 : 0.38
                        shadowHorizontalOffset: 0
                        shadowVerticalOffset: 0
                    }
                }
            }
            Rectangle {
                id: socketLip
                objectName: "mediaDeckTransportSocketLip"
                visible: !key.compactCircular
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom
                          leftMargin: 4; rightMargin: 4; bottomMargin: 1 }
                height: 1
                color: key.compactEngaged || key.hovered || (key.compactChannelSocketFeedback && key.available)
                    ? key.compactRim : key.compactMaterial.highlight
                opacity: key.compactStateSpill && !key.compactSpillActive ? 0.28 : 0.58
            }
            // A soft reflection below the existing seam. Only the seam's
            // own ink spills; the cap, icon and larger perimeter stay separate.
            Rectangle {
                id: seamGlow
                objectName: "mediaDeckTransportSocketLipGlow"
                anchors { top: socketLip.bottom; left: socketLip.left; right: socketLip.right
                          leftMargin: -1; rightMargin: -1 }
                height: 4
                radius: 2
                visible: key.compactSpillActive && key.visible && !key.compactCircular
                readonly property color ink: socketLip.color
                readonly property real strength: key.compactEngaged ? 0.24 : 0.21
                gradient: Gradient {
                    GradientStop { position: 0; color: Qt.alpha(seamGlow.ink, seamGlow.strength) }
                    GradientStop { position: 0.45; color: Qt.alpha(seamGlow.ink, seamGlow.strength * 0.42) }
                    GradientStop { position: 1; color: Qt.alpha(seamGlow.ink, 0) }
                }
            }
            HardKeySurface {
                // The same cut wall shows around either cap; availability changes only the key.
                objectName: "mediaDeckTransportSocketWall"
                visible: key.compactStateSpill && !key.compactCircular
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 2 }
                height: 4
                chamfer: 2
                color: key.unavailableInkWall
            }
            Loader {
                active: !!key.compactSceneLight
                anchors.fill: parent
                sourceComponent: Item {
                    objectName: "mediaDeckPlayContactShadow"
                    readonly property real projection: key.compactEngaged ? 0.35 : 1
                    // Shared light vector: cast down-left as the cap lifts away.
                    HardKeySurface {
                        x: movingCap.x - (key.compactSceneLight?.x ?? 0) * 3 * parent.projection
                        y: movingCap.y - (key.compactSceneLight?.y ?? 0) * 3 * parent.projection
                        width: movingCap.width + 0.8
                        height: movingCap.height + 0.5
                        color: Qt.rgba(0.03, 0.013, 0.037, 0.33 * parent.projection)
                    }
                    HardKeySurface {
                        x: movingCap.x - (key.compactSceneLight?.x ?? 0) * 1.6 * parent.projection
                        y: movingCap.y - (key.compactSceneLight?.y ?? 0) * 1.6 * parent.projection
                        width: movingCap.width
                        height: movingCap.height
                        color: Qt.rgba(0.025, 0.008, 0.03, 0.53)
                    }
                }
            }
            HardKeySurface {
                id: movingCap
                objectName: "mediaDeckTransportInsetCap"
                sceneLight: key.compactSceneLight
                x: key.compactStateSpill ? key.hiFiCapInset : 2
                y: key.compactStateSpill ? key.hiFiCapRest + (key.compactEngaged ? key.hiFiCapTravel : 0)
                    : key.compactEngaged ? 3 : 2
                width: parent.width - 2 * x
                height: key.compactCircular ? width
                    : Math.max(0, parent.height - (key.compactStateSpill ? 7 : 4))
                chamfer: 2
                color: key.compactCapColor
                edgeWidth: 1
                edgeInk: key.compactRim
                Loader {
                    anchors.fill: parent
                    anchors.margins: 2
                    active: !key.compactBrushedMetal
                    sourceComponent: PlasticGrain {
                        strength: key.compactMaterial.grain.strength
                        density: key.compactMaterial.grain.density
                        mottleStrength: key.compactMaterial.grain.mottle
                    }
                }
                Loader {
                    anchors.fill: parent
                    anchors.margins: 2
                    active: key.compactBrushedMetal
                    sourceComponent: Canvas {
                        objectName: "mediaDeckTransportBrushedCap"
                        readonly property color metal: key.compactCapColor
                        readonly property bool engaged: key.compactEngaged
                        readonly property bool hovered: key.hovered
                        onMetalChanged: requestPaint()
                        onEngagedChanged: requestPaint()
                        onHoveredChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()
                        onAvailableChanged: if (available) requestPaint()
                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.reset();
                            if (width < 2 || height < 2) return;
                            if (key.compactCircular) {
                                ctx.beginPath();
                                ctx.arc(width / 2, height / 2, Math.min(width, height) / 2, 0, 2 * Math.PI);
                                ctx.clip();
                            }
                            function shine(amount) {
                                return Qt.tint(metal, Qt.rgba(0.66, 0.59, 0.72, amount));
                            }
                            const sheen = ctx.createLinearGradient(0, 0, width * 0.30, height);
                            sheen.addColorStop(0, shine(engaged ? 0.05 : hovered ? 0.18 : 0.13));
                            sheen.addColorStop(0.15, shine(engaged ? 0.02 : 0.07));
                            sheen.addColorStop(0.82, shine(engaged ? 0 : 0.03));
                            sheen.addColorStop(1, shine(engaged ? 0.02 : 0.09));
                            ctx.fillStyle = key.compactFlatMetal ? shine(0.08) : sheen;
                            ctx.fillRect(0, 0, width, height);
                            for (let y = 2; y < height - 1; y += 2) {
                                ctx.fillStyle = Qt.rgba(0.94, 0.92, 1, (y * 17 % 43) / 650);
                                ctx.fillRect(1, y, width - 2, 1);
                            }
                        }
                    }
                }
                // Partial inside bevel, painted onto the traveling cap.
                // Neither edge wraps the cap or belongs to the state lights.
                Repeater {
                    model: !key.compactCircular && key.compactInnerEdgeHighlight.a > 0 ? 2 : 0
                    Rectangle {
                        required property int index
                        readonly property bool lightSide: index === 1
                        objectName: lightSide ? "mediaDeckCapRightHighlight" : "mediaDeckCapLeftShadow"
                        readonly property color bevelInk: lightSide ? key.compactInnerEdgeHighlight : Colors.black
                        x: lightSide ? parent.width - 3 : 2
                        y: lightSide ? 4 : Math.ceil(parent.height / 2)
                        width: 1
                        height: Math.max(0, Math.floor(parent.height / 2) - 4)
                        gradient: Gradient {
                            GradientStop { position: 0.00; color: Qt.alpha(bevelInk, lightSide ? 0.58 : 0) }
                            GradientStop { position: lightSide ? 0.55 : 0.45; color: Qt.alpha(bevelInk, 0.43) }
                            GradientStop { position: 1.00; color: Qt.alpha(bevelInk, lightSide ? 0 : 0.58) }
                        }
                    }
                }
                Rectangle {
                    visible: !key.compactCircular
                    x: 4; y: 3; width: parent.width - 8; height: 1
                    color: key.compactEngaged ? Colors.magenta : key.compactMaterial.highlight
                    opacity: key.compactEngaged ? (key.compactStateSpill ? 0.45 : 0.30) : 0.60
                }
                Rectangle {
                    objectName: "mediaDeckTransportInnerBottomShadow"
                    visible: !key.compactCircular
                    x: 4
                    // Give the engraving an extra half-pixel of breathing room.
                    y: parent.height - (key.compactStateSpill ? 4.5 : 5)
                    width: parent.width - 8
                    height: 2
                    antialiasing: key.compactStateSpill
                    color: key.compactMaterial.recess
                }
                HardKeySurface {
                    objectName: "mediaDeckTransportPressedShade"
                    anchors.fill: parent
                    chamfer: parent.chamfer
                    visible: key.compactEngaged
                    color: Colors.black
                    opacity: 0.34
                }
                Item {
                    id: compactArtwork
                    anchors.fill: parent
                    readonly property real seekBadgeGap: 1.5
                    readonly property rect seekBadgeInk: badgeMetrics.boundingRect(key.compactSeekBadge)
                    readonly property real seekArrowScale: Math.min(compactGlyph.width / 32, compactGlyph.height / 24)
                    // Nearest painted edge of the actual arrow, rather than
                    // the transparent margins in its 32-unit glyph canvas.
                    readonly property real seekArrowEdge: compactGlyph.x + (compactGlyph.width - 32 * seekArrowScale) / 2
                        + (key.compactSeekBadgeLeading ? 3 * seekArrowScale - compactGlyph.engravedLeftDepth
                                                       : 29 * seekArrowScale + 0.55)
                    FontMetrics { id: badgeMetrics; font: compactBadge.font }
                    MediaTransportGlyph {
                        id: compactGlyph
                        objectName: "mediaDeckTransportGlyph"
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: key.compactGlyphVerticalOffset
                        anchors.horizontalCenterOffset: key.compactSeekBadge ? (key.compactSeekBadgeLeading ? 5 : -5) : 0
                        width: key.compactSmallGlyph ? Math.max(0, Math.min(14, parent.width - 2)) : 27
                        height: key.compactSmallGlyph ? width : 23
                        symbol: key.symbol
                        ink: key.compactInk
                        engravedCut: key.compactUnpowered ? key.unavailableInkWall : Qt.darker(key.compactMaterial.recess, key.deeperCompactGlyph ? 1.60 : 1.30)
                        engravedDepth: key.compactUnpowered ? 2.25 : key.deeperCompactGlyph ? 1.95 : 1.40
                        engravedLeftDepth: key.compactUnpowered ? 1.10 : key.deeperCompactGlyph ? 0.90 : 0.55
                        engravedLip: Qt.alpha(key.compactMaterial.highlight, key.compactUnpowered ? 0.32 : key.available ? 0.65 : 0.90)
                        stopColor: key.compactUnpowered ? key.unavailableInkFloor : key.available ? Colors.red : key.compactMaterial.recess
                    }
                    // Unaccented keys light the glyph here. Accented keys use
                    // the artwork halo below, so no key stacks two idle blurs.
                    Item {
                        // Seek badges sit close enough for a soft falloff to
                        // reach them. End the idle paint before the badge.
                        x: compactBadge.visible && key.compactSeekBadgeLeading ? compactBadge.x + compactBadge.width + 1 : 0
                        width: !compactBadge.visible ? parent.width : key.compactSeekBadgeLeading
                            ? Math.max(0, parent.width - x) : Math.max(0, compactBadge.x - 1)
                        height: parent.height
                        clip: compactBadge.visible
                        z: -1
                        Loader {
                            objectName: "mediaDeckTransportIdleIconGlow"
                            x: compactGlyph.x - parent.x; y: compactGlyph.y
                            width: compactGlyph.width; height: compactGlyph.height
                            active: key.compactStateSpill && key.available && key.visible
                                && !key.hovered && !key.compactEngaged && !key.restingAccent
                            sourceComponent: SafeDropShadow {
                                safeSource: compactGlyph
                                color: compactGlyph.ink
                                radius: VisualLanguage.actionContentGlowRadius
                                samples: VisualLanguage.actionContentGlowSamples
                                horizontalOffset: 0
                                verticalOffset: 0
                                transparentBorder: true
                                opacity: VisualLanguage.actionContentIdleOpacity
                            }
                        }
                    }
                    Repeater {
                        model: key.compactUnpowered && key.compactSeekBadge.length > 0 ? 2 : 0
                        delegate: GohuText {
                            required property int index
                            anchors.verticalCenter: parent.verticalCenter
                            x: compactBadge.x + (index === 0 ? -1 : 0.5)
                            anchors.verticalCenterOffset: index === 0 ? 2 : 4
                            text: key.compactSeekBadge
                            textFormat: Text.PlainText
                            font.pixelSize: 8
                            color: index === 0 ? key.unavailableInkWall : Qt.alpha(key.compactMaterial.highlight, 0.32)
                            Accessible.ignored: true
                        }
                    }
                    GohuText {
                        id: compactBadge
                        objectName: "mediaDeckTransportSeekBadge"
                        anchors.verticalCenter: parent.verticalCenter
                        x: !key.compactSeekAccented ? (parent.width - width) / 2 + key.compactBadgeOffset
                            : compactArtwork.seekArrowEdge - compactArtwork.seekBadgeInk.x
                              + (key.compactSeekBadgeLeading ? -compactArtwork.seekBadgeGap - compactArtwork.seekBadgeInk.width
                                                            : compactArtwork.seekBadgeGap)
                        anchors.verticalCenterOffset: 3
                        text: key.compactSeekBadge
                        visible: text.length > 0
                        textFormat: Text.PlainText
                        font.pixelSize: 8
                        color: key.compactInk
                    }
                }
                SafeDropShadow {
                    objectName: "mediaDeckTransportArtworkHalo"
                    anchors.fill: compactArtwork
                    safeSource: compactArtwork
                    requestedVisible: !key.compactUnpowered && (key.compactEngaged || key.hovered || key.restingAccent)
                    color: key.compactChannelFeedback ? key.compactRim
                        : key.restingAccent ? key.restingGlowInk : key.compactEngaged ? Colors.magenta
                        : key.compactSeekAccented ? key.compactSeekAccentGlow
                        : key.compactStateSpill ? Colors.orange : Colors.yellow
                    radius: key.compactStateSpill ? VisualLanguage.actionContentGlowRadius : 5
                    samples: key.compactStateSpill ? VisualLanguage.actionContentGlowSamples : 11
                    horizontalOffset: 0
                    verticalOffset: 0
                    transparentBorder: key.compactStateSpill
                    opacity: !key.compactStateSpill ? 0.65
                        : key.compactEngaged ? VisualLanguage.actionContentPressedOpacity
                        : key.hovered ? VisualLanguage.actionContentHoverOpacity
                        : VisualLanguage.actionContentIdleOpacity * (key.readyBreathing ? key.readyGlow : 1)
                }
            }
        }
    }
}
