import QtQuick
import "MediaDeckSelectCapPalette.js" as SelectCap
import "MediaDeckBackLegend.js" as BackLegend
import "../components"
import "../components/PrismArtwork.js" as PrismArtwork

// Same input components and molded face family as Hi-Fi, scoped only to
// the active tray page. It never forwards navigation to the media browser.
Item {
    id: pad
    objectName: "mediaDeckContextNavigator"
    required property var material
    property color selectCapBase: material.base
    property Item page: null
    property bool rhythmActive: false
    signal rhythmHit(string key)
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
    readonly property string focusedActionKind: !compassOpen ? page?.traySelectedAction?.kind ?? "" : ""
    onPageChanged: page?.trayClearFocus()
    function direction(x, y) {
        if (compassOpen) { compassDirection(x,y); return; }
        if (x) page?.trayFocus(x);
        else if (y) page?.trayScroll(y);
    }
    function confirm() {
        if (!canConfirm) return;
        if (compassOpen) compassConfirm();
        else page?.trayConfirm();
    }
    property bool backAvailable: false
    property real ownerSizeTick: -1
    property bool ownerSizeAvailable: false
    signal sizeTickRequested(int tick)
    property int traySizeTick: 50
    property int trayDefaultSizeTick: 50
    property int ownerDefaultSizeTick: 67
    property bool traySizeAvailable: false
    signal traySizeTickRequested(int tick)
    readonly property int minimumWidth: 177
    readonly property int sizeLane: 44
    property real preferredTuneCenter: width
    // Geometric span of X/Y/A/B itself, excluding both size faders and
    // the stick. Their reserved lanes only limit safe placement.
    readonly property int buttonSpan: 90
    readonly property real buttonRightAtRest: sizeLane + buttonSpan
    readonly property real buttonShift: Math.max(0,Math.min(12,
        Math.floor((stick.x - buttonRightAtRest - 6) / 2)))
    readonly property real buttonLeft: sizeLane + buttonShift
    readonly property int addedSizeTrackDepth: 8
    // Register the right-hand pair lower without growing the button bank
    // or putting a key into the SOURCE lane on a shallow tray.
    readonly property int backDrop: Math.max(0, Math.min(24, Math.floor(height - 88)))
    readonly property int viewDrop: Math.round(backDrop * 17 / 24)
    readonly property rect backSeat: Qt.rect(buttonLeft + 54, 49 + backDrop, 36, 36)
    readonly property rect selectCapBounds: rectFor(selectKey, true)
    readonly property real sizeTrackRight: hiFiSize.x + hiFiSize.width
    readonly property bool canConfirm: enabled && (compassOpen ? compassSelection >= 0 : !!page?.traySelectedAction)
    readonly property var inputRects: [rectFor(selectKey, canConfirm), rectFor(backKey, backKey.available),
                                       rectFor(stick, stick.interactive), rectFor(hiFiSize, hiFiSize.enabledSlider),
                                       rectFor(beamX, beamX.available), rectFor(beamY, beamY.available),
                                       rectFor(traySize, traySize.enabledSlider)]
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
        readonly property bool commandKey: keyName === "A" || keyName === "B"
        label: keyName
        mediaRoundHardware: commandKey
        beanMoldedFace: !commandKey
        beanFacesLeft: keyName === "Y"
        beanArcAroundNeighbor: beanMoldedFace
        hideMoldedBottomShadow: true
        moldedInkStates: true
        matchMoldedHitShape: true
        raisedUnavailableMoldedCap: true
        keepAvailableLabelInks: true
        idleContentGlowColor: keyName === "A" ? Colors.green
            : keyName === "B" ? Colors.red : keyName === "Y" ? Colors.yellow : Colors.cyan
        idleFillColor: commandKey ? Qt.tint(pad.material.base,
            Qt.alpha(keyName === "A" ? Colors.green : Colors.red, .82)) : pad.material.base
        idleBorderColor: pad.material.edge
        plasticMaterial: ({base:idleFillColor, edge:idleBorderColor,
            highlight:pad.material.highlight, recess:pad.material.recess,
            seamIllumination: !commandKey && pad.beamContextTools && pad.material.seamIllumination!==false})
        labelPixelSize: commandKey ? 13 : 11
        activeFocusOnTab: available
    }
    TrayFace {
        id: selectKey; objectName: "mediaDeckContextA"
        keyName:"A"; x: pad.buttonLeft; y: 33; width: 54; height: width
        idleFillColor: SelectCap.fill(pad.selectCapBase, Colors.omnitrix)
        idleContentGlowColor: Colors.omnitrix
        idleForegroundColor: SelectCap.legend(Colors.green)
        contentGlowIdleOpacity: SelectCap.idleGlow
        contentGlowHoverOpacity: SelectCap.hoverGlow
        showLabel: false
        MediaDeckActionFaceGlyph {
            objectName: "mediaDeckSelectStarEngraving"
            cap: selectKey
            symbol: "four-point-star"
        }
        available: pad.rhythmActive || pad.canConfirm
        Accessible.name: available ? (pad.rhythmActive ? "A: click practice" : pad.compassOpen ? "A: open selected tray shortcut" : "A: " + pad.page.traySelectedAction.label) : "A: select a tray action with the stick"
        onClicked: if (pad.rhythmActive) pad.rhythmHit("A"); else pad.confirm()
        Accessible.onPressAction: if (available && !pad.rhythmActive) pad.confirm()
        Keys.onReturnPressed: event => { if (!pad.rhythmActive && !event.isAutoRepeat) pad.confirm(); }
    }
    TrayFace {
        id: backKey; objectName: "mediaDeckContextB"
        keyName:"B"; width: 33; height: width
        x: pad.backSeat.x + (pad.backSeat.width - width) / 2
        y: pad.backSeat.y + (pad.backSeat.height - height) / 2
        mediaBackHardware: true
        mediaBackHardwareBase: pad.material.base
        idleFillColor: mediaBackCapFill
        label: BackLegend.glyph
        labelPixelSize: BackLegend.pixelSize(width)
        labelCenterOffsetX: BackLegend.opticalInsetX()
        labelCenterOffsetY: BackLegend.opticalInsetY()
        available: pad.enabled && (pad.rhythmActive || pad.backAvailable)
        Accessible.name: available ? "B: Back one level in the control tray" : "B: No deeper tray page to leave"
        onClicked: if (pad.rhythmActive) pad.rhythmHit("B"); else pad.back()
        Accessible.onPressAction: if (available && !pad.rhythmActive) pad.back()
        Keys.onReturnPressed: event => { if (!pad.rhythmActive && !event.isAutoRepeat) pad.back(); }
    }
    TrayFace {
        id: beamX
        objectName: "mediaDeckContextX"
        keyName:"X"; x: pad.buttonLeft + 5; y: 3; width: 43; height: 27
        moldedSeamPalette: pressed || keyboardSelected ? "prism-open" : "prism"
        showLabel: !pad.beamContextTools
        available: pad.enabled && pad.beamContextTools && !pad.compassOpen && (pad.rhythmActive || pad.beamPrismAvailable)
        keyboardSelected: available && pad.focusedActionKind === "prism"
        Accessible.name: pad.beamContextTools ? "X: contextual Prism" : "X: unassigned in the control tray"
        onClicked: if (pad.rhythmActive) pad.rhythmHit("Prism"); else pad.invokeBeamTool("prism")
        Accessible.onPressAction: if (!pad.rhythmActive) pad.invokeBeamTool("prism")
        Canvas {
            objectName: "mediaDeckBeamPrismArtwork"
            anchors.centerIn: parent
            width: 20; height: width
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
        keyName:"Y"; x: pad.buttonLeft + 54; y: 9 + pad.viewDrop; width: 30; height: 40
        moldedSeamPalette: pressed || keyboardSelected ? "cube-pressed" : "cube"
        showLabel: !pad.beamContextTools
        available: pad.enabled && pad.beamContextTools && !pad.compassOpen && (pad.rhythmActive || pad.beamTesseractAvailable)
        keyboardSelected: available && pad.focusedActionKind === "tesseract"
        Accessible.name: pad.beamContextTools ? "Y: contextual Tesseract" : "Y: unassigned in the control tray"
        onClicked: if (pad.rhythmActive) pad.rhythmHit("Tesseract"); else pad.invokeBeamTool("tesseract")
        Accessible.onPressAction: if (!pad.rhythmActive) pad.invokeBeamTool("tesseract")
        Canvas {
            objectName: "mediaDeckBeamTesseractArtwork"
            anchors.centerIn: parent
            width: 22; height: width
            visible: pad.beamContextTools
            opacity: beamY.available ? 1 : .43
            readonly property color lineInk: beamY.pressed ? Colors.magenta : Colors.cyan
            readonly property color arrowInk: beamY.pressed ? Colors.magenta : Colors.yellow
            onLineInkChanged: requestPaint()
            onArrowInkChanged: requestPaint()
            onAvailableChanged: if (available) requestPaint()
            onVisibleChanged: if (visible) requestPaint()
            onPaint: {
                // Canonical cube-v14a proportions and three directional arrows.
                // At cap scale, omit dense connecting spokes and filled panels
                // rather than stacking soft duplicate outlines over the art.
                const ctx = getContext("2d");
                ctx.reset();
                ctx.scale(width / 76,height / 76);
                ctx.translate(6,3);
                ctx.lineCap="round";
                ctx.lineJoin="round";
                function path(points) {
                    ctx.moveTo(points[0][0],points[0][1]);
                    for (let i=1;i<points.length;i++) ctx.lineTo(points[i][0],points[i][1]);
                }
                ctx.beginPath();
                path([[8.617314,18.5],[32,5],[55.382686,18.5],[55.382686,45.5],
                    [32,59],[8.617314,45.5],[8.617314,18.5],[32,32],[55.382686,18.5]]);
                path([[32,32],[32,59]]);
                path([[20.774221,23.414387],[34.734698,17.815964],[43.252183,29.481440],
                    [41.176227,39.695468],[27.215751,45.293891],[18.698265,33.628415],
                    [20.774221,23.414387]]);
                ctx.lineWidth=2.15; ctx.strokeStyle=lineInk; ctx.stroke();
                ctx.beginPath();
                for (const [x,y,angle] of [[8.617314,18.5,-150],[55.382686,18.5,-30],[32,59,90]]) {
                    const r=angle*Math.PI/180, c=Math.cos(r), sn=Math.sin(r);
                    path([[5,-4.284444],[8,0],[5,4.284444]]
                         .map(([u,v])=>[x+c*u-sn*v,y+sn*u+c*v]));
                }
                ctx.lineWidth=2.6; ctx.strokeStyle=arrowInk; ctx.stroke();
            }
        }
    }
    component CaseSizeFader: SelectorSlider {
        required property string caseLabel
        required property int resetTick
        y: 13
        width: 18
        height: Math.max(0, pad.height - 18)
        selectorProfile: "step"
        minimumValue: 0
        maximumValue: 100
        valueStep: 1
        // Same slim brushed channel hardware as PX-6, without its audio meter.
        slimVerticalTrack: true
        quietVerticalGripLight: true
        emissiveVerticalRail: true
        insetMetalVerticalTrack: true
        compactVerticalStep: true
        compactVerticalRailInset: 0
        responsiveHardware: true
        insetPlastic: Object.assign({}, pad.material, {shallowSliderBevel:true,
            deeperInnerCornerFacets:true, solidUnpowered:true, unpoweredGrayWash:.10})
        accentColor: Colors.magenta
        frameGlowColor: Colors.magenta
        valueFillColor: Colors.magenta
        handleGlowColor: Colors.magenta
        handleColor: Colors.joystickFaceGray
        facetedJoystickGrip: true
        focusBorderColor: Colors.magenta

        MouseArea {
            anchors.fill: parent
            z: 10
            acceptedButtons: Qt.MiddleButton
            enabled: parent.enabledSlider && !parent.stepGestureActive
            onClicked: if (parent.currentValue !== parent.resetTick) parent.valueRequested(parent.resetTick)
        }
        CredenzaEngravedText {
            anchors.horizontalCenter: parent.horizontalCenter
            y: -12
            width: parent.width + 4
            height: 12
            text: parent.caseLabel
            ink: Colors.cyan
            recess: pad.material.recess
            highlight: pad.material.highlight
            alignment: Text.AlignHCenter
            pixelSize: 8
            sharpDeepCut: true
            luminousCut: true
        }
    }
    CaseSizeFader {
        id: traySize
        objectName: "mediaDeckControlTrayOwnSizeTrack"
        caseLabel: "TRAY"
        resetTick: pad.trayDefaultSizeTick
        x: 2
        currentValue: pad.traySizeTick
        enabledSlider: pad.enabled && pad.traySizeAvailable && validStepDomain
        Accessible.name: "Control Tray size"
        onValueRequested: value => { if (enabledSlider) pad.traySizeTickRequested(Math.round(value)); }
    }
    CaseSizeFader {
        id: hiFiSize
        objectName: "mediaDeckControlTraySizeTrack"
        caseLabel: "HI-FI"
        resetTick: pad.ownerDefaultSizeTick
        x: 22
        currentValue: Math.max(0,pad.ownerSizeTick)
        enabledSlider: pad.enabled && pad.ownerSizeAvailable && validStepDomain
        Accessible.name: "Hi-Fi size"
        onValueRequested: value => { if (enabledSlider) pad.sizeTickRequested(Math.round(value)); }
    }
    SelectorJoystick {
        id: stick
        objectName: "mediaDeckContextThumbstick"
        legend: "APOLLO"
        legendPixelSize: 14
        legendFace: Component {
            CredenzaEngravedText {
                objectName: "selectorJoystickLegend"
                text: stick.legend
                ink: stick.legendInk
                pixelSize: stick.legendPixelSize
                alignment: Text.AlignHCenter
                sharpDeepCut: true
            }
        }
        // Render the same mechanism at a bounded scale, including its hit
        // shape, so the glass and row above remain at their original size.
        width: 136; height: 160
        // Match the normal joystick dimensions and only reduce them at
        // narrower widths, where the added key depth needs breathing room.
        scale: Math.min(.70, (pad.height - pad.addedSizeTrackDepth) / height,
            (pad.width - Math.max(pad.buttonRightAtRest + 2,
                113 + Math.max(0, 204 - pad.width) * .55)) / width)
        transformOrigin: Item.TopLeft
        x: Math.max(Math.min(pad.width - width * scale,pad.buttonRightAtRest + 2),
            Math.min(pad.width - width * scale,pad.preferredTuneCenter - width * scale / 2))
        y: Math.max(0, hiFiSize.y + hiFiSize.height - height * scale)
        interactive: pad.enabled
        distinctAlternateSelection: true
        selectOnStationaryRelease: true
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
            if (Math.abs(x) >= Math.abs(y)) pad.direction(Math.sign(x),0);
            else pad.direction(0,Math.sign(y));
        }
        onStepped: (horizontal,vertical) => pad.direction(horizontal,vertical)
        onRotated: steps => { if (!pad.compassOpen) pad.page?.trayFocus(Math.sign(steps)); }
        onFlicked: (x,y) => { if (!pad.compassOpen && Math.abs(y) > Math.abs(x)) pad.page?.trayScroll(Math.sign(y) * 3); }
        onSelectionRequested: if (pad.canConfirm) pad.confirm()
    }
    // The selected action belongs to the glass, not the physical key bank.
    readonly property string actionHint: !compassOpen && page?.traySelectedAction
        ? "A " + page.traySelectedAction.label.toUpperCase() : ""
}
