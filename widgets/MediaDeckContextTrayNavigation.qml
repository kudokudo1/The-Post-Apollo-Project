import QtQuick
import "MediaDeckBackLegend.js" as BackLegend
import "../components"
import "../components/PrismArtwork.js" as PrismArtwork

// Same input components and molded face family as Hi-Fi, scoped only to
// the active tray page. It never forwards navigation to the media browser.
Item {
    id: pad
    objectName: "mediaDeckContextNavigator"
    required property var material
    property Item page: null
    signal back()
    property bool beamContextTools: false
    property bool beamPrismAvailable: false
    property bool beamTesseractAvailable: false
    signal beamToolRequested(string kind)
    function invokeBeamTool(kind) {
        if (!enabled || !beamContextTools || compassOpen) return;
        if ((kind === "prism" && beamPrismAvailable) || (kind === "tesseract" && beamTesseractAvailable))
            beamToolRequested(kind);
    }
    function rgb(c) { return [c.r,c.g,c.b]; }
    readonly property var prismPalette: [rgb(Colors.white),rgb(Colors.orange),rgb(Colors.yellow),
        rgb(Colors.green),rgb(Colors.cyan),rgb(Colors.blue),rgb(Colors.purple),rgb(Colors.magenta),rgb(Colors.black)]
    property bool compassOpen: false
    property int compassSelection: -1
    signal toggleCompass()
    signal compassDirection(real horizontal, real vertical)
    signal compassConfirm()
    function confirm() {
        if (compassOpen) compassConfirm();
        else page?.trayConfirm();
    }
    property bool backAvailable: false
    property real ownerSizeTick: -1
    property bool ownerSizeAvailable: false
    signal sizeTickRequested(int tick)
    readonly property int minimumWidth: 177
    readonly property int sizeLane: 44
    readonly property int addedSizeTrackDepth: 8
    // Register the right-hand pair lower without growing the button bank
    // or putting a key into the SOURCE lane on a shallow tray.
    readonly property int backDrop: Math.max(0, Math.min(24, Math.floor(height - 88)))
    readonly property int viewDrop: Math.round(backDrop * 17 / 24)
    readonly property rect selectCapBounds: rectFor(selectKey, true)
    readonly property real sizeTrackRight: sizeTrack.x + sizeTrack.width
    readonly property bool canConfirm: enabled && (compassOpen ? compassSelection >= 0 : !!page?.traySelectedAction)
    readonly property var inputRects: [rectFor(selectKey, canConfirm), rectFor(backKey, backKey.available),
                                       rectFor(stick, stick.interactive), rectFor(sizeTrack, sizeTrack.enabledSlider),
                                       rectFor(beamX, beamX.available), rectFor(beamY, beamY.available)]
    function rectFor(item, on) {
        if (!on) return Qt.rect(0,0,0,0);
        return Qt.rect(item.x,item.y,item.width * item.scale,item.height * item.scale);
    }
    Keys.onEscapePressed: event => {
        if (backKey.available) pad.back();
        event.accepted = true;
    }

    component TrayFace: ActionButton {
        required property string keyName
        readonly property bool roundKey: keyName === "A" || keyName === "B"
        label: keyName
        circularMoldedFace: roundKey
        beanMoldedFace: !roundKey
        beanFacesLeft: keyName === "Y"
        beanArcAroundNeighbor: beanMoldedFace
        shadeRoundMoldedFace: roundKey
        roundMoldedRimGlow: roundKey
        hideMoldedBottomShadow: true
        deepRoundMoldedSocket: roundKey
        moldedInkStates: true
        moldedSemanticPress: roundKey
        matchMoldedHitShape: true
        redDismissPress: keyName === "B"
        raisedUnavailableMoldedCap: true
        keepAvailableLabelInks: true
        idleContentGlowColor: keyName === "A" ? Colors.omnitrix
            : keyName === "B" ? Colors.red : keyName === "Y" ? Colors.yellow : Colors.cyan
        idleFillColor: roundKey ? Qt.tint(pad.material.base,
            Qt.alpha(keyName === "A" ? Colors.omnitrix : Colors.red, .82)) : pad.material.base
        idleBorderColor: pad.material.edge
        plasticMaterial: ({base:idleFillColor, edge:idleBorderColor,
            highlight:pad.material.highlight, recess:pad.material.recess})
        labelPixelSize: roundKey ? 13 : 11
        activeFocusOnTab: available
    }
    TrayFace {
        id: selectKey; objectName: "mediaDeckContextA"
        keyName:"A"; x: pad.sizeLane + 1; y: 32; width: 50; height: width
        showLabel: false
        MediaDeckActionFaceGlyph {
            objectName: "mediaDeckSelectStarEngraving"
            cap: selectKey
            symbol: "four-point-star"
        }
        available: pad.canConfirm
        Accessible.name: available ? (pad.compassOpen ? "A: open selected tray shortcut" : "A: " + pad.page.traySelectedAction.label) : "A: select a tray action with the stick"
        onClicked: pad.confirm()
        Accessible.onPressAction: if (available) pad.confirm()
        Keys.onReturnPressed: event => { if (!event.isAutoRepeat) pad.confirm(); }
    }
    TrayFace {
        id: backKey; objectName: "mediaDeckContextB"
        keyName:"B"; x: pad.sizeLane + 51; y: 49 + pad.backDrop; width: 33; height: width
        label: BackLegend.glyph
        labelPixelSize: BackLegend.pixelSize(width)
        labelCenterOffsetX: BackLegend.opticalInsetX() - 2
        labelCenterOffsetY: BackLegend.opticalInsetY()
        available: pad.enabled && pad.backAvailable
        Accessible.name: available ? "B: Back one level in the control tray" : "B: No deeper tray page to leave"
        onClicked: pad.back()
        Accessible.onPressAction: if (available) pad.back()
        Keys.onReturnPressed: event => { if (!event.isAutoRepeat) pad.back(); }
    }
    TrayFace {
        id: beamX
        objectName: "mediaDeckContextX"
        keyName:"X"; x: pad.sizeLane + 5; y: 4; width: 43; height: 25
        showLabel: !pad.beamContextTools
        available: pad.enabled && pad.beamContextTools && !pad.compassOpen && pad.beamPrismAvailable
        Accessible.name: pad.beamContextTools ? "X: contextual Prism" : "X: unassigned in the control tray"
        onClicked: pad.invokeBeamTool("prism")
        Accessible.onPressAction: pad.invokeBeamTool("prism")
        Canvas {
            objectName: "mediaDeckBeamPrismArtwork"
            anchors.centerIn: parent
            width: 16; height: 16
            visible: pad.beamContextTools
            opacity: beamX.available ? 1 : .43
            onAvailableChanged: if (available) requestPaint()
            onVisibleChanged: if (visible) requestPaint()
            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                PrismArtwork.paintHardwareLine(ctx,width,height,pad.prismPalette);
            }
        }
    }
    TrayFace {
        id: beamY
        objectName: "mediaDeckContextY"
        keyName:"Y"; x: pad.sizeLane + 54; y: 5 + pad.viewDrop; width: 27; height: 40
        showLabel: !pad.beamContextTools
        available: pad.enabled && pad.beamContextTools && !pad.compassOpen && pad.beamTesseractAvailable
        Accessible.name: pad.beamContextTools ? "Y: contextual Tesseract" : "Y: unassigned in the control tray"
        onClicked: pad.invokeBeamTool("tesseract")
        Accessible.onPressAction: pad.invokeBeamTool("tesseract")
        Canvas {
            objectName: "mediaDeckBeamTesseractArtwork"
            anchors.centerIn: parent
            width: 17; height: 17
            visible: pad.beamContextTools
            opacity: beamY.available ? 1 : .43
            readonly property color cutShadow: pad.material.recess
            readonly property color cutLip: beamY.pressed ? Colors.magenta : beamY.hovered ? Colors.yellow
                : Qt.lighter(pad.material.highlight,1.25)
            onCutShadowChanged: requestPaint()
            onCutLipChanged: requestPaint()
            onAvailableChanged: if (available) requestPaint()
            onVisibleChanged: if (visible) requestPaint()
            onPaint: {
                // Wire contours from the canonical cube-v14a mark. The
                // little engraving omits its filled panels and outer arrows.
                const ctx = getContext("2d");
                const vertices=[[8.617314,18.5],[32,5],[55.382686,18.5],
                    [55.382686,45.5],[32,59],[8.617314,45.5],[32,32],
                    [20.774221,23.414387],[34.734698,17.815964],[43.252183,29.481440],
                    [41.176227,39.695468],[27.215751,45.293891],[18.698265,33.628415],[29.291707,35.079863]];
                const edges=[[0,1],[1,2],[2,3],[3,4],[4,5],[5,0],[0,6],[2,6],[4,6],
                    [7,8],[8,9],[9,10],[10,11],[11,12],[12,7],[7,13],[9,13],[11,13],
                    [0,7],[1,8],[2,9],[3,10],[4,11],[5,12],[6,13]];
                ctx.reset();
                ctx.lineCap="round";
                ctx.lineJoin="round";
                function trace(offset) {
                    ctx.beginPath();
                    for(const edge of edges) {
                        const p=vertices[edge[0]], q=vertices[edge[1]];
                        ctx.moveTo(.7+p[0]*.245,.6+p[1]*.245+offset);
                        ctx.lineTo(.7+q[0]*.245,.6+q[1]*.245+offset);
                    }
                }
                trace(-.20); ctx.lineWidth=1.30; ctx.strokeStyle=cutShadow; ctx.stroke();
                trace(.36); ctx.lineWidth=.59; ctx.strokeStyle=cutLip; ctx.stroke();
            }
        }
    }
    GohuText {
        x: sizeTrack.x; y: 1
        width: sizeTrack.width
        text: "SIZE"
        color: sizeTrack.enabledSlider ? Colors.magenta : pad.material.highlight
        horizontalAlignment: Text.AlignHCenter
        font.pixelSize: 7
    }
    SelectorSlider {
        id: sizeTrack
        objectName: "mediaDeckControlTraySizeTrack"
        x: 3
        y: 12
        width: 37
        height: Math.max(0, pad.height - 17)
        selectorProfile: "step"
        minimumValue: 0
        maximumValue: 100
        valueStep: 1
        currentValue: Math.max(0, pad.ownerSizeTick)
        enabledSlider: pad.enabled && pad.ownerSizeAvailable && validStepDomain
        responsiveHardware: true
        responsiveThumbMinLength: 34
        energizedValueFill: true
        compactVerticalStep: true
        compactVerticalRailInset: 5
        insetPlastic: Object.assign({}, pad.material, {shallowSliderBevel:true,
            deeperInnerCornerFacets:true, solidUnpowered:true, unpoweredGrayWash:.10})
        accentColor: Colors.magenta
        frameGlowColor: Colors.magenta
        valueFillColor: Colors.magenta
        handleGlowColor: Colors.magenta
        handleColor: Colors.joystickFaceGray
        facetedJoystickGrip: true
        focusBorderColor: Colors.magenta
        Accessible.name: "Hi-Fi size"
        onValueRequested: value => {
            if (enabledSlider) pad.sizeTickRequested(Math.round(value));
        }
    }
    SelectorJoystick {
        id: stick
        objectName: "mediaDeckContextThumbstick"
        // Render the same mechanism at a bounded scale, including its hit
        // shape, so the glass and row above remain at their original size.
        width: 136; height: 160
        // Match the normal joystick dimensions and only reduce them at
        // narrower widths, where the added key depth needs breathing room.
        scale: Math.min(.70, (pad.height - pad.addedSizeTrackDepth) / height,
            (pad.width - 113 - Math.max(0, 204 - pad.width) * .55) / width)
        transformOrigin: Item.TopLeft
        x: pad.width - width * scale
        y: Math.max(0, sizeTrack.y + sizeTrack.height - height * scale)
        interactive: pad.enabled
        distinctAlternateSelection: true
        onAlternateSelectionRequested: pad.toggleCompass()
        exposedGrabOutline: true
        focusedKeyFeedback: true
        litAtRest: true
        hoverColor: Colors.cyan
        idleWashOpacity: VisualLanguage.metalCapIdleWashOpacity
        hoverWashOpacity: VisualLanguage.metalCapActiveWashOpacity
        heldWashOpacity: VisualLanguage.metalCapActiveWashOpacity
        Accessible.name: "Control tray thumbstick: left or right selects an action, up or down scrolls"
        property bool nudged: false
        onDraggingChanged: if (!dragging) nudged = false
        onMoved: (x,y) => {
            // A deliberate short nudge responds at this smaller physical
            // scale, then hands sustained repeat back to SelectorJoystick.
            if (!dragging || nudged || Math.hypot(dragX, dragY) < 23) return;
            nudged = true;
            emittedStep = true;
            if (pad.compassOpen) pad.compassDirection(x,y);
            else if (Math.abs(x) >= Math.abs(y)) pad.page?.trayFocus(Math.sign(x));
            else pad.page?.trayScroll(Math.sign(y));
        }
        onStepped: (horizontal,vertical) => {
            if (pad.compassOpen) { pad.compassDirection(horizontal,vertical); return; }
            if (horizontal) pad.page?.trayFocus(horizontal);
            if (vertical) pad.page?.trayScroll(vertical);
        }
        onRotated: steps => { if (!pad.compassOpen) pad.page?.trayFocus(Math.sign(steps)); }
        onFlicked: (x,y) => { if (!pad.compassOpen && Math.abs(y) > Math.abs(x)) pad.page?.trayScroll(Math.sign(y) * 3); }
        onSelectionRequested: if (pad.canConfirm) pad.confirm()
    }
    GohuText {
        anchors { left: parent.left; bottom: parent.bottom; leftMargin: pad.sizeLane + 4 }
        width: Math.max(0,stick.x - pad.sizeLane - 7)
        text: !pad.compassOpen && pad.page?.traySelectedAction ? "A " + pad.page.traySelectedAction.label.toUpperCase() : ""
        color: Colors.cyan
        font.pixelSize: 7
        elide: Text.ElideRight
    }
}
