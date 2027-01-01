import QtQuick

// Approved A02 V14-A floating-chevron cube. A presentation/input component;
// callers own resize state, geometry, focus, and any open popup.
ActionButton {
    id: root
    objectName: "resizeCubeButton"
    // Default Tesseract chassis matches the shared CloseButton (17:16).
    implicitWidth: 34
    implicitHeight: 32
    width: implicitWidth
    height: width * 16 / 17

    label: ""
    showLabel: false
    accentColor: Colors.yellow
    // Opt-in management gestures preserve existing click-only popup callers.
    property bool managementEnabled: false
    property real wheelRemainder: 0
    signal resizeStepRequested(int delta)
    signal menuRequested()
    acceptedButtons: managementEnabled
        ? Qt.LeftButton | Qt.RightButton | Qt.MiddleButton : Qt.LeftButton
    leftHoldEnabled: managementEnabled
    keyboardActivationSignal: "leftClicked"
    Accessible.role: Accessible.Button
    Accessible.name: "Resize window"
    Accessible.onPressAction: {
        if (root.interactive && root.available) {
            root.clicked(null)
            root.leftClicked(null)
            root.triggered(null)
        }
    }

    onLeftClicked: if (managementEnabled && interactive && available) resizeStepRequested(1)
    onRightClicked: if (managementEnabled && interactive && available) resizeStepRequested(-1)
    onClicked: function(mouseEvent) {
        if (managementEnabled && interactive && available && mouseEvent
                && mouseEvent.button === Qt.MiddleButton)
            menuRequested();
    }
    onLeftHeld: if (managementEnabled && interactive && available) menuRequested()
    onHoverExited: wheelRemainder = 0
    onManagementEnabledChanged: wheelRemainder = 0
    onWheel: function(wheelEvent) {
        if (!managementEnabled) return;
        if (!interactive || !available || wheelEvent.angleDelta.y === 0) {
            wheelEvent.accepted = false;
            return;
        }
        wheelEvent.accepted = true;
        // Accumulate partial wheel detents; never wrap or open a menu.
        const delta = wheelEvent.angleDelta.y;
        if (wheelRemainder * delta < 0) wheelRemainder = 0;
        wheelRemainder += delta;
        if (Math.abs(wheelRemainder) >= 120) {
            const step = wheelRemainder > 0 ? 1 : -1;
            wheelRemainder = wheelRemainder % 120;
            resizeStepRequested(step);
        }
    }

    // Persistent magenta outline and perimeter. Keep the
    // shared black idle, yellow hover/selected and magenta press fills.
    idleBorderColor: Colors.magenta
    hoverBorderColor: Colors.magenta
    pressedBorderColor: Colors.magenta
    selectedBorderColor: Colors.magenta
    keyboardSelectedBorderColor: Colors.magenta

    softGlowEnabled: false
    perimeterGlowEnabled: false
    idleSoftGlowColor: Colors.magenta
    hoverSoftGlowColor: Colors.magenta
    pressedSoftGlowColor: Colors.magenta
    selectedSoftGlowColor: Colors.magenta
    keyboardSelectedSoftGlowColor: Colors.magenta
    wideGlowEnabled: false

    // The three-color original receives the same mixed-color HASH recipe
    // as Burn. The legacy SVG stays as a software-only fallback.
    contentGlowEnabled: false
    contentGlowSource: null

    // Fill the button allocation; the common SVG viewBox provides clearance.
    property bool referenceArtworkVisible: true
    property real iconScale: 1.0
    readonly property real artworkSize: Math.max(0, Math.min(artworkFaceWidth,artworkFaceHeight) * Math.max(0,Math.min(1,iconScale)))
    readonly property int rasterSize: Math.max(1,Math.min(256,Math.ceil(artworkSize*2)))

    readonly property bool carvedArtworkEnabled: plasticFace && plasticMaterial?.carvedContextArtwork === true
    customMoldedArtworkRelief: carvedArtworkEnabled
    moldedInkStates: carvedArtworkEnabled
    Loader {
        anchors.centerIn:parent
        width:Math.max(0,Math.min(root.artworkFaceWidth,root.artworkFaceHeight)-3)
        height:width
        active:root.carvedArtworkEnabled && root.referenceArtworkVisible
        sourceComponent:CarvedContextArtwork {
            kind:"cube";material:root.plasticMaterial
            hovered:root.hovered;pressed:root.pressed;selected:root.selected;lit:root.available
        }
    }
    moldedSeamPalette: carvedArtworkEnabled && selected ? "cube-pressed" : "cube"
    moldedSeamStrength: root.available ? (root.hovered || root.selected ? 1.5 : 1) : .35
    PrismBorderGlow {
        visible: !root.moldedSeamIllumination
        parent: root
        anchors.fill: parent
        objectName: "tesseractPrismRim"
        cubeMode: true; compact: true
        strength: root.moldedSeamStrength
        z: 2
    }
    Item {
        visible:root.referenceArtworkVisible && !root.carvedArtworkEnabled
        anchors.centerIn: parent
        width: root.artworkSize
        height: width

        // All planes use the identical viewBox, dimensions and center.
        ArtworkHashGlow {
            objectName: "resizeCubeArtworkHashGlow"
            anchors.fill: cubeArtwork
            safeSource: cubeArtwork
            requestedVisible: root.visible && root.referenceArtworkVisible && !root.carvedArtworkEnabled
                && cubeArtwork.GraphicsInfo.api !== GraphicsInfo.Software
                && cubeArtwork.status === Image.Ready
            stateOpacity: Math.max(0.75,root.effectiveContentGlowOpacity)
        }
        Image {
            objectName: "resizeCubeGlow"
            visible: GraphicsInfo.api === GraphicsInfo.Software
            anchors.fill: parent
            source: Qt.resolvedUrl("../assets/resize/cube-v14a-glow.svg")
            sourceSize.width: root.rasterSize
            sourceSize.height: root.rasterSize
            fillMode: Image.PreserveAspectFit
            smooth: true
            opacity: root.effectiveContentGlowOpacity
        }

        // The normal bright interaction fills would otherwise hide a
        // yellow or magenta segment. A narrow dark backing is used only
        // over those fills; the approved colored core is never reordered.
        Image {
            objectName: "resizeCubeContrast"
            anchors.fill: parent
            source: Qt.resolvedUrl("../assets/resize/cube-v14a-contrast.svg")
            sourceSize.width: root.rasterSize
            sourceSize.height: root.rasterSize
            fillMode: Image.PreserveAspectFit
            smooth: true
            visible: !root.moldedSeamIllumination && (Qt.colorEqual(root.fillColor, Colors.yellow)
                     || Qt.colorEqual(root.fillColor, Colors.magenta))
        }

        Image {
            id: cubeArtwork
            objectName: "resizeCubeArtwork"
            anchors.fill: parent
            source: Qt.resolvedUrl("../assets/resize/cube-v14a.svg")
            sourceSize.width: root.rasterSize
            sourceSize.height: root.rasterSize
            fillMode: Image.PreserveAspectFit
            smooth: true
        }
    }
}
