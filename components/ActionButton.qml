import QtQuick
import "ButtonGlowSourceGeometry.js" as GlowGeometry
import "TimePunctuation.js" as WidgetTypography
import QtQuick.Effects

Rectangle {
    id: actionButton
    property string documentSelectionRole:"control"

    // Arbitrary action artwork/content belongs inside this shell.
    // Simple consumers can use label; rich consumers can compose their own
    // content and bind to foregroundColor / hovered / pressed / selected.
    default property alias contentData: contentHost.data
    property alias contentItem: contentHost
    property alias interactionData: interactionHost.data
    property alias interactionItem: interactionHost

    // Semantic state.
    property bool interiorGlowEnabled: false
    property bool available: true
    property bool interactive: available
    property bool selected: false
    property bool keyboardSelected: false
    // Additional cursor flags never overwrite another widget's existing
    // keyboardSelected binding. Stationary mouse hover can remain secondary.
    property bool contentKeyboardPrimary: false
    property bool contentKeyboardNavigationActive: false
    property var contentNavigator: null
    readonly property bool cursorPrimaryNotActivated:
        (keyboardSelected || contentKeyboardPrimary) && !selected
    readonly property bool pointerSecondaryHovered:
        contentKeyboardNavigationActive && hovered
        && !contentKeyboardPrimary && !keyboardSelected
    // Content navigators may point at this button without changing its
    // existing keyboardSelected binding or mouse interaction. Activation
    // requires a deliberate per-button opt-in ("leftClicked"/"triggered").
    property bool keyboardNavTarget: true
    property string keyboardActivationSignal: ""
    property bool suppressHover: false
    // An owner-admitted external drag keeps normal hover paint only.
    property bool heldHoverPaint: false
    property bool hoverWhenUnavailable: false
    property bool destructive: false

    property int acceptedButtons: Qt.LeftButton | Qt.RightButton
    property bool leftHoldEnabled: false
    property int pointerCursorShape: Qt.PointingHandCursor

    // Convenience label. Rich actions can leave label empty and provide
    // arbitrary content through the default content slot instead.
    property string label: ""
    // Format only the rendered label, leaving actions and accessible values
    // bound to the original text. Existing label glow owns the same ink.
    property var labelTextFormatter: WidgetTypography.plain
    // Explicit opt-in only: rerun the actual existing operation. No label
    // matching, action inference, or owner progress invented here.
    property bool repeatArtwork: false
    property var repeatLifecycle: null
    property bool showLabel: !repeatArtwork && label.length > 0
    Accessible.name: repeatArtwork ? label : ""
    property int labelPixelSize: 10
    property int labelMinimumPixelSize: 8
    property int labelFontSizeMode: Text.FixedSize
    property int labelHorizontalAlignment: Text.AlignHCenter
    property int labelElide: Text.ElideRight
    property int contentPadding: 8

    // Optional optical alignment for single-glyph descendants. Zero leaves
    // every existing ActionButton label centered by its text layout box.
    property real labelCenterOffsetX: 0
    property real labelCenterOffsetY: 0
    property alias labelItem: labelText

    // Base identity. These defaults are AppControl-derived starting points,
    // not a claim that every migrated button should be normalized to them.
    property color accentColor: Colors.cyan
    property color destructiveColor: Colors.red

    // Compatibility flag for contextual selectors: use the wash-safe
    // outline, without suppressing intentional interaction fills.
    property bool normalFace: false
    // Optional molded face. Existing consumers retain their exact flat recipe.
    property var plasticMaterial: null
    readonly property bool plasticFace: plasticMaterial !== null
    // Opt-in molded controls light the actual rectangular/round well,
    // not a glass-style halo above the housing. Bean-shaped hardware
    // supplies its own actual socket and cap contours to the same emitter.
    property string moldedSeamPalette: ""
    property real moldedSeamStrength: available ? (hovered || effectiveSelected || pressed ? 1.5 : 1) : .35
    readonly property bool moldedSeamIllumination: plasticFace
        && plasticMaterial?.seamIllumination === true
        && moldedSeamPalette.length > 0
    readonly property bool deeperMoldedArtwork: plasticFace && plasticMaterial.deepIconCut === true
    // Opt-in: the face/rim stay molded and dark; mode feedback is engraved ink.
    property bool moldedInkStates: false
    // Exact vector relief owners already paint their own upper/lower incision.
    property bool customMoldedArtworkRelief: false
    // Opt-in: retain the label's idle hue pair while the working key responds.
    property bool keepAvailableLabelInks: false
    // Shared round hardware used by the Hi-Fi deck and its Control Tray.
    // Its callers own role, placement, size, and actions, not the cap mechanics.
    property bool mediaRoundHardware: false
    property bool mediaBackHardware: false
    property color mediaBackHardwareBase: Colors.black
    readonly property color mediaBackCapFill: Qt.tint(mediaBackHardwareBase, Qt.alpha(Colors.red, 0.89))
    readonly property color mediaBackLegendInk: Qt.lighter(Colors.red, 1.50)
    // Paint only: rounded Hi-Fi face keys retain the same input rectangle.
    property bool circularMoldedFace: mediaRoundHardware
    // Paint a low capsule without squaring the available artwork or
    // replacing the caller's original input rectangle.
    property bool capsuleMoldedFace: false
    readonly property bool roundedMoldedPaint: circularMoldedFace || capsuleMoldedFace
    property bool shadeRoundMoldedFace: mediaRoundHardware
    property bool roundMoldedRimGlow: mediaRoundHardware
    property color roundMoldedOuterGlowColor: redDismissHeld ? Colors.red : activeBorderColor
    property bool hideMoldedBottomShadow: mediaRoundHardware
    property color moldedLeftSocketLip: "transparent"
    property bool moldedLeftSocketHoverFollowsRim: false
    property bool deepRoundMoldedSocket: mediaRoundHardware
    property bool moldedSemanticPress: mediaRoundHardware
    property bool moldedStateGlowUsesConfiguredColors: false
    // The Hi-Fi bean keys opt into a shaped socket; old consumers retain their paint and hit boxes.
    property bool beanMoldedFace: false
    property bool beanFacesUp: false
    property bool beanFacesLeft: false
    property bool beanArcAroundNeighbor: false
    property bool matchMoldedHitShape: mediaRoundHardware
    readonly property var moldedHitShape: beanMoldedFace ? beanSurface.item?.hitShape ?? null
        : circularMoldedFace && matchMoldedHitShape ? circularHitShape : null
    containmentMask: moldedHitShape
    // Hi-Fi can lock its material palette and leave state color on the
    // engraved layers, without changing a caller's existing glyph style.
    property bool moldedStateRimOnly: false
    readonly property bool moldedMaterialLocked: plasticFace && (moldedInkStates || moldedStateRimOnly)
    readonly property bool moldedLegendCut: moldedMaterialLocked && showLabel && contentGlowSource === labelText
    readonly property bool moldedRimFeedbackActive: moldedMaterialLocked
        && !moldedSeamIllumination && (available || keepVerifiedMoldedGlow) && (pressed || hovered || effectiveSelected)
    property bool raisedUnavailableMoldedCap: false
    readonly property bool moldedUnavailableInset: moldedKeyUnpowered && !raisedUnavailableMoldedCap
    readonly property bool moldedFaceInset: pressed || moldedUnavailableInset
    readonly property bool moldedPressedRimActive: moldedMaterialLocked && moldedFaceInset
    readonly property bool moldedInksActive: plasticFace && moldedInkStates
    readonly property bool moldedKeyUnpowered: moldedMaterialLocked && !available

    function moldedPunctuationLabel(value) {
        const punctuation = moldedKeyUnpowered || pressed ? Colors.black
            : effectiveSelected ? Colors.yellow : Colors.white;
        return String(value).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")
            .replace(/[\/\-–—]/g, mark => "<font color='" + punctuation + "'>" + mark + "</font>");
    }
    // Full socket clearance and four-pixel mechanical travel.
    readonly property int plasticTravel: 4
    readonly property real plasticSideInset: circularMoldedFace ? (width - circularCapDiameter)/2 : 3
    readonly property real circularCapDiameter: Math.max(0, Math.min(width-6, plasticFaceHeight))
    function capChordInset(diameter, depth) {
        const r = diameter / 2;
        return r - Math.sqrt(Math.max(0, r*r - (r-depth)*(r-depth)));
    }
    readonly property int plasticFaceTop: moldedFaceInset ? 2 + plasticTravel : 2
    readonly property int plasticFaceHeight: Math.max(0, height - 7)
    readonly property real artworkFaceWidth: plasticFace ? Math.max(0, width - 2 * plasticSideInset) : width
    readonly property real artworkFaceHeight: plasticFace ? (circularMoldedFace ? circularCapDiameter : plasticFaceHeight) : height

    // Red actions have their own filled-state recipe. Close × and specialized
    // controls may explicitly opt out; normal-face selectors stay separate.
    property bool redActionFace: !normalFace && Qt.colorEqual(accentColor, Colors.red)
    // A non-destructive dismiss gesture travels in magenta but emits red.
    // Opt in by action, never by the label or exterior hue.
    property bool redDismissPress: mediaBackHardware
    readonly property bool redDismissHeld: redDismissPress && !destructive && available && pressed
    // Ordinary actions, including the red exit/destructive family, sample
    // an outline rather than a filled shadow. A deliberate wide/composite
    // recipe can opt out explicitly; the hue itself never opts into wash.
    property bool washSafePerimeter: normalFace || !wideGlowEnabled
    property bool perimeterGlowEnabled: normalFace || (washSafePerimeter && softGlowEnabled)
    property real perimeterGlowOpacity: effectiveSoftGlowOpacity

    property color idleFillColor: mediaBackHardware ? mediaBackCapFill : Colors.black
    property color hoverFillColor: Colors.yellow
    // Stationary secondary hover shows orange artwork/border/glow on black,
    // never the primary cursor's yellow fill.
    property color secondaryHoverFillColor: idleFillColor
    property color pressedFillColor:
        destructive ? destructiveColor : Colors.magenta
    property color selectedFillColor: redActionFace ? Colors.black : Colors.yellow
    property color keyboardSelectedFillColor: redActionFace ? Colors.yellow : selectedFillColor

    property color idleForegroundColor: mediaBackHardware ? mediaBackLegendInk
        : redActionFace ? Colors.white : accentColor
    property color hoverForegroundColor: redActionFace ? Colors.white : Qt.colorEqual(accentColor, Colors.red) ? Colors.red : Colors.orange
    property color pressedForegroundColor: Colors.black
    property color selectedForegroundColor: redActionFace ? Colors.red : Colors.magenta
    property color keyboardSelectedForegroundColor: hoverForegroundColor

    // Exact Settings artwork callers retain their contextual idle rim and
    // active precedence; only unactivated hover uses canonical orange.
    property bool settingsFace: false
    readonly property bool settingsHoverRim: settingsFace && available && hovered && !pressed && !selected
    property color idleBorderColor: accentColor
    property color hoverBorderColor: redActionFace ? Colors.red : Colors.orange
    property color pressedBorderColor:
        destructive ? Colors.black : Colors.magenta
    property color selectedBorderColor: redActionFace ? Colors.red : Colors.magenta
    property color keyboardSelectedBorderColor: redActionFace ? Colors.red : Colors.orange

    property int idleBorderWidth: 1
    property int hoverBorderWidth: 1
    property int pressedBorderWidth: 1
    property int selectedBorderWidth: 1
    property int keyboardSelectedBorderWidth: 2

    // Availability is deliberately separate from interactivity. Most older
    // buttons fade the whole control, while richer AppControl buttons keep the
    // shell present and independently attenuate fill/border/content/glow.
    //
    // Whole-control fade example:
    //   unavailableOpacity: 0.34
    //
    // Layered fade example:
    //   unavailableOpacity: 1.0
    //   unavailableFillOpacity: 0.05
    //   unavailableBorderOpacity: 0.42
    //   unavailableContentOpacity: 0.44
    //   unavailableContentGlowOpacity: 0.12
    //   unavailableSoftGlowOpacity: 0.06
    property real availableOpacity: 1.0
    property real unavailableOpacity: 0.34

    property real unavailableFillOpacity: 1.0
    property real unavailableBorderOpacity: 1.0
    property real unavailableContentOpacity: 1.0

    // Negative values mean "keep the current state glow and let the overall
    // unavailableOpacity do the fading". Non-negative values override the
    // glow layer directly for AppControl-style layered availability.
    property real unavailableContentGlowOpacity: -1.0
    property real unavailableSoftGlowOpacity: -1.0
    property real unavailableWideGlowOpacity: -1.0

    // Content glow. A single-label button glows its label by default. Rich
    // actions can point this at a specific artwork item or the whole content.
    property bool contentGlowEnabled: true
    // Keep exact foreground above a strong glyph-only HASH sample.
    property bool contentGlowBehindInk: false
    // A verified button may keep its artwork lit while a read-only recheck
    // temporarily locks interaction. Other unavailable molded keys stay dark.
    property bool keepVerifiedMoldedGlow: false
    property Item contentGlowSource:
        repeatArtwork ? repeatContent.item ?? null : showLabel ? labelText : contentHost
    // Normal labels track their source geometry by default, so changing
    // text, layout, or label width cannot leave the sampled glow behind.
    // Custom effect sources retain their existing cross-parent fallback.
    // Legacy consumers may explicitly set false for a reviewed exception.
    property bool trackLabelGlowLocally: true
    // Opt-in for audited, translation-only custom artwork in this content host.
    // Track each ancestor's actual x/y rather than relying on mapToItem's
    // implicit dependency tracking. Unreviewed sources keep the legacy path.
    property bool trackCustomGlowLocally: repeatArtwork

    property color idleContentGlowColor: mediaBackHardware ? Colors.red : accentColor
    property color hoverContentGlowColor: redActionFace ? Colors.red : Colors.orange
    property color pressedContentGlowColor:
        destructive ? destructiveColor : Colors.magenta
    property color selectedContentGlowColor: redActionFace ? Colors.red : Colors.magenta
    property color keyboardSelectedContentGlowColor: redActionFace ? Colors.red : Colors.orange

    property real contentGlowIdleOpacity: mediaBackHardware ? 0.61 : VisualLanguage.actionContentIdleOpacity
    property real contentGlowHoverOpacity: mediaBackHardware ? 0.78 : VisualLanguage.actionContentHoverOpacity
    property real contentGlowPressedOpacity: VisualLanguage.actionContentPressedOpacity
    property real contentGlowSelectedOpacity: VisualLanguage.actionContentSelectedOpacity
    property real contentGlowKeyboardSelectedOpacity: contentGlowHoverOpacity

    property real contentGlowRadius: VisualLanguage.actionContentGlowRadius
    property int contentGlowSamples: VisualLanguage.actionContentGlowSamples

    // Primary action halo. AppControl commonly uses one rectangular halo.
    property bool softGlowEnabled: !normalFace
    property real softGlowSpread: 3
    property real softGlowMargin: 0

    property color idleSoftGlowColor: accentColor
    property color hoverSoftGlowColor: redActionFace ? Colors.red : Colors.orange
    property color pressedSoftGlowColor:
        destructive ? destructiveColor : Colors.magenta
    property color selectedSoftGlowColor: redActionFace ? Colors.red : Colors.magenta
    property color keyboardSelectedSoftGlowColor: redActionFace ? Colors.red : Colors.orange

    property real softGlowIdleOpacity: redActionFace ? 0.48 : 0.22
    property real softGlowHoverOpacity: redActionFace ? 0.70 : 0.56
    property real softGlowPressedOpacity: 0.60
    property real softGlowSelectedOpacity: redActionFace ? 0.70 : 0.56
    property real softGlowKeyboardSelectedOpacity: redActionFace ? 0.70 : 0.56

    // Optional second halo for richer descendants such as GitW's local
    // ActionButton. Disabled by default so compact controls stay lightweight.
    property bool wideGlowEnabled: false
    property real wideGlowSpread: 10

    property color idleWideGlowColor: idleSoftGlowColor
    property color hoverWideGlowColor: hoverSoftGlowColor
    property color pressedWideGlowColor: pressedSoftGlowColor
    property color selectedWideGlowColor: selectedSoftGlowColor
    property color keyboardSelectedWideGlowColor:
        keyboardSelectedSoftGlowColor

    property real wideGlowIdleOpacity: redActionFace ? 0.22 : 0.015
    property real wideGlowHoverOpacity: redActionFace ? 0.32 : 0.08
    property real wideGlowPressedOpacity: 0.10
    property real wideGlowSelectedOpacity: redActionFace ? 0.32 : 0.07
    property real wideGlowKeyboardSelectedOpacity: redActionFace ? 0.32 : 0.08

    readonly property bool pointerActive:
        interactive || hoverWhenUnavailable

    readonly property bool hovered:
        !suppressHover
        && (heldHoverPaint || mouse.containsMouse)
        && (available || hoverWhenUnavailable)

    // Host-owned press paint only; it never triggers an action by itself.
    property bool keyboardPressPaint: false
    readonly property bool pressed:
        interactive && (mouse.pressed || keyboardPressPaint)

    readonly property bool effectiveSelected:
        selected || keyboardSelected

    // Optional authored visual preview palette. Null preserves all existing
    // callers. No interaction, availability, selected state or request changes.
    property var authoredStateColors: null
    // Opt-in, owner-scoped FX; null leaves every existing button unchanged.
    property var eventFx: null
    readonly property var eventGlowRecipe: eventFx?.target === actionButton ? eventFx.activeGlow : null
    readonly property string authoredPaintState: pressed ? "press"
        : hovered ? "hover" : (selected || cursorPrimaryNotActivated) ? "" : "idle"
    function authoredPaint(plane, fallback) {
        const value=authoredStateColors?.[authoredPaintState]?.[plane];
        return typeof value==="string" && /^#[0-9a-fA-F]{6}$/.test(value) ? value : fallback;
    }
    readonly property color fillColor: authoredPaint("fill",
        pressed
        ? pressedFillColor
        : cursorPrimaryNotActivated
        ? keyboardSelectedFillColor
        : selected
        ? selectedFillColor
        : hovered
        ? (pointerSecondaryHovered && !heldHoverPaint ? secondaryHoverFillColor : hoverFillColor)
        : idleFillColor)

    readonly property color foregroundColor: settingsFace && showLabel ? Colors.white : authoredPaint("icon",
        moldedSeamIllumination && redDismissHeld ? hoverForegroundColor
        : moldedKeyUnpowered || redDismissHeld || (moldedInksActive && moldedSemanticPress && pressed) ? Colors.black
        : keepAvailableLabelInks && available ? idleForegroundColor
        : pressed
        ? (moldedInksActive ? (destructive ? destructiveColor : Colors.black) : pressedForegroundColor)
        : cursorPrimaryNotActivated
        ? keyboardSelectedForegroundColor
        : selected
        ? selectedForegroundColor
        : hovered
        ? (moldedInksActive && !redActionFace ? Colors.orange : hoverForegroundColor)
        : idleForegroundColor)

    readonly property color activeBorderColor: settingsHoverRim ? Colors.orange : settingsFace ? Colors.magenta : authoredPaint("border",
        redDismissHeld && moldedSemanticPress ? pressedFillColor
        : moldedSemanticPress && moldedRimFeedbackActive ? contentGlowColor
        : pressed
        ? pressedBorderColor
        : cursorPrimaryNotActivated
        ? keyboardSelectedBorderColor
        : selected
        ? selectedBorderColor
        : hovered
        ? hoverBorderColor
        : idleBorderColor)

    readonly property int activeBorderWidth:
        pressed
        ? pressedBorderWidth
        : cursorPrimaryNotActivated
        ? keyboardSelectedBorderWidth
        : selected
        ? selectedBorderWidth
        : hovered
        ? hoverBorderWidth
        : idleBorderWidth

    readonly property color stateContentGlowColor:
        redDismissHeld ? Colors.red
        : pressed
        ? (moldedInksActive && !moldedStateGlowUsesConfiguredColors ? (destructive ? destructiveColor : Colors.magenta) : pressedContentGlowColor)
        : cursorPrimaryNotActivated
        ? keyboardSelectedContentGlowColor
        : selected
        ? selectedContentGlowColor
        : hovered
        ? (moldedInksActive && !moldedStateGlowUsesConfiguredColors ? (redActionFace ? destructiveColor : Colors.yellow) : hoverContentGlowColor)
        : idleContentGlowColor

    readonly property color contentGlowColor: eventGlowRecipe ? eventGlowRecipe.color : authoredPaint("glow",
        redDismissHeld ? Colors.red
        : keepAvailableLabelInks && available
        ? idleContentGlowColor : stateContentGlowColor)

    readonly property real stateContentGlowOpacity:
        pressed
        ? contentGlowPressedOpacity
        : cursorPrimaryNotActivated
        ? contentGlowKeyboardSelectedOpacity
        : selected
        ? contentGlowSelectedOpacity
        : hovered
        ? contentGlowHoverOpacity
        : contentGlowIdleOpacity

    readonly property real effectiveContentGlowOpacity:
        moldedKeyUnpowered && !keepVerifiedMoldedGlow ? 0.0
        : !available && !keepVerifiedMoldedGlow && unavailableContentGlowOpacity >= 0.0
        ? unavailableContentGlowOpacity
        : (eventGlowRecipe ? eventGlowRecipe.opacity : stateContentGlowOpacity)

    readonly property color softGlowColor: settingsHoverRim ? Colors.orange : authoredPaint("rim",
        redDismissHeld ? Colors.red
        : pressed
        ? pressedSoftGlowColor
        : cursorPrimaryNotActivated
        ? keyboardSelectedSoftGlowColor
        : selected
        ? selectedSoftGlowColor
        : hovered
        ? hoverSoftGlowColor
        : idleSoftGlowColor)

    readonly property real stateSoftGlowOpacity:
        pressed
        ? softGlowPressedOpacity
        : cursorPrimaryNotActivated
        ? softGlowKeyboardSelectedOpacity
        : selected
        ? softGlowSelectedOpacity
        : hovered
        ? softGlowHoverOpacity
        : softGlowIdleOpacity

    readonly property real effectiveSoftGlowOpacity:
        moldedKeyUnpowered ? 0.0
        : !available && unavailableSoftGlowOpacity >= 0.0
        ? unavailableSoftGlowOpacity
        : stateSoftGlowOpacity

    readonly property color wideGlowColor: settingsHoverRim ? Colors.orange : authoredPaint("wide",
        redDismissHeld ? Colors.red
        : pressed
        ? pressedWideGlowColor
        : cursorPrimaryNotActivated
        ? keyboardSelectedWideGlowColor
        : selected
        ? selectedWideGlowColor
        : hovered
        ? hoverWideGlowColor
        : idleWideGlowColor)

    readonly property real stateWideGlowOpacity:
        pressed
        ? wideGlowPressedOpacity
        : cursorPrimaryNotActivated
        ? wideGlowKeyboardSelectedOpacity
        : selected
        ? wideGlowSelectedOpacity
        : hovered
        ? wideGlowHoverOpacity
        : wideGlowIdleOpacity

    readonly property real effectiveWideGlowOpacity:
        moldedKeyUnpowered ? 0.0
        : !available && unavailableWideGlowOpacity >= 0.0
        ? unavailableWideGlowOpacity
        : stateWideGlowOpacity

    implicitWidth: 112
    implicitHeight: 30
    radius: roundedMoldedPaint ? Math.min(width,height)/2 : 0
    clip: false

    opacity:
        available || moldedMaterialLocked
        ? availableOpacity
        : plasticFace ? Math.max(0.78, unavailableOpacity) : unavailableOpacity

    color:
        actionButton.withOpacity(
            beanMoldedFace ? "transparent" : plasticFace ? plasticMaterial.recess : fillColor,
            available ? 1.0 : unavailableFillOpacity
        )

    border.width: plasticFace || beanMoldedFace ? 0 : activeBorderWidth
    border.color:
        actionButton.withOpacity(
            activeBorderColor,
            available ? 1.0 : unavailableBorderOpacity
        )

    function withOpacity(baseColor, alphaValue) {
        const alpha = Math.max(0.0, Math.min(1.0, Number(alphaValue)));
        return Qt.rgba(
            baseColor.r,
            baseColor.g,
            baseColor.b,
            baseColor.a * alpha
        );
    }

    signal triggered(var mouseEvent)
    signal clicked(var mouseEvent)
    signal leftClicked(var mouseEvent)
    property bool leftDoubleClickEnabled: false
    signal leftDoubleClicked(var mouseEvent)
    signal rightClicked(var mouseEvent)
    signal leftHeld(var mouseEvent)
    signal hoverEntered()
    signal hoverExited()
    signal pointerMoved(var mouseEvent)
    signal pressStateChanged(bool pressed)
    signal wheel(var wheelEvent)

    QtObject {
        id: circularHitShape
        function contains(point: point): bool {
            const dx = point.x - actionButton.width/2;
            const dy = point.y - actionButton.height/2;
            const radius = Math.min(actionButton.width,actionButton.height)/2;
            return dx*dx + dy*dy <= radius*radius;
        }
    }
    // A second *opaque face* above rear illumination (not a new border
    // or fill policy), like DockButton's proven rearGlowFace. Qt can
    // composite even a silhouette shadow into the root Rectangle when
    // delegates hide/remount. Keep the root API and state paint exact,
    // excluding molded, translucent and explicitly special designs.
    Rectangle {
        id: washSafeFace
        objectName: "actionButtonWashSafeFace"
        parent: actionButton
        anchors.fill: parent
        z: 0
        visible: actionButton.washSafePerimeter && actionButton.perimeterGlowEnabled
            && !actionButton.plasticFace && !actionButton.beanMoldedFace
            && actionButton.color.a === 1
        color: actionButton.color
        radius: actionButton.radius
        border.width: actionButton.border.width
        border.color: actionButton.border.color
    }

    Loader {
        id: beanSurface
        parent: actionButton
        anchors.fill: parent
        active: actionButton.beanMoldedFace
        sourceComponent: MoldedBeanKeySurface { button: actionButton }
    }
    Item {
        id: contentLayer

        x: actionButton.plasticFace ? actionButton.plasticSideInset : 0
        y: actionButton.plasticFace ? actionButton.plasticFaceTop : 0
        width: actionButton.artworkFaceWidth
        height: actionButton.artworkFaceHeight
        clip: actionButton.plasticFace
        z: 1

        Loader {
            parent: actionButton
            anchors.fill: parent
            z: 0
            active: actionButton.plasticFace && !actionButton.beanMoldedFace
            visible: active
            sourceComponent: Rectangle {
                Loader {
                    objectName: "moldedActionRoundSocketBevel"
                    anchors.fill: parent
                    active: actionButton.circularMoldedFace && actionButton.deepRoundMoldedSocket
                    visible: active
                    sourceComponent: Canvas {
                        readonly property color well: actionButton.plasticMaterial.recess
                        readonly property color edge: actionButton.plasticMaterial.highlight
                        onWellChanged: requestPaint()
                        onEdgeChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()
                        Component.onCompleted: requestPaint()
                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.reset();
                            const r = Math.min(width, height) / 2;
                            if (r <= 3) return;
                            const shadow = Qt.darker(well, 1.9);
                            // The outer lip reflects on the side opposite the
                            // hard upper wall, so the rim reads as a recess.
                            const lip = ctx.createLinearGradient(0, 0, width, height);
                            lip.addColorStop(0, shadow);
                            lip.addColorStop(0.50, well);
                            lip.addColorStop(1, Qt.tint(well, Qt.alpha(edge, 0.84)));
                            ctx.beginPath();
                            ctx.arc(width / 2, height / 2, r - 1.05, 0, 2 * Math.PI);
                            ctx.lineWidth = 1.2;
                            ctx.strokeStyle = lip;
                            ctx.stroke();

                            const wall = ctx.createLinearGradient(0, 0, width, height);
                            wall.addColorStop(0, shadow);
                            wall.addColorStop(0.60, well);
                            wall.addColorStop(1, Qt.alpha(well, 0.55));
                            ctx.beginPath();
                            ctx.arc(width / 2, height / 2, r - 2.18, 0, 2 * Math.PI);
                            ctx.lineWidth = 1.1;
                            ctx.strokeStyle = wall;
                            ctx.stroke();
                        }
                    }
                }
                objectName: "moldedActionKeySocket"
                radius: actionButton.roundedMoldedPaint ? Math.min(width,height)/2 : 0
                antialiasing: actionButton.roundedMoldedPaint
                color: actionButton.plasticMaterial ? actionButton.plasticMaterial.recess : "transparent"
                border.color: actionButton.plasticMaterial ? actionButton.plasticMaterial.edge : "transparent"
                border.width: 1
                // A local reflected sidewall can separate a socket close to
                // the housing edge without making the entire cap border brighter.
                Rectangle {
                    objectName: "moldedActionLeftSocketLip"
                    visible: !actionButton.circularMoldedFace && actionButton.moldedLeftSocketLip.a > 0
                    x: 0
                    // Leave one dark pixel under the top stroke; carry
                    // the left reflection down to the outer bottom stroke.
                    y: 2
                    width: 1
                    height: Math.max(0, parent.height - y)
                    color: actionButton.moldedLeftSocketHoverFollowsRim
                        && actionButton.available && actionButton.hovered && !actionButton.pressed
                        ? actionButton.activeBorderColor : actionButton.moldedLeftSocketLip
                }
                // The outer falloff is behind the cap, not clipped to its face.
                Loader {
                    objectName: "moldedActionRoundRimSpill"
                    anchors.fill: moldedCap
                    anchors.margins: -4
                    active: moldedRimGlow.active
                    visible: active
                    sourceComponent: Item {
                        id: rimSpill
                        readonly property color tint: actionButton.roundMoldedOuterGlowColor
                        Repeater {
                            model: [0.40, 0.23, 0.12, 0.06]
                            delegate: Rectangle {
                                required property int index
                                required property real modelData
                                anchors.fill: parent
                                anchors.margins: 3 - index
                                radius: width / 2
                                antialiasing: true
                                color: "transparent"
                                border.width: 1
                                border.color: rimSpill.tint
                                opacity: modelData
                            }
                        }
                    }
                }
                // The physical emitter remains beneath the moving cap.
                // Four logical pixels of clearance hold a subtle reflected
                // falloff on adjacent housing; the cap occludes the source.
                Loader {
                    objectName: "moldedActionSeamLight"
                    anchors.fill: parent
                    anchors.margins: -4
                    active: actionButton.moldedSeamIllumination
                    visible: active
                    clip: true
                    sourceComponent: RecessedLightSpill {
                        objectName: "moldedSeamSpectralEmitter"
                        capRect: Qt.rect(moldedCap.x+4,moldedCap.y+4,moldedCap.width,moldedCap.height)
                        socketRect: Qt.rect(5,5,Math.max(0,width-10),Math.max(0,height-10))
                        housingSpill: true
                        capRadius: moldedCap.radius
                        socketRadius: actionButton.roundedMoldedPaint ? Math.min(socketRect.width,socketRect.height)/2 : 0
                        spectrum: actionButton.moldedSeamPalette
                        strength: actionButton.moldedSeamStrength
                    }
                }
                Rectangle {
                    x: actionButton.plasticSideInset
                    y: actionButton.plasticFaceTop
                    width: actionButton.artworkFaceWidth
                    height: actionButton.artworkFaceHeight
                    id: moldedCap
                    objectName: "moldedActionKeyFace"
                    radius: actionButton.roundedMoldedPaint ? Math.min(width,height)/2 : 0
                    antialiasing: actionButton.roundedMoldedPaint
                    color: actionButton.moldedSeamIllumination ? actionButton.plasticMaterial.base
                        : actionButton.redDismissHeld && actionButton.moldedSemanticPress
                        ? Qt.tint(actionButton.plasticMaterial.base, Qt.alpha(actionButton.pressedFillColor, 0.36))
                        : !actionButton.moldedMaterialLocked
                        && (actionButton.selected || actionButton.hovered || actionButton.pressed)
                        ? actionButton.fillColor : actionButton.plasticMaterial ? actionButton.plasticMaterial.base : "transparent"
                    // Shade the surface from the same color as the cap.
                    // Keeping the tone in the pigment avoids a second rim.
                    gradient: actionButton.shadeRoundMoldedFace && actionButton.roundedMoldedPaint ? moldedDepth : null
                    Gradient {
                        id: moldedDepth
                        GradientStop { position: 0.00; color: Qt.lighter(moldedCap.color, 1.17) }
                        GradientStop { position: 0.30; color: moldedCap.color }
                        GradientStop { position: 0.73; color: Qt.darker(moldedCap.color, 1.14) }
                        GradientStop { position: 1.00; color: Qt.darker(moldedCap.color, 1.48) }
                    }
                    border.color: actionButton.moldedRimFeedbackActive ? actionButton.activeBorderColor
                        : actionButton.plasticMaterial ? actionButton.plasticMaterial.edge : "transparent"
                    border.width: 1
                    clip: true
                    PlasticGrain {
                        anchors.fill: parent; anchors.margins: 1
                        visible: actionButton.plasticMaterial?.brushedMetal !== true
                        circularClip: actionButton.circularMoldedFace
                        capsuleClip: actionButton.capsuleMoldedFace
                        strength: 0.11; density: 0.075; mottleStrength: 0.040
                    }
                    Loader {
                        anchors.fill: parent; anchors.margins: 2
                        active: actionButton.plasticMaterial?.brushedMetal === true
                        sourceComponent: HifiBrushedCapTexture {
                            objectName: "mediaDeckActionBrushedCap"
                            metal: moldedCap.color
                            engaged: actionButton.pressed || actionButton.effectiveSelected
                            hovered: actionButton.hovered
                            circular: actionButton.circularMoldedFace
                        }
                    }
                    Loader {
                        id: moldedRimGlow
                        objectName: "moldedActionRoundRimGlow"
                        anchors.fill: parent
                        active: actionButton.roundMoldedRimGlow && actionButton.circularMoldedFace
                            && !actionButton.moldedSeamIllumination && actionButton.available && (actionButton.hovered || actionButton.pressed)
                        visible: active
                        sourceComponent: InteriorStrokeGlow {
                            tint: actionButton.activeBorderColor
                            corner: moldedCap.radius
                        }
                    }
                    Rectangle {
                        objectName: "moldedActionKeyTopHighlight"
                        visible: !actionButton.circularMoldedFace
                        anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                        anchors.margins: 2; height: 1
                        anchors.leftMargin: actionButton.capsuleMoldedFace
                            ? Math.ceil(actionButton.capChordInset(2*parent.radius,2))+1 : 2
                        anchors.rightMargin: anchors.leftMargin
                        color: actionButton.moldedRimFeedbackActive ? actionButton.stateContentGlowColor
                            : actionButton.plasticMaterial ? actionButton.plasticMaterial.highlight : "transparent"
                        opacity: actionButton.moldedFaceInset ? 0.45 : 0.9
                    }
                    Loader {
                        objectName: "moldedActionKeyTopArc"
                        anchors.fill: parent
                        z: 1
                        active: actionButton.circularMoldedFace
                        sourceComponent: Canvas {
                            // Material reflection, intentionally independent
                            // of the glyph and rim's hover/press colors.
                            readonly property color ink: actionButton.plasticMaterial.highlight
                            readonly property real strength: actionButton.available ? 0.54 : 0.27
                            onInkChanged: requestPaint()
                            onStrengthChanged: requestPaint()
                            onWidthChanged: requestPaint()
                            onHeightChanged: requestPaint()
                            onAvailableChanged: if (available) requestPaint()
                            onPaint: {
                                const ctx = getContext("2d");
                                ctx.reset();
                                const r = Math.min(width, height)/2 - 2.5;
                                if (r <= 0) return;
                                const a = -2.47, b = -0.72;
                                const cx = width/2, cy = height/2;
                                const fade = ctx.createLinearGradient(cx+r*Math.cos(a), 0, cx+r*Math.cos(b), 0);
                                fade.addColorStop(0, Qt.alpha(ink, 0));
                                fade.addColorStop(0.33, Qt.alpha(ink, strength));
                                fade.addColorStop(0.66, Qt.alpha(ink, strength * 0.72));
                                fade.addColorStop(1, Qt.alpha(ink, 0));
                                ctx.beginPath();
                                ctx.arc(cx, cy, r, a, b, false);
                                ctx.strokeStyle = fade;
                                ctx.lineWidth = 2.25;
                                ctx.globalAlpha = 0.24;
                                ctx.stroke();
                                ctx.lineWidth = 0.95;
                                ctx.globalAlpha = 1;
                                ctx.stroke();
                            }
                        }
                    }
                    // The opt-in outer reflection has a separate, quieter cap
                    // reflection. Keep the unlit socket wall between the two.
                    Rectangle {
                        objectName: "moldedActionLeftCapBevel"
                        visible: !actionButton.circularMoldedFace && actionButton.moldedLeftSocketLip.a > 0
                        x: 1
                        y: 2
                        width: 1
                        height: Math.max(0, parent.height - y - 1)
                        color: Qt.tint(moldedCap.color, Qt.alpha(actionButton.moldedLeftSocketLip, actionButton.pressed ? .36 : .48))
                        z: 1
                    }
                    Rectangle {
                        objectName: "moldedActionKeyBottomShadow"
                        visible: !actionButton.hideMoldedBottomShadow
                        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                        anchors.margins: 1; height: 2
                        anchors.leftMargin: actionButton.roundedMoldedPaint
                            ? Math.ceil(actionButton.capChordInset(2*parent.radius, 1))+1 : 1
                        anchors.rightMargin: anchors.leftMargin
                        color: actionButton.plasticMaterial ? actionButton.plasticMaterial.recess : "transparent"
                    }
                    Rectangle {
                        objectName: "moldedActionKeyPressedShade"
                        radius: parent.radius
                        antialiasing: actionButton.roundedMoldedPaint
                        anchors.fill: parent
                        visible: actionButton.moldedPressedRimActive
                        color: Colors.black
                        opacity: actionButton.moldedUnavailableInset ? 1
                            : actionButton.moldedSemanticPress ? 0.12 : 0.34
                        gradient: actionButton.moldedUnavailableInset ? inactiveCapShade : null
                        Gradient {
                            id: inactiveCapShade
                            GradientStop { position: 0; color: Qt.alpha(Colors.black, 0.48) }
                            GradientStop { position: 0.28; color: Qt.alpha(Colors.black, 0.18) }
                            GradientStop { position: 1; color: Qt.alpha(Colors.black, 0.09) }
                        }
                    }
                }
            }
        }
        // Incised artwork: reverse the lighting of the raised keycap.
        // The upper/left cut wall is shadowed; the lower/right lip catches light.
        // Both effects sample only artwork, and remain clipped to the moving face.
        Loader {
            anchors.fill: contentHost
            active: actionButton.plasticFace && !actionButton.moldedLegendCut && !actionButton.customMoldedArtworkRelief
            visible: active
            sourceComponent: SafeDropShadow {
                objectName: "moldedIconLowerLip"
                safeSource: contentHost
                requestedVisible: actionButton.plasticFace
                horizontalOffset: 0.55
                verticalOffset: 0.8
                radius: 1
                samples: 3
                color: actionButton.plasticMaterial ? actionButton.plasticMaterial.highlight : "transparent"
                opacity: 0.48
                transparentBorder: true
            }
        }
        Loader {
            anchors.fill: contentHost
            active: actionButton.plasticFace && !actionButton.moldedLegendCut && !actionButton.customMoldedArtworkRelief
            visible: active
            sourceComponent: SafeDropShadow {
                objectName: "moldedIconUpperCut"
                safeSource: contentHost
                requestedVisible: actionButton.plasticFace
                horizontalOffset: actionButton.deeperMoldedArtwork ? -1.2 : -0.8
                verticalOffset: actionButton.deeperMoldedArtwork ? -1.5 : -1
                radius: actionButton.deeperMoldedArtwork ? 1 : 1.5
                samples: actionButton.deeperMoldedArtwork ? 3 : 5
                color: !actionButton.plasticMaterial ? "transparent"
                    : actionButton.deeperMoldedArtwork ? Qt.darker(actionButton.plasticMaterial.recess, 1.50)
                    : actionButton.plasticMaterial.recess
                opacity: 0.95
                transparentBorder: true
            }
        }
        Loader {
            anchors.fill: parent
            active: actionButton.interiorGlowEnabled && actionButton.visible && !actionButton.moldedKeyUnpowered
            sourceComponent: InteriorStrokeGlow {
                tint: actionButton.activeBorderColor
                corner: actionButton.radius
            }
        }
        // Only the carved outline is darkened. Both fine edge impressions
        // reuse the face's text metrics; no shadow tint washes over the cap.
        Loader {
            x: contentHost.x + labelText.x
            y: contentHost.y + labelText.y
            width: labelText.width
            height: labelText.height
            active: actionButton.moldedLegendCut
            visible: active
            sourceComponent: Item {
                component CutText: GohuText {
                    width: parent.width
                    height: parent.height
                    text: actionButton.label
                    textFormat: Text.PlainText
                    font: labelText.font
                    fontSizeMode: labelText.fontSizeMode
                    minimumPixelSize: labelText.minimumPixelSize
                    horizontalAlignment: labelText.horizontalAlignment
                    verticalAlignment: labelText.verticalAlignment
                    elide: labelText.elide
                }
                CutText {
                    objectName: "moldedLegendUpperWall"
                    y: -1.5
                    color: Qt.darker(actionButton.plasticMaterial.recess, 1.30)
                }
                CutText {
                    objectName: "moldedLegendLowerLip"
                    y: 1
                    color: actionButton.plasticMaterial.highlight
                    opacity: actionButton.available ? 0.58 : 0.86
                }
            }
        }
        Item {
            id: contentHost
            anchors.fill: parent

            opacity:
                actionButton.available
                ? 1.0
                : actionButton.unavailableContentOpacity

            GohuText {
                id: labelText
                documentSelectionRole:actionButton.leftHoldEnabled||actionButton.destructive||actionButton.mediaRoundHardware||actionButton.beanMoldedFace?"exclude":"action"
                documentSelectionValue:actionButton.label
                // Existing right-action owners keep their own pointer;
                // Copy can still be invoked on ordinary selected prose or Ctrl+C.
                documentSelectionContextMenuAllowed:!(actionButton.acceptedButtons&Qt.RightButton)
                objectName: "actionButtonRenderedLabel"

                anchors.centerIn: parent
                anchors.horizontalCenterOffset: actionButton.labelCenterOffsetX
                anchors.verticalCenterOffset: actionButton.labelCenterOffsetY
                width: Math.max(0, parent.width - actionButton.contentPadding)

                visible: actionButton.showLabel
                textFormat: actionButton.labelTextFormatter || actionButton.moldedInksActive ? Text.StyledText : Text.AutoText
                text: actionButton.moldedInksActive
                    ? actionButton.moldedPunctuationLabel(actionButton.label)
                    : actionButton.labelTextFormatter ? actionButton.labelTextFormatter(actionButton.label)
                    : actionButton.label

                font.pixelSize: actionButton.labelPixelSize
                fontSizeMode: actionButton.labelFontSizeMode
                minimumPixelSize: actionButton.labelMinimumPixelSize

                horizontalAlignment: actionButton.labelHorizontalAlignment
                elide: actionButton.labelElide

                color: actionButton.foregroundColor
            }
            Loader {
                id: repeatContent
                objectName: "sharedRepeatArtwork"
                anchors.fill: parent
                active: actionButton.repeatArtwork
                sourceComponent: ResetActionContent {
                    activationTarget: actionButton
                    activationMode: "action"
                    caption: actionButton.label
                    repeatLifecycle: actionButton.repeatLifecycle
                    failureInk: actionButton.hovered || actionButton.pressed || actionButton.effectiveSelected
                        ? actionButton.foregroundColor : Colors.red
                    captionPixelSize: actionButton.labelPixelSize
                    ink: actionButton.foregroundColor
                    // The original ActionButton state recipe samples the
                    // actual replacement content, rather than a second glow.
                    glowEnabled: false
                    showToolTip: actionButton.hovered && !actionButton.pressed
                    tooltipText: actionButton.Accessible.name
                }
            }
        }

        SafeDropShadow {
            id: contentGlow
            objectName: "buttonSampledArtworkGlow"
            z: actionButton.contentGlowBehindInk ? -1 : 0

            readonly property var trackedCustomOrigin:
                sourceAttached && actionButton.trackCustomGlowLocally
                ? GlowGeometry.translatedOrigin(actionButton.contentGlowSource, contentLayer) : null
            readonly property bool labelIsLocalSource:
                sourceAttached && actionButton.trackLabelGlowLocally
                && actionButton.contentGlowSource === labelText
                && labelText.parent === contentHost
            readonly property point sourceOrigin:
                !sourceAttached ? Qt.point(0, 0)
                : trackedCustomOrigin!==null ? trackedCustomOrigin
                : labelIsLocalSource
                  ? Qt.point(contentHost.x + labelText.x,
                             contentHost.y + labelText.y)
                  : actionButton.contentGlowSource.mapToItem(
                        contentLayer, 0, 0
                    )

            x: sourceOrigin.x
            y: sourceOrigin.y
            width:
                sourceAttached
                ? actionButton.contentGlowSource.width
                : 0
            height:
                sourceAttached
                ? actionButton.contentGlowSource.height
                : 0

            safeSource: actionButton.contentGlowSource
            requestedVisible:
                actionButton.contentGlowEnabled
                && actionButton.effectiveContentGlowOpacity > 0.0

            horizontalOffset: 0
            verticalOffset: 0
            radius: actionButton.contentGlowRadius
            samples: actionButton.contentGlowSamples

            color: actionButton.contentGlowColor
            opacity: actionButton.effectiveContentGlowOpacity
            transparentBorder: true
        }
    }

    MouseArea {
        id: mouse
        containmentMask: actionButton.moldedHitShape
        property bool holdConsumed: false

        anchors.fill: parent
        z: 10

        enabled: actionButton.pointerActive
        hoverEnabled: true
        acceptedButtons: actionButton.acceptedButtons

        cursorShape:
            actionButton.interactive
            ? actionButton.pointerCursorShape
            : Qt.ArrowCursor

        onEntered: {
            actionButton.hoverEntered();
        }

        onExited: {
            actionButton.hoverExited();
        }

        onPositionChanged: function(mouseEvent) {
            // Actual mouse movement reunifies the selectors. Entering
            // due to a layout change or remaining stationary does not.
            const nav = actionButton.contentNavigator;
            if (nav && actionButton.keyboardNavTarget
                    && typeof nav.followPointer === "function")
                nav.followPointer(actionButton);
            actionButton.pointerMoved(mouseEvent);
        }

        onPressedChanged: {
            actionButton.pressStateChanged(
                actionButton.interactive && pressed
            );
        }

        onPressed: function(mouseEvent) { holdConsumed = false }

        onPressAndHold: function(mouseEvent) {
            if (!actionButton.leftHoldEnabled || !actionButton.interactive
                    || mouseEvent.button !== Qt.LeftButton) {
                mouseEvent.accepted = false;
                return;
            }
            holdConsumed = true;
            actionButton.leftHeld(mouseEvent);
        }

        onClicked: function(mouseEvent) {
            if (holdConsumed || !actionButton.interactive)
                return;

            actionButton.clicked(mouseEvent);

            if (mouseEvent.button === Qt.LeftButton) {
                actionButton.leftClicked(mouseEvent);
                actionButton.triggered(mouseEvent);
            } else if (mouseEvent.button === Qt.RightButton) {
                actionButton.rightClicked(mouseEvent);
            }
        }

        onDoubleClicked: function(mouseEvent) {
            if (!actionButton.leftDoubleClickEnabled || !actionButton.interactive
                    || holdConsumed || mouseEvent.button !== Qt.LeftButton) {
                // Unhandled double-clicks retain Qt's preceding behavior:
                // the second press/release/click is still sent normally.
                mouseEvent.accepted = false;
                return;
            }
            actionButton.leftDoubleClicked(mouseEvent);
        }

        onWheel: function(wheelEvent) {
            actionButton.wheel(wheelEvent);
        }
    }

    // Rich action consumers may place nested interactive controls here.
    // This host intentionally sits above the shared pointer layer so controls
    // such as AppControl's favorite star remain independently clickable.
    Item {
        id: interactionHost
        anchors.fill: parent
        z: 20
    }

    // Only the perimeter is sampled, and the result is behind the opaque
    // parent face. No full-rectangle color source, no imperative state writes.
    Loader {
        id: normalPerimeter
        objectName: "actionButtonNormalPerimeter"
        anchors.fill: parent
        z: -1
        active: !actionButton.plasticFace && !actionButton.beanMoldedFace && actionButton.washSafePerimeter && actionButton.perimeterGlowEnabled
            && actionButton.perimeterGlowOpacity > 0 && actionButton.available && actionButton.visible
        visible: active
        sourceComponent: Rectangle {
            color: "transparent"
            radius: actionButton.roundedMoldedPaint ? Math.min(width,height)/2 : 0
            border.width: 1
            border.color: actionButton.activeBorderColor
            layer.enabled: true
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: actionButton.softGlowColor
                shadowOpacity: actionButton.perimeterGlowOpacity
                shadowBlur: 0.5
                shadowHorizontalOffset: 0
                shadowVerticalOffset: 0
            }
        }
    }

    RectangularShadow {
        objectName: "actionButtonBroadSoftGlow"
        anchors.fill: parent
        anchors.margins: -actionButton.softGlowMargin

        spread: actionButton.softGlowSpread
        z: -1

        visible:
            !actionButton.plasticFace && !actionButton.beanMoldedFace && !actionButton.washSafePerimeter && actionButton.softGlowEnabled
            && actionButton.effectiveSoftGlowOpacity > 0.0

        opacity: actionButton.effectiveSoftGlowOpacity
        color: actionButton.softGlowColor
    }

    RectangularShadow {
        objectName: "actionButtonBroadWideGlow"
        anchors.fill: parent

        spread: actionButton.wideGlowSpread
        z: -2

        visible:
            !actionButton.plasticFace && !actionButton.beanMoldedFace && !actionButton.washSafePerimeter && actionButton.wideGlowEnabled
            && actionButton.effectiveWideGlowOpacity > 0.0

        opacity: actionButton.effectiveWideGlowOpacity
        color: actionButton.wideGlowColor
    }
}
