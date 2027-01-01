import QtQuick
import QtQuick.Effects
import QtQuick.Shapes as Shapes

Rectangle {
    id: slider
    property string documentSelectionRole:"exclude"

    property int count: 0
    property int currentIndex: -1
    property color accentColor: Colors.cyan
    // Outer time/unit chassis can differ from the semantic scale and handle.
    property color frameColor: accentColor
    property color frameGlowColor: frameColor
    property color insetFrameGlowColor: "transparent"
    // Optional numeric fill ink; existing controls inherit their original accent.
    property color valueFillColor: accentColor
    property color horizontalGrooveGlowColor: "transparent"
    // Optional full-scale paint for semantic horizontal tracks (e.g. picture
    // grading). No control geometry, range, detents or owner changes.
    property Gradient horizontalTrackGradient: null
    property Component horizontalSemanticEffect: null
    // Preserve the gradient's absolute value scale while hiding the unused rail.
    property bool horizontalTrackGradientFill: false
    property bool horizontalTrackNeutralMark: false
    property color verticalGrooveGlowColor: "transparent"
    // Optional paint for the existing vertical groove, with unchanged grip/geometry.
    property Component verticalTrackPaint: null
    // Same opt-in surface for horizontal STEP owners; default remains unchanged.
    property Component horizontalTrackPaint: null
    // Opt-in painted grip only. The existing logical thumb/hit area, detents
    // and owner events remain unchanged for every consumer.
    property Component horizontalHandleArtwork: null
    readonly property color horizontalHandleArtworkInk: horizontalThumb.faceInk
    property color horizontalTickColor: railInk
    property color handleColor: Colors.white
    property bool facetedJoystickGrip: false
    property bool standardInteractionInk: true
    // Opt-in from the PX-6 bank only; do not restyle other sliders.
    property bool quietVerticalGripLight: false
    property bool emissiveVerticalRail: false
    readonly property real px6TravelLevel: !quietVerticalGripLight || maximumValue <= minimumValue ? 0
        : (clampedValue(stepPreviewActive ? pendingStepValue : currentValue) - minimumValue)
            / (maximumValue - minimumValue)
    readonly property color px6LevelInk: Colors.volumeGlow(px6TravelLevel * 300)
    property color interactionHoverColor: Colors.yellow
    function gripInk(hovered, pressed, resting, oldPress) {
        if (!standardInteractionInk) return pressed ? oldPress : resting;
        if (!enabledSlider) return resting;
        return pressed ? Colors.magenta : hovered ? interactionHoverColor : resting;
    }
    // The joystick's face tones on a vertical plane, not a round highlight.
    component GripFaceGradient: Gradient {
        required property color pigment
        required property bool powered
        GradientStop { position: 0; color: Qt.lighter(pigment, powered ? 1.16 : 1.08) }
        GradientStop { position: 0.44; color: pigment }
        GradientStop { position: 1; color: Qt.darker(pigment, powered ? 1.55 : 1.26) }
    }
    component Px6MetalSlot: Canvas {
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onAvailableChanged: if (available) requestPaint()

        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            if (width < 4 || height < 8) return;

            // The same material break as the cassette/Receiver
            // seam: a shadowed wall, a lower floor, and a thin
            // reflected return. Nothing is painted outside the cut.
            const w = width, h = height;
            const radius = (w - 0.4) / 2;
            ctx.beginPath();
            ctx.roundedRect(0.2, 0.2, w - 0.4, h - 0.4, radius, radius);
            ctx.save();
            ctx.clip();

            const wall = ctx.createLinearGradient(0, 0, w, 0);
            wall.addColorStop(0, "#39303f");
            wall.addColorStop(0.23, "#241b2c");
            wall.addColorStop(0.42, "#0c0811");
            wall.addColorStop(0.68, "#0c0811");
            wall.addColorStop(0.86, "#1d1524");
            wall.addColorStop(1, "#08050c");
            ctx.fillStyle = wall;
            ctx.fillRect(0, 0, w, h);

            const headShadow = ctx.createLinearGradient(0, 0, 0, 8);
            headShadow.addColorStop(0, "#ed07050a");
            headShadow.addColorStop(0.42, "#8f07050a");
            headShadow.addColorStop(1, "#0007050a");
            ctx.fillStyle = headShadow;
            ctx.fillRect(0, 0, w, 8);

            const returnLight = ctx.createLinearGradient(0, 0, 0, h);
            returnLight.addColorStop(0, "#005f5065");
            returnLight.addColorStop(0.16, "#a45f5065");
            returnLight.addColorStop(0.8, "#b56a5771");
            returnLight.addColorStop(1, "#da8a758e");
            ctx.strokeStyle = returnLight;
            ctx.lineWidth = 0.82;
            ctx.lineCap = "round";
            ctx.beginPath();
            ctx.moveTo(0.76, 3);
            ctx.lineTo(0.76, h - 2.8);
            ctx.quadraticCurveTo(0.76, h - 0.78, w / 2 + 0.45, h - 0.78);
            ctx.stroke();
            ctx.restore();
        }
    }
    component GripSideFacets: Item {
        required property color pigment
        Rectangle {
            x: 1; y: 2
            width: 1; height: Math.max(0,parent.height - 4)
            color: Qt.alpha(Qt.lighter(parent.pigment, 1.32), 0.52)
        }
        Rectangle {
            x: parent.width - 2; y: 2
            width: 1; height: Math.max(0,parent.height - 4)
            color: Qt.alpha(Qt.darker(parent.pigment, 1.55), 0.58)
        }
    }
    // Diagnostic hardware opts in; existing vertical controls remain unchanged.
    property bool responsiveHardware: false
    property bool slimVerticalTrack: false
    property bool insetMetalVerticalTrack: false
    // The matching narrow cut and circular cap on a horizontal STEP rail.
    // Visual only: never change horizontalTrack.thumbWidth or travel.
    property bool slimHorizontalMetalTrack: false
    // Opt-in painted width only. STEP travel, thumb geometry and full hit area remain exact.
    property real horizontalHandlePaintWidthScale: 1
    // Paint only: preserve the unscaled thumb's travel and pointer mapping.
    property real verticalHandlePaintWidthScale: 1
    property real verticalHandlePaintHeightScale: 1
    // A shorter painted grip still meets the molded backing at both ends.
    // Its original logical thumb and gesture coordinates remain intact.
    readonly property real verticalGripPositionFraction: verticalHandlePaintHeightScale !== 1 && handleTravel() > 0
        ? Math.max(0, Math.min(1, thumb.y / handleTravel())) : 0.5
    property bool energizedValueFill: false
    readonly property real hardwareThumbWidth: responsiveHardware ? Math.min(28, Math.max(10, Math.round(width*0.78))) : 28
    property real responsiveThumbMinLength: 22
    readonly property real hardwareThumbLength: responsiveHardware ? Math.min(52, Math.max(responsiveThumbMinLength, Math.round(height*0.105))) : 52
    readonly property real liveFillFraction: numericMode && handleTravel()>0
        ? Math.max(0,Math.min(1,1-thumb.y/handleTravel())) : 0
    // Opt-in palette only: Git/Hospital and every existing consumer keep
    // their white hardware thumb and current interaction behavior.
    property bool handleGradientEnabled: false
    property color handleGradientBaseColor: handleColor
    property color handleGradientAccentColor: accentColor
    property bool handleGradientTopRight: false
    property color handleGlowColor: Colors.magenta
    property color handlePressedGlowColor: "transparent"
    property color horizontalHandleHoverGlowColor: "transparent"
    property color activityGlowColor: Colors.magenta
    property var activityPoints: []
    // Opt-in for owners that render their own gradient/labeled readout.
    // Existing Git/Hospital sliders keep their numeric readouts.
    property bool showIndexReadout: true
    property string sideLabel: ""
    // Opt-in presentation for a host rotating the actual STEP instrument +90°.
    // The host provides upright external reference labels/readout. All existing
    // vertical INDEX/VALUE/STEP/RANGE consumers retain their defaults.
    property bool horizontalStepPresentation: false
    // True unrotated STEP geometry for hosts that provide upright readouts.
    property bool horizontalLayout: false
    property real horizontalTrackInset: 4
    property var insetPlastic: null
    readonly property real insetOuterOverhang: insetRim.item?.outerOverhang ?? 0
    readonly property bool shallowInset: insetPlastic?.shallowSliderBevel === true
    readonly property bool unpoweredMoldedSlider: insetPlastic?.solidUnpowered === true && !enabledSlider
    readonly property color railInk: unpoweredMoldedSlider ? insetPlastic.edge : accentColor
    readonly property real inactiveWash: unpoweredMoldedSlider ? (insetPlastic.unpoweredGrayWash ?? 0) : 0
    // Blend the plastic pigment, not the item's opacity. The mitered rim,
    // engraving, painted symbols, focus, and emissive layers are separate.
    function materialPigment(color) {
        return inactiveWash > 0 ? Qt.tint(color, Qt.rgba(0.5, 0.5, 0.5, inactiveWash)) : color;
    }
    readonly property var trackPlastic: inactiveWash > 0
        ? Object.assign({}, insetPlastic, {recess: materialPigment(insetPlastic.recess)})
        : insetPlastic
    readonly property bool nativeHorizontalStep: stepMode && horizontalLayout
    property bool compactVerticalStep: false
    property real compactVerticalRailInset: 8
    property color focusBorderColor: Colors.cyan
    readonly property bool externalStepReadout: horizontalStep || (stepMode && compactVerticalStep)
    readonly property bool horizontalStep: stepMode && (horizontalStepPresentation || horizontalLayout)
    // F2 VALUE is opt-in. Existing INDEX users retain the exact default.
    property string selectorProfile: "index" // "index" | "value" | "step" | "range"
    readonly property bool valueMode: selectorProfile === "value"
    readonly property bool stepMode: selectorProfile === "step"
    readonly property bool rangeMode: selectorProfile === "range"
    readonly property bool numericMode: valueMode || stepMode

    // RANGE uses a private dual-handle surface, leaving the existing INDEX,
    // VALUE, and STEP pointer/ruler/thumb composition untouched. Real owner
    // bounds must echo rangeRequested; preview is never an owner commit.
    property real lowerValue: 25
    property real upperValue: 75
    property real rangeStep: 1
    property color rangeLowerColor: Colors.magenta
    property color rangeUpperColor: Colors.orange
    readonly property bool rangePreviewActive:
        rangeMode && rangeSurface.previewActive
    readonly property real rangePreviewLower: rangeMode
        ? rangeSurface.displayLower : lowerValue
    readonly property real rangePreviewUpper: rangeMode
        ? rangeSurface.displayUpper : upperValue
    signal rangeRequested(real lower, real upper)
    property real minimumValue: 0
    property real maximumValue: 100
    property real currentValue: 0
    property real valueStep: 1 // keyboard/wheel; pointer is continuous
    property int valueDecimals: 0
    property string valueSuffix: ""
    property bool valueDragActive: false
    property real valueDragHandleY: -1
    property var lastDragRequestedValue: null
    readonly property bool validValueDomain: Number.isFinite(minimumValue)
        && Number.isFinite(maximumValue) && maximumValue > minimumValue
    // STEP represents numeric detents spaced by valueStep from minimumValue.
    // If maximumValue is not an exact multiple, its endpoint is a final
    // shorter detent rather than silently becoming unreachable.
    readonly property bool validStepDomain: validValueDomain
        && Number.isFinite(valueStep) && valueStep > 0
        && (maximumValue - minimumValue) / valueStep <= 10000
    readonly property int stepDetentCount: !validStepDomain ? 0
        : Math.ceil((maximumValue - minimumValue) / valueStep - 1e-9) + 1
    property bool stepGestureActive: false
    property bool stepCancelled: false
    property real pendingStepValue: 0
    readonly property bool stepPreviewActive: stepMode
        && stepGestureActive && !stepCancelled
    property bool enabledSlider: rangeMode ? validValueDomain
        : valueMode ? validValueDomain
        : stepMode ? validStepDomain : count > 1

    signal valueRequested(real value)

    function clampedValue(value) {
        if (!validValueDomain)
            return Number.isFinite(minimumValue) ? minimumValue : 0;
        const requested = Number(value);
        const candidate = Number.isFinite(requested) ? requested : minimumValue;
        return Math.max(minimumValue, Math.min(maximumValue, candidate));
    }

    function reportedValue(value) {
        return Number(clampedValue(value)
            .toFixed(Math.max(0, Math.min(6, valueDecimals))));
    }

    function valueText(value) {
        const places = Math.max(0, Math.min(6, valueDecimals));
        return clampedValue(value).toFixed(places)
            + (valueSuffix ? " " + valueSuffix : "");
    }

    function handleYForValue(value) {
        if (!validValueDomain)
            return 0;
        const ratio = (clampedValue(value) - minimumValue)
            / (maximumValue - minimumValue);
        // Higher values rise; the filled track grows up from minimum.
        return handleTravel() * (1 - ratio);
    }

    function valueForHandleY(y) {
        if (!validValueDomain)
            return clampedValue(minimumValue);
        const travel = handleTravel();
        if (travel <= 0)
            return clampedValue(currentValue);
        const normalizedY = Math.max(0, Math.min(travel, y)) / travel;
        return minimumValue + (1 - normalizedY)
            * (maximumValue - minimumValue);
    }

    function requestDragValue(handleY) {
        if (!valueMode || !enabledSlider || !validValueDomain)
            return;
        const next = reportedValue(valueForHandleY(handleY));
        if (next === lastDragRequestedValue
                || (lastDragRequestedValue === null
                    && next === reportedValue(currentValue)))
            return;
        lastDragRequestedValue = next;
        valueRequested(next);
    }

    function stepValue(direction) {
        if (!valueMode || !enabledSlider || !validValueDomain
                || !Number.isFinite(valueStep) || valueStep <= 0)
            return;
        const next = reportedValue(clampedValue(currentValue)
            + direction * valueStep);
        if (next !== reportedValue(currentValue))
            valueRequested(next);
    }

    function stepValueAtIndex(index) {
        if (!validStepDomain)
            return minimumValue;
        const i = Math.max(0, Math.min(stepDetentCount - 1,
            Math.round(Number(index) || 0)));
        return reportedValue(Math.min(maximumValue,
            minimumValue + i * valueStep));
    }

    function stepIndexForValue(value) {
        if (!validStepDomain)
            return 0;
        const raw = Math.max(0, Math.min(stepDetentCount - 1,
            Math.floor((clampedValue(value) - minimumValue) / valueStep)));
        const upper = Math.min(stepDetentCount - 1, raw + 1);
        const candidate = clampedValue(value);
        return Math.abs(stepValueAtIndex(upper) - candidate)
            < Math.abs(stepValueAtIndex(raw) - candidate) ? upper : raw;
    }

    function stepValueForHandleY(y) {
        return stepValueAtIndex(stepIndexForValue(valueForHandleY(y)));
    }

    function beginStepPreview(handleY) {
        if (!stepMode || !enabledSlider)
            return;
        stepCancelled = false;
        pendingStepValue = stepValueForHandleY(handleY);
        stepGestureActive = true;
    }

    function cancelStepPreview() {
        stepCancelled = true;
        stepGestureActive = false;
    }

    function requestStepDelta(direction) {
        if (!stepMode || !enabledSlider)
            return;
        const base = stepIndexForValue(currentValue);
        const next = stepValueAtIndex(base + direction);
        if (next !== reportedValue(currentValue))
            valueRequested(next);
    }

    onEnabledSliderChanged: {
        if (horizontalStep && !enabledSlider && stepGestureActive)
            cancelStepPreview();
    }
    onWidthChanged: {
        if (nativeHorizontalStep && stepGestureActive)
            cancelStepPreview();
    }
    onNativeHorizontalStepChanged: {
        if (stepGestureActive)
            cancelStepPreview();
    }
    onHeightChanged: {
        if (horizontalStep && stepGestureActive)
            cancelStepPreview();
    }
    onSelectorProfileChanged: {
        if (!valueMode) {
            valueDragActive = false;
            valueDragHandleY = -1;
            lastDragRequestedValue = null;
        }
        if (!stepMode) {
            stepGestureActive = false;
            stepCancelled = false;
        }
    }
    onCurrentValueChanged: {
        // External owner updates supersede an unfinished STEP candidate.
        if (stepMode && stepGestureActive
                && (nativeHorizontalStep ? pointer.pressed : dragArea.pressed))
            cancelStepPreview();
    }
    onMinimumValueChanged: {
        if (stepMode && stepGestureActive)
            cancelStepPreview();
    }
    onMaximumValueChanged: {
        if (stepMode && stepGestureActive)
            cancelStepPreview();
    }
    onValueStepChanged: {
        if (stepMode && stepGestureActive)
            cancelStepPreview();
    }

    // F1 INDEX pilot is strictly opt-in. All existing Git/Hospital sliders
    // remain on their original immediate-request semantics by default.
    property string indexInteraction: "legacy" // "legacy" | "preview-release"
    property var optionLabels: []
    property int previewIndex: -1
    property real previewHandleY: -1
    property bool previewCancelled: false
    // Do not derive the preview handoff from MouseArea.pressed:
    // Qt clears pressed before onReleased processes the selection request.
    // That briefly re-targeted the thumb toward the *old* committed index.
    property bool previewGestureActive: false
    readonly property bool indexPilot: indexInteraction === "preview-release"
    readonly property bool previewActive: indexPilot
        && previewGestureActive && !previewCancelled
    readonly property int displayedIndex: previewActive && previewIndex >= 0
        ? previewIndex : currentIndex

    signal indexRequested(int index)

    activeFocusOnTab: !rangeMode && (indexPilot || numericMode)

    function indexLabel(index) {
        if (index < 0)
            return "—";
        const items = optionLabels || [];
        return index < items.length ? String(items[index]) : String(index + 1);
    }

    function cancelIndexPreview() {
        if (!indexPilot)
            return;
        previewCancelled = true;
        previewGestureActive = false;
        previewIndex = -1;
        previewHandleY = -1;
    }

    onIndexInteractionChanged: {
        // A menu can turn the real REMOTE pilot OFF at any point.
        // Abandon its preview before resuming the original legacy path.
        if (!indexPilot) {
            previewGestureActive = false;
            previewIndex = -1;
            previewHandleY = -1;
        }
    }

    // Owner data changing during an unfinished drag invalidates its preview.
    onCurrentIndexChanged: {
        if (indexPilot && dragArea && dragArea.pressed)
            cancelIndexPreview();
    }
    onCountChanged: {
        if (indexPilot && dragArea && dragArea.pressed)
            cancelIndexPreview();
    }

    Keys.onEscapePressed: function(event) {
        if (stepMode && stepGestureActive) {
            cancelStepPreview();
            event.accepted = true;
            return;
        }
        if (!indexPilot || !dragArea.pressed)
            return;
        cancelIndexPreview();
        event.accepted = true;
    }

    Keys.onLeftPressed: function(event) {
        if (!horizontalStep) { event.accepted = false; return; }
        requestStepDelta(-1);
        event.accepted = true;
    }
    Keys.onRightPressed: function(event) {
        if (!horizontalStep) { event.accepted = false; return; }
        requestStepDelta(1);
        event.accepted = true;
    }
    Keys.onUpPressed: function(event) {
        if (stepMode) {
            requestStepDelta(1);
            event.accepted = true;
            return;
        }
        if (valueMode) {
            stepValue(1);
            event.accepted = true;
            return;
        }
        if (!indexPilot || !enabledSlider)
            return;
        const next = clampedIndex(currentIndex - 1);
        if (next !== currentIndex)
            indexRequested(next);
        event.accepted = true;
    }

    Keys.onDownPressed: function(event) {
        if (stepMode) {
            requestStepDelta(-1);
            event.accepted = true;
            return;
        }
        if (valueMode) {
            stepValue(-1);
            event.accepted = true;
            return;
        }
        if (!indexPilot || !enabledSlider)
            return;
        const next = clampedIndex(currentIndex + 1);
        if (next !== currentIndex)
            indexRequested(next);
        event.accepted = true;
    }

    width: 40
    radius: 2
    color: slimVerticalTrack || slimHorizontalMetalTrack ? "transparent" : "#09070D"
    border.width: slimVerticalTrack || slimHorizontalMetalTrack ? 0 : 1
    border.color: insetPlastic ? "transparent" : frameColor

    RectangularShadow {
        anchors.fill: parent
        spread: 4
        z: -2
        opacity: slider.insetPlastic || slider.slimHorizontalMetalTrack ? 0 : (slider.enabledSlider ? 0.22 : 0.08)
        color: slider.frameGlowColor
    }

    Loader {
        anchors.fill: parent
        z: -2
        active: slider.visible && slider.enabledSlider && slider.insetPlastic !== null
            && slider.insetFrameGlowColor.a > 0
        sourceComponent: RectangularShadow {
            objectName: "selectorInsetFrameGlow"
            radius: 3
            spread: 3
            blur: 7
            opacity: 0.62
            color: slider.insetFrameGlowColor
        }
    }

    // Inset deck rails use the same order as the smaller search bezel:
    // dark seat for the colored outer lip, opposing cut facets, recessed
    // floor. The rail ink, thumb, travel and hit areas remain above it.
    Loader {
        id: insetRim
        anchors.fill: parent
        active: !slider.slimVerticalTrack && !slider.slimHorizontalMetalTrack && slider.insetPlastic !== null && slider.visible
        sourceComponent: PlasticEngravedInset {
            objectName: "selectorInsetRailBevel"
            material: slider.insetPlastic
            shallow: slider.shallowInset
            notchedOuterFacet: slider.shallowInset
            innerCornerFacets: slider.shallowInset
            deeperInnerCornerFacets: slider.insetPlastic?.deeperInnerCornerFacets === true
            ink: slider.unpoweredMoldedSlider ? slider.insetPlastic.edge : slider.frameColor
        }
    }

    Rectangle {
        anchors.fill: parent
        anchors.margins: slider.insetPlastic && !slider.shallowInset ? 5 : 3
        visible: !slider.slimVerticalTrack && !slider.slimHorizontalMetalTrack
        radius: 2
        color: "#120E16"
        border.width: 1
        border.color: "#322739"
        Loader {
            anchors.fill: parent
            active: slider.visible && slider.insetPlastic !== null && !slider.shallowInset
            sourceComponent: PlasticControlRecess {
                objectName: "selectorInsetPlasticFace"
                material: slider.insetPlastic
            }
        }
    }

    function clampedIndex(value) {
        if (count <= 0)
            return -1;

        return Math.max(0, Math.min(count - 1, Number(value || 0)));
    }

    function handleTravel() {
        return nativeHorizontalStep ? horizontalTrack.travel : Math.max(0, slot.height - thumb.height);
    }

    function handleYForIndex(index) {
        const selected = index === undefined ? currentIndex : index;
        if (count <= 1 || selected < 0)
            return 0;

        return handleTravel()
            * clampedIndex(selected)
            / Math.max(1, count - 1);
    }

    function indexFromHandleY(handleY) {
        if (count <= 1)
            return 0;

        const travel = Math.max(1, handleTravel());
        const clampedY = Math.max(0, Math.min(travel, handleY));
        const fraction = clampedY / travel;

        return clampedIndex(Math.round(fraction * (count - 1)));
    }

    GohuText {
        anchors {
            horizontalCenter: parent.horizontalCenter
            top: parent.top
            topMargin: 13
        }

        visible: !slider.externalStepReadout
        rotation: -90
        transformOrigin: Item.Center
        text: slider.sideLabel
        font.pixelSize: 8
        color: slider.railInk
        opacity: 0.94
    }

    Item {
        id: scaleArea
        visible: !slider.rangeMode && !slider.nativeHorizontalStep

        anchors {
            top: parent.top
            bottom: parent.bottom
            left: parent.left
            right: parent.right
            topMargin: slider.externalStepReadout ? slider.compactVerticalRailInset : 38
            bottomMargin: slider.externalStepReadout ? slider.compactVerticalRailInset : 26
            leftMargin: 4
            rightMargin: 4
        }

        Repeater {
            model: slider.slimVerticalTrack ? 0 : slider.numericMode ? 5 : Math.min(slider.count, 13)

            Item {
                width: scaleArea.width
                height: 1
                y:
                    slider.numericMode
                    ? (scaleArea.height - 1) * index / 4
                    : slider.count <= 1
                    ? scaleArea.height / 2
                    : (
                        scaleArea.height - 1
                      ) * index
                        / Math.max(
                            1,
                            Math.min(slider.count, 13) - 1
                        )

                Rectangle {
                    width: index % 4 === 0 ? 8 : 5
                    height: 1
                    anchors.left: parent.left
                    color: slider.railInk
                    opacity: index % 4 === 0 ? 0.68 : 0.32
                }

                Rectangle {
                    width: index % 4 === 0 ? 8 : 5
                    height: 1
                    anchors.right: parent.right
                    color: slider.railInk
                    opacity: index % 4 === 0 ? 0.68 : 0.32
                }
            }
        }

        // F3 detent markings: tick and numeric label share the same
        // physical value position as the thumb (not an evenly spaced lie).
        Repeater {
            model: !slider.slimVerticalTrack && slider.stepMode && slider.validStepDomain
                ? Math.min(slider.stepDetentCount, 9) : 0

            Item {
                required property int index
                readonly property int detentIndex: slider.stepDetentCount <= 1
                    ? 0 : Math.round(index * (slider.stepDetentCount - 1)
                        / Math.max(1, Math.min(slider.stepDetentCount, 9) - 1))
                readonly property real tickValue:
                    slider.stepValueAtIndex(detentIndex)
                y: slot.y + slider.handleYForValue(tickValue)
                    + thumb.height / 2 - 1
                x: scaleArea.width - 5
                width: 6
                height: 2

                Rectangle {
                    width: 6
                    height: 2
                    color: slider.railInk
                    opacity: 0.80
                }

                GohuText {
                    visible: !slider.externalStepReadout
                    x: 10
                    anchors.verticalCenter: parent.verticalCenter
                    text: slider.valueText(parent.tickValue)
                    color: slider.railInk
                    font.pixelSize: 8
                    opacity: 0.85
                }
            }
        }

        Rectangle {
            id: slot
            objectName: slider.slimVerticalTrack ? "selectorSlimVerticalRail" : ""

            width: slider.slimVerticalTrack ? 5 : 12
            anchors {
                top: parent.top
                bottom: parent.bottom
                horizontalCenter: parent.horizontalCenter
            }

            radius: slider.slimVerticalTrack ? 2.5 : 6
            color: "#030205"
            readonly property bool metalCut: slider.slimVerticalTrack && slider.insetMetalVerticalTrack
            border.width: metalCut ? 0 : 1
            border.color: slider.slimVerticalTrack ? "#211a29" : "#35283D"
            Loader {
                anchors.fill: parent
                active: slot.visible && slot.metalCut
                sourceComponent: Px6MetalSlot {
                    objectName: "selectorMetalVerticalCut"
                }
            }
            Loader {
                anchors.fill: parent
                active: slot.visible && !slider.slimVerticalTrack && slider.trackPlastic !== null
                sourceComponent: PlasticControlRecess {
                    objectName: "selectorInsetVerticalTrack"
                    material: slider.trackPlastic
                    corner: 5
                }
            }

            Loader {
                objectName: "selectorCustomVerticalTrackPaint"
                anchors.fill: parent
                active: slot.visible && slider.verticalTrackPaint !== null
                sourceComponent: slider.verticalTrackPaint
            }

            // Paint light on the groove floor, not as an exterior shadow.
            Rectangle {
                id: verticalGrooveLight
                objectName: "selectorVerticalGrooveGlow"
                anchors.fill: parent
                anchors.margins: 2
                radius: Math.max(0, slot.radius - 2)
                visible: slider.verticalTrackPaint === null && slider.enabledSlider && !slider.quietVerticalGripLight && slider.verticalGrooveGlowColor.a > 0
                color: slider.verticalGrooveGlowColor
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: Qt.alpha(verticalGrooveLight.color, 0.08) }
                    GradientStop { position: 0.26; color: Qt.alpha(verticalGrooveLight.color, 0.34) }
                    GradientStop { position: 0.5; color: Qt.alpha(verticalGrooveLight.color, 0.62) }
                    GradientStop { position: 0.74; color: Qt.alpha(verticalGrooveLight.color, 0.34) }
                    GradientStop { position: 1; color: Qt.alpha(verticalGrooveLight.color, 0.08) }
                }
            }

            // A short-radius emission spill, not a second filled track or
            // frame. It follows the lit rail and dies before the next pocket.
            Canvas {
                id: px6TrackSpill
                objectName: "selectorPx6TrackSpill"
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.max(0, Math.min(slider.emissiveVerticalRail ? 16 : 12, slider.width - 2))
                y: Math.max(0, px6TrackLevel.y - width / 2)
                height: Math.max(0, slot.height - y)
                visible: px6TrackLevel.visible
                opacity: slider.emissiveVerticalRail ? .46 + .49 * slider.px6TravelLevel
                    : .17 + .53 * slider.px6TravelLevel
                readonly property color ink: slider.px6LevelInk
                readonly property real litHead: px6TrackLevel.y - y
                readonly property real litTail: Math.max(litHead, height - width / 2)
                onLitHeadChanged: requestPaint()
                onLitTailChanged: requestPaint()
                onInkChanged: requestPaint()
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                onVisibleChanged: if (visible) requestPaint()
                onAvailableChanged: if (available) requestPaint()

                onPaint: {
                    const ctx = getContext("2d");
                    ctx.reset();
                    if (width <= 0 || height <= 0) return;
                    const r = width / 2;
                    const core = Qt.alpha(ink, .93);
                    const soft = Qt.alpha(ink, slider.emissiveVerticalRail ? .65 : .48);
                    const edge = Qt.alpha(ink, slider.emissiveVerticalRail ? .24 : .14);
                    const dark = Qt.alpha(ink, 0);
                    const wash = ctx.createLinearGradient(0, 0, width, 0);
                    wash.addColorStop(0, dark);
                    wash.addColorStop(.22, edge);
                    wash.addColorStop(.36, soft);
                    wash.addColorStop(.5, core);
                    wash.addColorStop(.64, soft);
                    wash.addColorStop(.78, edge);
                    wash.addColorStop(1, dark);
                    ctx.fillStyle = wash;
                    ctx.fillRect(0, litHead, width, litTail - litHead);
                    const head = ctx.createRadialGradient(r, litHead, 0, r, litHead, r);
                    head.addColorStop(0, core);
                    head.addColorStop(.28, soft);
                    head.addColorStop(.56, edge);
                    head.addColorStop(1, dark);
                    ctx.fillStyle = head;
                    ctx.fillRect(0, 0, width, litHead);
                    const tail = ctx.createRadialGradient(r, litTail, 0, r, litTail, r);
                    tail.addColorStop(0, core);
                    tail.addColorStop(.28, soft);
                    tail.addColorStop(.56, edge);
                    tail.addColorStop(1, dark);
                    ctx.fillStyle = tail;
                    ctx.fillRect(0, litTail, width, height - litTail);
                }
            }

            // PX-6 paint follows the visible gain thumb, not the meter.
            // The recessed metal stays visible on both sides of this narrow line.
            Rectangle {
                id: px6TrackLevel
                objectName: "selectorPx6TrackLevel"
                width: Math.max(0, slot.width - 2.5)
                anchors.horizontalCenter: parent.horizontalCenter
                y: Math.min(slot.height - 1.5, Math.max(1.5, thumb.y + thumb.height / 2))
                height: Math.max(0, slot.height - y - 1.5)
                radius: width / 2
                color: slider.px6LevelInk
                opacity: slider.emissiveVerticalRail ? .65 + .35 * slider.px6TravelLevel
                    : .28 + .72 * slider.px6TravelLevel
                visible: slider.verticalTrackPaint === null && slider.quietVerticalGripLight && slider.slimVerticalTrack && slider.enabledSlider
                    && slider.px6TravelLevel > 0
            }

            RectangularShadow {
                anchors.fill: parent
                spread: 2
                z: -1
                opacity: slider.insetPlastic || slot.metalCut ? 0 : 0.30
                color: Colors.black
            }

            Rectangle {
                visible: slider.verticalTrackPaint === null && !slider.slimVerticalTrack && !verticalGrooveLight.visible
                width: 2
                anchors {
                    top: parent.top
                    bottom: parent.bottom
                    horizontalCenter: parent.horizontalCenter
                    topMargin: 6
                    bottomMargin: 6
                }

                color: slider.railInk
                gradient: Gradient {
                    orientation: Gradient.Vertical
                    GradientStop {
                        position: 0.0
                        color: slider.handleGradientEnabled
                               ? slider.handleGradientAccentColor
                               : slider.railInk
                    }
                    GradientStop {
                        position: 0.2
                        color: slider.handleGradientEnabled
                               ? slider.handleGradientAccentColor
                               : slider.railInk
                    }
                    GradientStop {
                        position: 1.0
                        color: slider.handleGradientEnabled
                               ? slider.handleGradientBaseColor
                               : slider.railInk
                    }
                }
                opacity: (slider.numericMode || slider.count > 0)
                    ? 0.48 : 0.14
            }

            // F2 VALUE: visual fill belongs to the live numeric position.
            // This is not a claim that an external operation completed.
            Rectangle {
                id: valueFill
                visible: slider.verticalTrackPaint === null && slider.numericMode && !slider.unpoweredMoldedSlider && !slider.slimVerticalTrack
                objectName: "selectorNumericFill"
                width: slider.energizedValueFill ? Math.max(4,slot.width-4) : 4
                x: (parent.width - width) / 2
                y: Math.max(0, Math.min(slot.height,
                    thumb.y + thumb.height / 2))
                height: slider.energizedValueFill && slider.liveFillFraction<=0 ? 0 : Math.max(0, slot.height - y)
                radius: 2
                color: slider.energizedValueFill
                    ? Qt.rgba(slider.valueFillColor.r+(1-slider.valueFillColor.r)*slider.liveFillFraction*0.20,
                              slider.valueFillColor.g+(1-slider.valueFillColor.g)*slider.liveFillFraction*0.20,
                              slider.valueFillColor.b+(1-slider.valueFillColor.b)*slider.liveFillFraction*0.20,1)
                    : slider.valueFillColor
                opacity: slider.enabledSlider ? (slider.energizedValueFill ? 0.80+0.20*slider.liveFillFraction : 0.72) : 0.20
                RectangularShadow {
                    objectName: "selectorNumericFillHalo"
                    visible: slider.energizedValueFill && slider.enabledSlider && valueFill.height>0
                    anchors.fill: parent
                    z: -1
                    radius: valueFill.radius
                    spread: 2+3*slider.liveFillFraction
                    color: slider.valueFillColor
                    opacity: 0.25+0.55*slider.liveFillFraction
                }
            }

            Repeater {
                model: slider.numericMode ? [] : (slider.activityPoints || [])

                Item {
                    required property int index
                    required property var modelData

                    readonly property int branchIndex:
                        Number(modelData.index || 0)
                    readonly property real intensity:
                        Math.max(
                            0,
                            Math.min(
                                1,
                                Number(modelData.intensity || 0)
                            )
                        )

                    width: 14
                    height: 7
                    anchors.horizontalCenter: parent.horizontalCenter
                    z: 5
                    visible: intensity > 0

                    y:
                        slider.count <= 1
                        ? (slot.height - height) / 2
                        : (
                            slot.height - height
                          )
                          * slider.clampedIndex(branchIndex)
                          / Math.max(1, slider.count - 1)

                    RectangularShadow {
                        anchors.centerIn: parent
                        width: 2
                        height: 2
                        radius: 1
                        spread: 2
                        opacity: 0.32 * parent.intensity
                        color: slider.activityGlowColor
                    }

                    RectangularShadow {
                        anchors.centerIn: parent
                        width: 1
                        height: 1
                        radius: 1
                        spread: 1
                        opacity: 0.92 * parent.intensity
                        color: slider.activityGlowColor
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor

                        onClicked: {
                            slider.indexRequested(parent.branchIndex);
                        }
                    }
                }
            }

            RectangularShadow {
                id: thumbGlow
                objectName: "selectorVerticalHandleGlow"
                visible: !slider.unpoweredMoldedSlider && !slider.quietVerticalGripLight
                readonly property bool gripEngaged: dragArea.pressed || dragArea.containsMouse

                x: thumb.x
                y: thumb.y
                width: thumb.width
                height: thumb.height
                transform: Scale {
                    origin.x: thumbGlow.width / 2; origin.y: thumbGlow.height * slider.verticalGripPositionFraction
                    xScale: slider.verticalHandlePaintWidthScale
                    yScale: slider.verticalHandlePaintHeightScale
                }
                z: 2
                readonly property bool illuminatedTrack: slider.verticalGrooveGlowColor.a > 0
                spread: illuminatedTrack ? (dragArea.pressed ? 7 : 5) : (dragArea.pressed ? 3 : 5)
                opacity: illuminatedTrack ? (dragArea.pressed ? 0.86 : dragArea.containsMouse ? 0.78 : 0.43)
                    : (dragArea.pressed ? 0.42 : 0.62)
                color: illuminatedTrack ? (dragArea.pressed ? slider.handlePressedGlowColor
                        : dragArea.containsMouse ? slider.interactionHoverColor : slider.handleGlowColor)
                    : slider.handlePressedGlowColor.a > 0
                        ? (dragArea.pressed ? slider.handlePressedGlowColor : slider.handleGlowColor)
                        : slider.gripInk(dragArea.containsMouse, dragArea.pressed, slider.handleGlowColor, Colors.orange)
            }

            // Local luminous spill under the cap; its existing face,
            // rolled edge, hover and press pigments are not repainted.
            Loader {
                id: exposedGripHalo
                z: 2
                active: slider.emissiveVerticalRail && slider.quietVerticalGripLight
                    && slider.enabledSlider && slot.visible && thumb.visible
                x: thumb.x + (thumb.width - width) / 2
                y: thumb.y + (thumb.height - height) / 2
                width: Math.min(slider.width, thumb.width + 10)
                height: width
                transform: Scale {
                    origin.x: exposedGripHalo.width / 2
                    origin.y: (exposedGripHalo.height - thumb.height) / 2
                        + thumb.height * slider.verticalGripPositionFraction
                    xScale: slider.verticalHandlePaintWidthScale
                    yScale: slider.verticalHandlePaintHeightScale
                }
                sourceComponent: Canvas {
                    objectName: "selectorPx6GripHalo"
                    readonly property color ink: slider.gripInk(
                        dragArea.containsMouse, dragArea.pressed, slider.px6LevelInk, Colors.yellow)
                    readonly property real strength: dragArea.pressed ? .98
                        : dragArea.containsMouse ? .86 : .72
                    onInkChanged: requestPaint()
                    onStrengthChanged: requestPaint()
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()
                    onAvailableChanged: if (available) requestPaint()
                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.reset();
                        if (width < 1 || height < 1) return;
                        const r = width / 2;
                        const glow = ctx.createRadialGradient(r, r, 0, r, r, r);
                        glow.addColorStop(0, Qt.alpha(ink, strength));
                        glow.addColorStop(.54, Qt.alpha(ink, strength));
                        glow.addColorStop(.71, Qt.alpha(ink, strength * .66));
                        glow.addColorStop(.88, Qt.alpha(ink, strength * .23));
                        glow.addColorStop(1, Qt.alpha(ink, 0));
                        ctx.fillStyle = glow;
                        ctx.fillRect(0, 0, width, height);
                    }
                }
            }

            Rectangle {
                id: thumb

                objectName: "selectorHardwareThumb"
                width: slider.hardwareThumbWidth
                height: slider.hardwareThumbLength
                radius: slider.slimVerticalTrack ? width / 2 : 3
                Binding on width {
                    when: slider.slimVerticalTrack
                    value: Math.min(14, Math.max(8, slider.width - 2))
                }
                Binding on height {
                    when: slider.slimVerticalTrack
                    value: thumb.width
                }
                anchors.horizontalCenter: parent.horizontalCenter
                z: 3

                // During a direct pilot drag, follow actual pointer travel
                // between discrete detents; only the requested index snaps.
                y: slider.stepMode
                    ? slider.handleYForValue(slider.stepPreviewActive
                        ? slider.pendingStepValue : slider.currentValue)
                    : slider.valueMode
                    ? (slider.valueDragActive && dragArea.hasMoved
                        ? slider.valueDragHandleY
                        : slider.handleYForValue(slider.currentValue))
                    : slider.previewActive && dragArea.hasMoved
                    ? slider.previewHandleY
                    : slider.handleYForIndex(slider.displayedIndex)

                transform: Scale {
                    origin.x: thumb.width / 2; origin.y: thumb.height * slider.verticalGripPositionFraction
                    xScale: slider.verticalHandlePaintWidthScale
                    yScale: slider.verticalHandlePaintHeightScale
                }
                scale: dragArea.pressed ? 0.97 : 1.0
                readonly property color restingInk: slider.handleGradientEnabled
                    ? slider.handleGradientBaseColor : slider.materialPigment(slider.handleColor)
                // PX-6 feedback is confined to the physical thumb. The level-colored
                // edge also carries keyboard focus instead of a track-sized box.
                readonly property bool poweredIdle: slider.quietVerticalGripLight
                    && slider.enabledSlider && !thumbGlow.gripEngaged
                color: slider.emissiveVerticalRail ? (slider.enabledSlider ? "#e2e0e4" : "#766f7b")
                    : slider.gripInk(dragArea.containsMouse, dragArea.pressed,
                        poweredIdle ? Qt.tint(restingInk, Qt.alpha(slider.px6LevelInk, .29)) : restingInk, Colors.yellow)
                border.width: 1
                border.color: poweredIdle
                    ? Qt.tint(restingInk, Qt.alpha(slider.px6LevelInk, slider.activeFocus ? 1 : .91))
                    : slider.gripInk(dragArea.containsMouse, dragArea.pressed, restingInk, Colors.orange)

                gradient: slider.facetedJoystickGrip || slider.emissiveVerticalRail ? finish : null
                GripFaceGradient { id: finish; pigment: thumb.color; powered: slider.enabledSlider }
                GripSideFacets {
                    objectName: "selectorVerticalGripFacets"
                    anchors.fill: parent
                    visible: slider.facetedJoystickGrip
                    opacity: slider.enabledSlider ? 1 : 0.55
                    pigment: thumb.color
                }

                Rectangle {
                    objectName: "selectorVerticalHandleLightRim"
                    anchors.fill: parent
                    anchors.margins: 1
                    radius: 2
                    color: "transparent"
                    visible: thumbGlow.illuminatedTrack && slider.enabledSlider
                    border.width: dragArea.pressed || dragArea.containsMouse ? 2 : 1
                    border.color: Qt.lighter(thumbGlow.color, dragArea.pressed ? 1.58 : 1.27)
                    opacity: dragArea.pressed ? 1 : dragArea.containsMouse ? 0.9 : 0.58
                }

                Shapes.Shape {
                    id: thumbGradientInk
                    anchors.fill: parent
                    anchors.margins: 1
                    visible: slider.handleGradientEnabled && !dragArea.pressed

                    Shapes.ShapePath {
                        strokeWidth: -1
                        fillGradient: Shapes.RadialGradient {
                            centerX: slider.handleGradientTopRight
                                ? thumbGradientInk.width : 0
                            centerY: 0
                            centerRadius: Math.max(
                                28, thumbGradientInk.width * 1.1)
                            focalX: centerX
                            focalY: centerY
                            GradientStop {
                                position: 0.0
                                color: slider.handleGradientAccentColor
                            }
                            GradientStop {
                                position: 0.2
                                color: slider.handleGradientAccentColor
                            }
                            GradientStop {
                                position: 1.0
                                color: slider.handleGradientBaseColor
                            }
                        }

                        startX: 0; startY: 0
                        PathLine { x: thumbGradientInk.width; y: 0 }
                        PathLine {
                            x: thumbGradientInk.width
                            y: thumbGradientInk.height
                        }
                        PathLine { x: 0; y: thumbGradientInk.height }
                        PathLine { x: 0; y: 0 }
                    }
                }

                Rectangle {
                    objectName: "selectorPx6GripFaceWash"
                    anchors.fill: parent
                    anchors.margins: 1
                    radius: width / 2
                    visible: slider.emissiveVerticalRail && slider.enabledSlider
                    antialiasing: true
                    color: Qt.alpha(slider.gripInk(dragArea.containsMouse, dragArea.pressed,
                        slider.px6LevelInk, Colors.yellow),
                        thumbGlow.gripEngaged ? VisualLanguage.metalCapActiveWashOpacity
                            : VisualLanguage.metalCapIdleWashOpacity)
                }

                Rectangle {
                    anchors {
                        left: parent.left
                        right: parent.right
                        top: parent.top
                    }

                    anchors.leftMargin: 3
                    anchors.rightMargin: 3
                    anchors.topMargin: 3
                    height: 2
                    radius: 1
                    color: dragArea.pressed ? Colors.black : Colors.white
                    opacity: 0.48
                }

                Rectangle {
                    anchors {
                        left: parent.left
                        right: parent.right
                        bottom: parent.bottom
                    }

                    anchors.leftMargin: 3
                    anchors.rightMargin: 3
                    anchors.bottomMargin: 3
                    height: 3
                    radius: 1
                    color: Colors.black
                    opacity: 0.72
                }

                Column {
                    visible: !slider.slimVerticalTrack
                    anchors.centerIn: parent
                    spacing: slider.responsiveHardware ? Math.max(1,Math.min(4,(thumb.height-14)/5)) : 4

                    Repeater {
                        model: 5

                        Rectangle {
                            width: slider.responsiveHardware ? Math.max(6,Math.min(16,thumb.width-8)) : 16
                            height: slider.responsiveHardware && thumb.height<34 ? 1 : 2
                            radius: 1
                            color: dragArea.pressed
                                   ? Colors.black
                                   : Colors.black
                            opacity: 0.58
                        }
                    }
                }

                Behavior on y {
                    // A track click animates toward the initial target.
                    // The first real drag takes over at the visible position.
                    enabled: slider.stepMode || !dragArea.pressed
                        || ((slider.indexPilot || slider.valueMode)
                            && !dragArea.hasMoved)

                    NumberAnimation {
                        duration: 110
                        easing.type: slider.stepMode
                            ? Easing.OutQuad : Easing.OutBack
                        easing.overshoot: slider.stepMode ? 0 : 0.7
                    }
                }

                Behavior on scale {
                    NumberAnimation {
                        duration: 70
                        easing.type: Easing.OutQuad
                    }
                }
            }

            MouseArea {
                id: dragArea

                anchors {
                    top: parent.top
                    bottom: parent.bottom
                    horizontalCenter: parent.horizontalCenter
                }

                width: slider.width
                enabled: !slider.nativeHorizontalStep && (slider.numericMode
                    ? slider.enabledSlider
                    : slider.count > 0
                        && (!slider.indexPilot || slider.enabledSlider))
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton
                preventStealing: slider.horizontalStep
                cursorShape: slider.enabledSlider
                             ? (slider.horizontalStep ? Qt.SizeHorCursor : Qt.SizeVerCursor)
                             : Qt.ArrowCursor

                property real dragOffset: 0
                property real pressStartY: 0
                property bool hasMoved: false

                onPressed: function(mouse) {
                    const localY = mapToItem(slot, mouse.x, mouse.y).y;
                    const handleTop = thumb.y;
                    const handleBottom = thumb.y + thumb.height;

                    dragOffset =
                        localY >= handleTop
                        && localY <= handleBottom
                        ? localY - handleTop
                        : thumb.height / 2;

                    if (slider.stepMode) {
                        slider.forceActiveFocus();
                        hasMoved = false;
                        pressStartY = localY;
                        slider.beginStepPreview(localY - dragOffset);
                        return;
                    }

                    if (slider.valueMode) {
                        slider.forceActiveFocus();
                        hasMoved = false;
                        pressStartY = localY;
                        slider.valueDragHandleY = thumb.y;
                        slider.lastDragRequestedValue = null;
                        slider.valueDragActive = true;
                        slider.requestDragValue(localY - dragOffset);
                        return;
                    }

                    const index = slider.indexFromHandleY(
                        localY - dragOffset
                    );

                    if (slider.indexPilot) {
                        slider.forceActiveFocus();
                        slider.previewCancelled = false;
                        hasMoved = false;
                        pressStartY = localY;
                        slider.previewHandleY = thumb.y;
                        slider.previewIndex = index;
                        // Latch independently of pressed until the release
                        // handler finishes dispatching the commit request.
                        slider.previewGestureActive = true;
                        return;
                    }

                    if (index >= 0 && index !== slider.currentIndex)
                        slider.indexRequested(index);
                }

                onPositionChanged: function(mouse) {
                    if (!pressed)
                        return;

                    const localY = mapToItem(slot, mouse.x, mouse.y).y;

                    if (slider.stepMode) {
                        if (!slider.stepCancelled && slider.stepGestureActive)
                            slider.pendingStepValue = slider.stepValueForHandleY(
                                localY - dragOffset);
                        return;
                    }

                    if (slider.valueMode) {
                        if (!hasMoved && Math.abs(localY - pressStartY) > 2) {
                            const visibleY = thumb.y;
                            slider.valueDragHandleY = visibleY;
                            dragOffset = localY - visibleY;
                            hasMoved = true;
                        }
                        if (hasMoved) {
                            slider.valueDragHandleY = Math.max(
                                0, Math.min(slider.handleTravel(),
                                    localY - dragOffset));
                            slider.requestDragValue(slider.valueDragHandleY);
                        }
                        return;
                    }

                    if (slider.indexPilot) {
                        if (slider.previewCancelled)
                            return;
                        if (!hasMoved && Math.abs(localY - pressStartY) > 2) {
                            // Capture thumb's live animated position rather
                            // than jumping from an old or future index.
                            const visibleY = thumb.y;
                            slider.previewHandleY = visibleY;
                            dragOffset = localY - visibleY;
                            hasMoved = true;
                        }
                        if (hasMoved) {
                            slider.previewHandleY = Math.max(
                                0, Math.min(slider.handleTravel(),
                                    localY - dragOffset));
                            slider.previewIndex =
                                slider.indexFromHandleY(slider.previewHandleY);
                        }
                        return;
                    }

                    const index = slider.indexFromHandleY(
                        localY - dragOffset
                    );

                    if (index >= 0 && index !== slider.currentIndex)
                        slider.indexRequested(index);
                }

                onReleased: {
                    if (slider.stepMode) {
                        // Keep the detent preview latched while sending the
                        // final request, preventing the old-index flick.
                        const next = slider.stepCancelled
                            ? null : slider.pendingStepValue;
                        if (next !== null
                                && next !== slider.reportedValue(slider.currentValue))
                            slider.valueRequested(next);
                        slider.stepGestureActive = false;
                        slider.stepCancelled = false;
                        hasMoved = false;
                        return;
                    }
                    if (slider.valueMode) {
                        slider.valueDragActive = false;
                        slider.valueDragHandleY = -1;
                        slider.lastDragRequestedValue = null;
                        hasMoved = false;
                        return;
                    }
                    if (!slider.indexPilot)
                        return;
                    const finalIndex = slider.previewCancelled
                        ? -1 : slider.previewIndex;
                    // Keep the preview's visual position latched WHILE the
                    // owner handles the release request. GitService.selectRemote
                    // acknowledges its new index synchronously, so when the
                    // latch drops there is no frame targeting the old index.
                    if (finalIndex >= 0 && finalIndex !== slider.currentIndex)
                        slider.indexRequested(finalIndex);
                    slider.previewGestureActive = false;
                    slider.previewIndex = -1;
                    slider.previewHandleY = -1;
                    slider.previewCancelled = false;
                    hasMoved = false;
                }

                onCanceled: {
                    if (slider.stepMode) {
                        slider.cancelStepPreview();
                        hasMoved = false;
                    } else if (slider.valueMode) {
                        // Live numeric requests already acknowledged by the
                        // owner are not undone by pointer cancellation.
                        slider.valueDragActive = false;
                        slider.valueDragHandleY = -1;
                        slider.lastDragRequestedValue = null;
                        hasMoved = false;
                    } else if (slider.indexPilot) {
                        slider.cancelIndexPreview();
                        hasMoved = false;
                    }
                }

                onWheel: function(wheel) {
                    if (slider.stepMode) {
                        if (slider.enabledSlider)
                            slider.requestStepDelta(wheel.angleDelta.y > 0 ? 1 : -1);
                        wheel.accepted = true;
                        return;
                    }
                    if (slider.valueMode) {
                        if (slider.enabledSlider)
                            slider.stepValue(wheel.angleDelta.y > 0 ? 1 : -1);
                        wheel.accepted = true;
                        return;
                    }
                    // Never leak a wheel event through the test overlay
                    // while a preview drag is owning pointer interaction.
                    if (slider.indexPilot && pressed) {
                        wheel.accepted = true;
                        return;
                    }
                    if (!slider.enabledSlider)
                        return;

                    const step = wheel.angleDelta.y > 0 ? -1 : 1;
                    const base = slider.currentIndex >= 0
                        ? slider.currentIndex
                        : 0;
                    const index = slider.clampedIndex(base + step);

                    if (index !== slider.currentIndex)
                        slider.indexRequested(index);

                    wheel.accepted = true;
                }
            }
        }
    }

    // A real horizontal STEP surface. Y-oriented legacy guides and thumb
    // stay untouched; both surfaces still share the same detent/owner logic.
    Item {
        id: horizontalTrack
        objectName: "selectorHorizontalTrack"
        visible: slider.nativeHorizontalStep
        anchors.fill: parent
        anchors.margins: slider.horizontalTrackInset
        readonly property real thumbWidth: Math.min(18, Math.max(8, height * 0.72), Math.max(8, width * 0.1))
        readonly property real travel: Math.max(0, width - thumbWidth)
        readonly property real lead: thumbWidth / 2
        readonly property real logicalX: travel - slider.handleYForValue(
            slider.stepPreviewActive ? slider.pendingStepValue : slider.currentValue)
        function handleYAt(x) {
            return travel - (x - pointer.dragOffset);
        }

        Loader {
            anchors.fill: horizontalGroove
            active: horizontalTrack.visible && slider.enabledSlider
                && !slider.unpoweredMoldedSlider && slider.horizontalGrooveGlowColor.a > 0
            sourceComponent: RectangularShadow {
                objectName: "selectorHorizontalGrooveGlow"
                radius: 2
                spread: 2
                blur: 5
                color: slider.horizontalGrooveGlowColor
                opacity: 0.42
            }
        }
        Rectangle {
            id: horizontalGroove
            x: horizontalTrack.lead
            y: Math.round((parent.height - height) / 2)
            width: horizontalTrack.travel
            height: 5
            radius: 2
            color: "#070509"
            border.color: "#453649"
            border.width: slider.slimHorizontalMetalTrack ? 0 : 1
            Px6MetalSlot {
                objectName: "selectorMetalHorizontalCut"
                visible: slider.slimHorizontalMetalTrack
                anchors.centerIn: parent
                width: horizontalGroove.height
                height: horizontalGroove.width
                rotation: 90
            }
            Loader {
                anchors.fill: parent
                active: horizontalTrack.visible && !slider.slimHorizontalMetalTrack && slider.trackPlastic !== null
                sourceComponent: PlasticControlRecess {
                    objectName: "selectorInsetHorizontalTrack"
                    material: slider.trackPlastic
                }
            }
        }
        Rectangle {
            objectName: "selectorHorizontalProgressFill"
            x: horizontalTrack.lead
            y: Math.round((parent.height - height) / 2)
            width: Math.max(0, horizontalTrack.logicalX)
            height: slider.slimHorizontalMetalTrack ? 2 : 3
            radius: 1
            color: slider.valueFillColor
            visible: !slider.horizontalTrackGradient && slider.horizontalTrackPaint === null && !slider.unpoweredMoldedSlider
                && (!slider.slimHorizontalMetalTrack || slider.enabledSlider)
            opacity: slider.enabledSlider ? (slider.slimHorizontalMetalTrack ? 0.58 : 0.7) : 0.35
        }
        Loader {
            objectName: "selectorCustomHorizontalTrackPaint"
            x: horizontalGroove.x; y: horizontalGroove.y
            width: Math.floor(horizontalGroove.width); height: horizontalGroove.height
            active: horizontalTrack.visible && slider.horizontalTrackPaint !== null
            sourceComponent: slider.horizontalTrackPaint
        }
        // Existing users never construct the opt-in semantic art.
        Loader {
            anchors.fill: parent
            active: !!slider.horizontalTrackGradient && horizontalTrack.visible
            sourceComponent: Item {
                Item {
                    objectName: "selectorHorizontalSemanticClip"
                    width: slider.horizontalTrackGradientFill
                        ? horizontalTrack.lead + Math.max(0,Math.min(horizontalTrack.travel,horizontalTrack.logicalX))
                        : parent.width
                    height: parent.height
                    clip: slider.horizontalTrackGradientFill
                    Rectangle {
                        id: semanticRail
                        objectName: "selectorHorizontalSemanticTrack"
                        x: horizontalTrack.lead
                        y: Math.round((parent.height-height)/2)
                        width: horizontalTrack.travel
                        height: 3
                        radius: 1
                        antialiasing: true
                        color: "transparent"
                        gradient: slider.horizontalTrackGradient
                        layer.enabled:visible&&!!slider.horizontalSemanticEffect
                        layer.effect:slider.horizontalSemanticEffect
                        // The molded rail/grip remain visible in bypass. No colored
                        // active scale is implied when the owner cannot adjust.
                        visible: !!slider.horizontalTrackGradient && horizontalTrack.visible && slider.enabledSlider
                            && !slider.unpoweredMoldedSlider && width > 0
                    }
                }
                Rectangle {
                    objectName: "selectorHorizontalNeutralMark"
                    width: 1; height: 5
                    x: Math.round(horizontalTrack.lead + horizontalTrack.travel - slider.handleYForValue(0))
                    y: Math.round((horizontalTrack.height-height)/2)
                    color: "#e8e6eb"
                    visible: semanticRail.visible && slider.horizontalTrackNeutralMark
                        && slider.minimumValue < 0 && slider.maximumValue > 0
                }
            }
        }
        Repeater {
            model: slider.validStepDomain && !slider.slimHorizontalMetalTrack ? Math.min(slider.stepDetentCount, 9) : 0
            Rectangle {
                objectName: "selectorHorizontalTick"
                required property int index
                readonly property int detent: Math.round(index * (slider.stepDetentCount - 1)
                    / Math.max(1, Math.min(slider.stepDetentCount, 9) - 1))
                x: horizontalTrack.lead + horizontalTrack.travel
                    - slider.handleYForValue(slider.stepValueAtIndex(detent))
                y: 1
                width: 1
                height: index % 2 === 0 ? 4 : 2
                color: slider.horizontalTickColor
                opacity: slider.enabledSlider ? 0.68 : 0.3
            }
        }
        Loader {
            anchors.fill: horizontalThumb
            transform: Scale { origin.x: horizontalThumb.width / 2; xScale: Math.max(.2,Math.min(1,slider.horizontalHandlePaintWidthScale)) }
            active: slider.nativeHorizontalStep && slider.enabledSlider
                && slider.horizontalHandleArtwork === null
                && !slider.slimHorizontalMetalTrack && slider.handlePressedGlowColor.a > 0
            sourceComponent: RectangularShadow {
                objectName: "selectorHorizontalHandleGlow"
                anchors.fill: parent
                color: pointer.pressed ? slider.handlePressedGlowColor
                    : horizontalThumb.gripHovered && slider.horizontalHandleHoverGlowColor.a > 0
                        ? slider.horizontalHandleHoverGlowColor : slider.handleGlowColor
                spread: pointer.pressed ? 4 : 3
                opacity: pointer.pressed ? 0.64 : 0.44
            }
        }
        Rectangle {
            id: horizontalThumb
            objectName: "selectorHorizontalThumb"
            transform: Scale { origin.x: horizontalThumb.width / 2; xScale: Math.max(.2,Math.min(1,slider.horizontalHandlePaintWidthScale)) }
            width: horizontalTrack.thumbWidth
            height: Math.max(0, parent.height - 2)
            y: 1
            x: horizontalTrack.logicalX
            radius: 2
            readonly property bool gripHovered: pointer.containsMouse
                && (slider.horizontalHandleHoverGlowColor.a === 0
                    || (pointer.mouseX >= x && pointer.mouseX <= x + width
                        && pointer.mouseY >= y && pointer.mouseY <= y + height))
            readonly property bool hasHoverInk: gripHovered && !pointer.pressed && slider.horizontalHandleHoverGlowColor.a > 0
            readonly property color faceInk: hasHoverInk ? slider.horizontalHandleHoverGlowColor
                : slider.gripInk(gripHovered, pointer.pressed, slider.materialPigment(slider.handleColor), Colors.yellow)
            color: slider.slimHorizontalMetalTrack || slider.horizontalHandleArtwork !== null ? "transparent" : faceInk
            border.width: slider.slimHorizontalMetalTrack || slider.horizontalHandleArtwork !== null ? 0 : 1
            border.color: hasHoverInk ? slider.horizontalHandleHoverGlowColor
                : slider.gripInk(gripHovered, pointer.pressed, slider.materialPigment(slider.handleColor), Colors.orange)
            opacity: slider.slimHorizontalMetalTrack || slider.enabledSlider || slider.unpoweredMoldedSlider ? 1 : 0.65
            readonly property bool usesFacetedFinish: slider.horizontalHandleArtwork === null
                && !slider.slimHorizontalMetalTrack && slider.facetedJoystickGrip
            gradient: usesFacetedFinish ? horizontalFinish : null
            Rectangle {
                id: smallRoundGrip
                objectName: "selectorHorizontalThinMetalGrip"
                visible: slider.slimHorizontalMetalTrack && slider.horizontalHandleArtwork === null
                anchors.centerIn: parent
                width: Math.max(0,Math.min(7,parent.width-1,parent.height))
                height: width
                radius: width/2
                antialiasing: true
                color: slider.enabledSlider ? "#e2e0e4" : "#766f7b"
                border.width: 1
                border.color: slider.enabledSlider
                    ? slider.gripInk(horizontalThumb.gripHovered,pointer.pressed,
                        slider.activeFocus ? slider.focusBorderColor : slider.accentColor,Colors.magenta)
                    : "#453d4a"
                gradient: GripFaceGradient { pigment: smallRoundGrip.color; powered: slider.enabledSlider }
            }
            GripFaceGradient { id: horizontalFinish; pigment: horizontalThumb.color; powered: slider.enabledSlider }
            GripSideFacets {
                objectName: "selectorHorizontalGripFacets"
                anchors.fill: parent
                visible: horizontalThumb.usesFacetedFinish
                opacity: slider.enabledSlider ? 1 : 0.55
                pigment: horizontalThumb.color
            }
            Loader {
                objectName: "selectorCustomHorizontalHandleArtwork"
                anchors.fill: parent
                active: horizontalTrack.visible && slider.horizontalHandleArtwork !== null
                sourceComponent: slider.horizontalHandleArtwork
            }
            Row {
                visible: !slider.slimHorizontalMetalTrack && slider.horizontalHandleArtwork === null
                anchors.centerIn: parent
                spacing: 2
                Repeater {
                    model: horizontalThumb.width >= 13 ? 3 : 1
                    Rectangle {
                        width: 1
                        height: Math.max(1, horizontalThumb.height * 0.47)
                        radius: 1
                        color: Colors.black
                        opacity: 0.65
                    }
                }
            }
        }
        MouseArea {
            id: pointer
            anchors.fill: parent
            hoverEnabled: slider.standardInteractionInk
            enabled: slider.nativeHorizontalStep && slider.enabledSlider && horizontalTrack.travel > 0
            acceptedButtons: Qt.LeftButton
            preventStealing: true
            cursorShape: enabled ? Qt.SizeHorCursor : Qt.ArrowCursor
            property real dragOffset: 0
            onPressed: function(mouse) {
                slider.forceActiveFocus();
                dragOffset = mouse.x >= horizontalThumb.x && mouse.x <= horizontalThumb.x + horizontalThumb.width
                    ? mouse.x - horizontalThumb.x : horizontalTrack.lead;
                slider.beginStepPreview(horizontalTrack.handleYAt(mouse.x));
            }
            onPositionChanged: function(mouse) {
                if (pressed && slider.stepPreviewActive)
                    slider.pendingStepValue = slider.stepValueForHandleY(horizontalTrack.handleYAt(mouse.x));
            }
            onReleased: {
                const next = slider.stepPreviewActive ? slider.pendingStepValue : null;
                if (next !== null && next !== slider.reportedValue(slider.currentValue))
                    slider.valueRequested(next);
                slider.stepGestureActive = false;
                slider.stepCancelled = false;
            }
            onCanceled: slider.cancelStepPreview()
            onWheel: function(wheel) {
                const delta = wheel.angleDelta.y || wheel.angleDelta.x;
                if (delta !== 0)
                    slider.requestStepDelta(delta > 0 ? 1 : -1);
                wheel.accepted = true;
            }
        }
    }

    // The current value readout remains committed; preview floats beside
    // the handle only while a different index is being explored.
    GohuText {
        visible: slider.previewActive
            && slider.previewIndex >= 0
            && slider.previewIndex !== slider.currentIndex
        x: slider.width + 8
        y: Math.max(38, Math.min(slider.height - height - 26,
            scaleArea.y + thumb.y + thumb.height / 2 - height / 2))
        text: "PRE // " + slider.indexLabel(slider.previewIndex)
        font.pixelSize: 9
        color: Colors.yellow
        layer.enabled: visible
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: Colors.orange
            shadowOpacity: 0.64
            shadowBlur: 0.64
        }
    }

    // F5 RANGE lives on a separate internal visual surface, so legacy
    // selectors never acquire additional MouseAreas or selection signals.
    SelectorRangeSurface {
        id: rangeSurface
        anchors.fill: parent
        z: 10
        visible: slider.rangeMode
        enabledControl: slider.enabledSlider && slider.rangeMode
        minimumValue: slider.minimumValue
        maximumValue: slider.maximumValue
        lowerValue: slider.lowerValue
        upperValue: slider.upperValue
        rangeStep: slider.rangeStep
        valueDecimals: slider.valueDecimals
        valueSuffix: slider.valueSuffix
        accentColor: slider.accentColor
        lowerColor: slider.rangeLowerColor
        upperColor: slider.rangeUpperColor
        onRangeRequested: function(lower, upper) {
            slider.rangeRequested(lower, upper);
        }
    }

    Rectangle {
        anchors.fill: parent
        z: 12
        visible: !slider.rangeMode && !slider.quietVerticalGripLight && !slider.slimHorizontalMetalTrack
            && (slider.indexPilot || slider.numericMode)
            && slider.activeFocus && !slider.unpoweredMoldedSlider
        color: "transparent"
        radius: slider.radius
        border.width: 2
        border.color: slider.focusBorderColor
    }

    GohuText {
        visible: !slider.rangeMode && !slider.externalStepReadout
            && (slider.numericMode || slider.showIndexReadout)
        anchors {
            horizontalCenter: parent.horizontalCenter
            bottom: parent.bottom
            bottomMargin: 8
        }

        text: slider.numericMode
            ? slider.valueText(slider.currentValue)
            : slider.currentIndex >= 0
            ? String(slider.currentIndex + 1)
            : "—"
        font.pixelSize: 8
        color: slider.railInk
        opacity: 0.72
    }
}
