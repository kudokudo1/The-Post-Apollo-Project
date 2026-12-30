import QtQuick
import QtQuick.Effects

Item {
    id: dialRoot
    property string documentSelectionRole:"exclude"

    property string labelText: "SELECT"
    property color titleColor: Colors.magenta
    property int titlePixelSize: 10
    property real idleRingGlowStrength: forestSpeechFace ? (speechCaptureActive ? 0.85 : 0.22) : 0.28
    property string readoutUnit: ""
    // Opt-in interval stopwatch face. The owner supplies observed timing;
    // the existing rotary input/keyboard machinery remains authoritative.
    property bool showInstrumentChassis: true
    // Tight console slots can add a passive plate without rescaling inputs.
    property var fixedBackplateColor: null
    property bool preserveUnplatedDialScale: false
    property string chassisStyle: "square"
    property real chassisClearance: forestSpeechFace ? 4.5 : 10
    property bool showChassisScrews: true
    property color screwColor: "#40899b"
    property real screwColorStrength: 0.75
    readonly property real mountingClearance: showInstrumentChassis && !preserveUnplatedDialScale ? Math.max(0,Math.min(40,chassisClearance)) : 0
    // Legacy knob artwork keeps its original coordinate/input mapping; the
    // mount and labels are sized in the actual allocated logical pixels.
    readonly property real legacyStageScale: compactFace ? Math.max(0.01,Math.min(width/116,height/116,(width-2*mountingClearance)/106,(height-2*mountingClearance)/106)) : Math.max(0.01,Math.min(width/136,height/160,(width-2*mountingClearance)/106,(height-34-2*mountingClearance)/106))
    readonly property real automotivePlateSize: Math.max(0,Math.floor(Math.min(width,height-34)))
    property string stopwatchArmStyle: "tapered"
    property real stopwatchArmReach: 95
    property string stopwatchGaugeStyle: "segmented"
    property string stopwatchScaleStyle: "ticks"
    property bool stopwatchFace: false
    property bool stopwatchActive: false
    property real stopwatchFraction: -1
    property bool stopwatchFlash: false
    property real stopwatchSetSeconds: currentValue
    readonly property real stopwatchVisualFraction: stopwatchActive
        ? Math.max(0,Math.min(1,stopwatchFraction))
        : rotating ? Math.max(0,Math.min(1,(previewNumericValue-minimumValue)/Math.max(1,maximumValue-minimumValue))) : 1
    readonly property int stopwatchLitSegments: Math.ceil(30*stopwatchVisualFraction)
    // Shared hardware-label defaults: numeric markings must be readable even
    // on the smaller Radio navigation encoder. Other dials may override.
    property int numericLabelPixelSize: 10
    property int textLabelPixelSize: 8
    property int readoutPixelSize: 11
    property var options: forestSpeechFace ? ["TALK","NEUTRAL","MIC"] : []
    property var displayOptions: []
    // "discrete" preserves the accepted Git behavior. "continuous" exposes
    // a numerical range; "zones" assigns names to angular regions. Neither
    // free-position variant snaps on pointer release.
    property string selectorMode: "discrete"
    // Compact bounded discrete variant; original circular consumers unchanged.
    // Shared Forest speech artwork preset. Selection is presentation only;
    // the mounting owner supplies all activation and capture permission.
    property bool forestSpeechFace: false
    property bool speechCaptureActive: false
    property bool compactFace: forestSpeechFace
    property bool boundedDetents: forestSpeechFace
    property bool activationEnabled: false
    property Component centerArtwork: forestSpeechFace ? forestSpeechArtwork : null
    signal activationPressed()
    signal activationRequested()
    signal activationCanceled()
    Component {
        id: forestSpeechArtwork
        Item {
            Row {
                visible: dialRoot.currentIndex===0
                anchors.centerIn: parent
                height:44; spacing:4
                Repeater {
                    model:[15,32,44,27,15]
                    Rectangle {
                        required property int modelData
                        width:6; height:modelData; y:(44-height)/2; radius:3
                        color:Colors.cyan
                    }
                }
            }
            GohuText {
                visible:dialRoot.currentIndex===2
                anchors.centerIn:parent
                text:"🗣︎"; textFormat:Text.PlainText
                font.pixelSize:54; color:Colors.omnitrix
            }
            Rectangle {
                visible:dialRoot.currentIndex===1
                anchors.centerIn:parent
                width:26; height:26; radius:13
                color:"transparent"; border.color:Colors.white; border.width:5
            }
        }
    }
    // QtQuick angles are screen-oriented: 0 = right, +90 = down.
    // By default, center the unused portion of any bounded arc at 6 o'clock.
    // With a 300° sweep the active interval is 120°..420°: the 60°
    // dead zone runs from 60°..120°, centered at +90° (straight down).
    // Owners may override arcStartAngle for deliberately asymmetric dials.
    property real arcStartAngle: forestSpeechFace ? -150 : 90 + (360 - boundedSweep) / 2
    property real arcSweepAngle: forestSpeechFace ? 120 : 300
    readonly property real boundedSweep: Math.max(1, Math.min(359, arcSweepAngle))
    property real minimumValue: 0
    property real maximumValue: 100
    property real currentValue: 0
    property real valueStep: 1
    // Opt-in bounded hour-like ratchet, without changing existing dial modes.
    property bool snapContinuousToStep: false
    // Optional major detents anchored at numericDetentOrigin, preserving the
    // true minimum as a separate endpoint (1H then 6H, 12H ... 168H).
    // A zero interval preserves the existing valueStep behavior.
    property real numericDetentInterval: 0
    property real numericDetentOrigin: 0
    property bool showNumericDetentTicks: false
    // Exact positions for sparse reference labels such as 24H / 48H / 168H.
    property var numericReferenceValues: []
    property real continuousDragRawAngle: -90
    property int valueDecimals: 2
    property int currentIndex: forestSpeechFace ? 1 : 0
    readonly property real previewNumericValue: selectorMode === "continuous"
        ? valueForAngle(visualAngle) : currentValue
    property string readoutText: selectorMode === "continuous"
        ? Number(previewNumericValue).toFixed(Math.max(0, Math.min(6, valueDecimals)))
        : selectedValue ? selectedValue.toUpperCase() : ""
    property bool interactive: selectorMode === "continuous"
        ? maximumValue > minimumValue
        : options && options.length > 1
    // Power is visual state, independent of input permission. A real
    // running operation retains feedback even while rotary input is locked.
    readonly property bool powered: interactive || (forestSpeechFace && speechCaptureActive) || (stopwatchFace && stopwatchActive)
        || (!stopwatchFace && loadingState !== "idle")
    function lampColor(litColor) { return powered ? litColor : Qt.darker(litColor, 3.0); }
    property bool keyboardSelected: false
    property var keyboardHost: null

    property color accentColor: forestSpeechFace ? (currentIndex===0 ? Colors.cyan : currentIndex===2 ? Colors.omnitrix : Colors.white) : Colors.cyan
    property color markerColor: forestSpeechFace ? accentColor : Colors.orange
    // Opt-in independent selection and contrast; existing dial defaults retained.
    property color activeDetentColor: Colors.orange
    property bool outlinedOptionLabels: false
    property color labelColor: Colors.cyan
    property color readoutColor: Colors.white
    property bool readoutGlowEnabled: false
    property color interactionGlowColor: accentColor
    // Operation state comes from the owning module, never inferred from a selection.
    property string loadingState: "idle" // idle, loading, success, error
    property real loadingProgress: -1 // -1: indeterminate; otherwise 0..1
    property color failureColor: Colors.red
    property bool persistentFailure: false
    property int completionPulseCount: 3
    property int feedbackPulsePhase: 0
    property bool dialHovered: false
    // Full footprint, not just the 90px knob: lets enclosing Flickables
    // relinquish wheel/drag interaction whenever the pointer is on the dial.
    readonly property bool pointerOverDial: dialHoverHandler.hovered
    property int hoveredOptionIndex: -1
    readonly property bool rotating: dragging || motionActive
    readonly property real ringGlowStrength: !powered ? 0.0 : !interactive ? 0.10
        : rotating ? 0.95 : dialHovered ? Math.max(0.64,idleRingGlowStrength) : idleRingGlowStrength

    readonly property string selectedValue:
        options && options.length > 0 && currentIndex >= 0 && currentIndex < options.length
        ? String(options[currentIndex])
        : ""

    property real visualAngle: -90
    property bool dragging: false
    property real lastPointerAngle: 0
    property real angularVelocity: 0 // degrees per second
    property real lastMoveTime: 0
    property real pendingTargetAngle: -90
    property bool motionActive: false
    property bool inertial: false
    property int pendingIndex: -1
    property bool pendingNumeric: false
    property real pendingNumericValue: 0
    // Keep a free-position angle when its owning module echoes a zone commit.
    property int echoZoneIndex: -1
    property real flickThreshold: 980 // deliberate release, tuned by live testing
    property real frictionPerFrame: 0.925
    property real settleThreshold: 36
    property int dragDetentIndex: -1
    // Visual detent preview is independent of the externally committed index.
    property int previewIndex: -1
    readonly property int indicatedIndex: selectorMode === "continuous"
        ? -1 : previewIndex >= 0 ? previewIndex : currentIndex

    signal selectionRequested(int index, string value)
    signal valueRequested(real value)

    width: 136
    height: 160
    activeFocusOnTab: true
    // Do not dim the entire physical instrument. Only its lamps and displays
    // change with power; the chassis, fasteners and handle remain opaque.

    HoverHandler {
        id: dialHoverHandler
    }

    // Handle wheel events across the *entire* dial, including numeric labels.
    // No automatic property rotation; each wheel tick uses existing steps.
    WheelHandler {
        target: null
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: function(event) {
            if (!dialRoot.interactive || event.angleDelta.y === 0)
                return;
            dialRoot.forceActiveFocus();
            dialRoot.stepIndex(event.angleDelta.y > 0 ? -1 : 1);
            if (dialRoot.keyboardHost)
                dialRoot.keyboardHost.restoreGitKeyboardFocus(false);
            event.accepted = true;
        }
    }

    onLoadingStateChanged: {
        feedbackTimer.stop();
        feedbackPulsePhase = 0;
        if (loadingState === "success"
                || (loadingState === "error" && !persistentFailure))
            feedbackTimer.start();
        progressCanvas.requestPaint();
    }
    onLoadingProgressChanged: progressCanvas.requestPaint()
    onAccentColorChanged: progressCanvas.requestPaint()
    onFailureColorChanged: progressCanvas.requestPaint()

    Timer {
        id: feedbackTimer
        interval: 105
        repeat: true
        onTriggered: {
            dialRoot.feedbackPulsePhase++;
            if (dialRoot.feedbackPulsePhase >= dialRoot.completionPulseCount * 2) {
                stop();
                dialRoot.feedbackPulsePhase = 0;
                if (dialRoot.loadingState === "success"
                        || (dialRoot.loadingState === "error" && !dialRoot.persistentFailure))
                    dialRoot.loadingState = "idle";
            }
        }
    }

    function isOptionActive(index) {
        if (selectorMode !== "continuous")
            return index === indicatedIndex;
        // The continuous mode has no currentIndex. Track the actual pointer
        // angle instead, so day labels light up when the handle reaches them.
        return Math.abs(visualAngle - angleForIndex(index)) <= 3.5;
    }

    function optionGlowStrength(index) {
        if (isOptionActive(index))
            return 1.0;
        return index === hoveredOptionIndex ? 0.76 : 0.22;
    }

    function boundedAngle(angle) {
        return Math.max(arcStartAngle,
                        Math.min(arcStartAngle + boundedSweep, Number(angle)));
    }

    function valueForAngle(angle) {
        const ratio = (boundedAngle(angle) - arcStartAngle) / boundedSweep;
        return minimumValue + ratio * (maximumValue - minimumValue);
    }

    function angleForValue(value) {
        const span = maximumValue - minimumValue;
        if (span <= 0)
            return arcStartAngle;
        const fraction = Math.max(0, Math.min(1, (Number(value) - minimumValue) / span));
        return arcStartAngle + fraction * boundedSweep;
    }

    function reportedValue(value) {
        const decimals = Math.max(0, Math.min(6, valueDecimals));
        return Number(Math.max(minimumValue, Math.min(maximumValue, value)).toFixed(decimals));
    }

    function steppedValue(value) {
        const clamped = Math.max(minimumValue, Math.min(maximumValue, Number(value)));
        const major = Number(numericDetentInterval);
        const useMajor = Number.isFinite(major) && major > 0;
        const step = useMajor ? major : Math.max(0.000001, Number(valueStep));
        const origin = useMajor ? Number(numericDetentOrigin) : minimumValue;
        const snapped = origin + Math.round((clamped - origin) / step) * step;
        // Always retain both hard endpoints, even if they are not multiples
        // of the detent interval. Never wrap back through the unused arc.
        const endpoint = Math.abs(clamped - minimumValue) <= Math.abs(clamped - snapped)
                         ? minimumValue : snapped;
        const upper = Math.abs(clamped - maximumValue) < Math.abs(clamped - endpoint)
                      ? maximumValue : endpoint;
        return Math.max(minimumValue, Math.min(maximumValue, upper));
    }

    function finishFreePosition() {
        const mode = selectorMode;
        const target = boundedAngle(visualAngle);
        visualAngle = target;
        inertial = false;
        inertiaTimer.stop();
        pendingIndex = -1;
        pendingNumeric = false;
        motionActive = false;
        previewIndex = -1;
        if (mode === "continuous") {
            const value = reportedValue(
                snapContinuousToStep ? steppedValue(valueForAngle(target))
                                     : valueForAngle(target));
            if (snapContinuousToStep)
                visualAngle = angleForValue(value);
            if (value !== reportedValue(currentValue))
                valueRequested(value);
        } else if (mode === "zones" && optionCount() > 0) {
            const zone = indexForAngle(target);
            echoZoneIndex = zone;
            if (zone !== currentIndex)
                selectionRequested(zone, String(options[zone]));
            else
                echoZoneIndex = -1;
        }
    }

    function optionCount() {
        return options ? options.length : 0;
    }

    function normalizedIndex(index) {
        const count = optionCount();

        if (count <= 0)
            return 0;

        return boundedDetents ? Math.max(0,Math.min(count-1,Number(index))) : ((Number(index) % count) + count) % count;
    }

    function angleForIndex(index) {
        const count = optionCount();
        if (selectorMode === "continuous") {
            if (numericReferenceValues
                    && numericReferenceValues.length === count
                    && Number.isFinite(Number(numericReferenceValues[index])))
                return angleForValue(Number(numericReferenceValues[index]));
            // Optional labels are reference marks across the numeric range.
            return arcStartAngle + boundedSweep * (count <= 1 ? 0 : index / (count - 1));
        }
        if (selectorMode === "zones")
            return arcStartAngle + boundedSweep * (index + 0.5) / Math.max(1, count);
        if (boundedDetents) return arcStartAngle + boundedSweep * normalizedIndex(index)/Math.max(1,count-1);
        if (count <= 1)
            return -90;
        return -90 + (360 * normalizedIndex(index) / count);
    }

    function nearestEquivalent(angle, reference) {
        let candidate = Number(angle);
        const anchor = Number(reference);

        while (candidate - anchor > 180)
            candidate -= 360;

        while (candidate - anchor < -180)
            candidate += 360;

        return candidate;
    }

    function indexForAngle(angle) {
        const count = optionCount();
        if (count <= 1)
            return 0;
        if (selectorMode === "zones") {
            const fraction = (boundedAngle(angle) - arcStartAngle) / boundedSweep;
            return Math.max(0, Math.min(count - 1, Math.floor(fraction * count)));
        }
        if (boundedDetents) return normalizedIndex(Math.round((boundedAngle(nearestEquivalent(angle,arcStartAngle+boundedSweep/2))-arcStartAngle)/boundedSweep*(count-1)));
        const step = 360 / count;
        let wrapped = (Number(angle) + 90) % 360;
        if (wrapped < 0)
            wrapped += 360;
        return normalizedIndex(Math.round(wrapped / step));
    }

    function pointerAngle(x, y, widthValue, heightValue) {
        return Math.atan2(
            Number(y) - Number(heightValue) / 2,
            Number(x) - Number(widthValue) / 2
        ) * 180 / Math.PI;
    }

    function normalizeDelta(delta) {
        let value = Number(delta);

        while (value > 180)
            value -= 360;

        while (value < -180)
            value += 360;

        return value;
    }

    function optionDisplay(index) {
        if (displayOptions
                && displayOptions.length === optionCount()
                && index >= 0
                && index < displayOptions.length)
            return String(displayOptions[index]);

        if (!options || index < 0 || index >= options.length)
            return "";

        return String(options[index]).toUpperCase();
    }

    function stopMotion() {
        // Clear the pending target before stopping animations so obsolete
        // requests cannot issue a late commit.
        pendingIndex = -1;
        pendingNumeric = false;
        echoZoneIndex = -1;
        inertial = false;
        motionActive = false;
        inertiaTimer.stop();
        settleAnimation.stop();
        previewIndex = -1;
    }

    function settleAnimationReset() {
        settleAnimation.duration = 165;
    }

    function settleAtCurrentAngle() {
        inertial = false;
        inertiaTimer.stop();
        if (selectorMode !== "discrete") {
            finishFreePosition();
            return;
        }
        pendingIndex = indexForAngle(visualAngle);
        previewIndex = pendingIndex;
        pendingTargetAngle = boundedDetents ? angleForIndex(pendingIndex) : nearestEquivalent(angleForIndex(pendingIndex), visualAngle);
        settleAnimation.duration = 165;
        settleAnimation.from = visualAngle;
        settleAnimation.to = pendingTargetAngle;
        settleAnimation.start();
    }

    function requestIndex(index) {
        const count = optionCount();
        if (count <= 0 || !interactive || dragging)
            return;
        if (selectorMode === "continuous") {
            requestNumericValue(valueForAngle(angleForIndex(Math.max(0, Math.min(count - 1, index)))));
            return;
        }
        const next = selectorMode === "zones"
            ? Math.max(0, Math.min(count - 1, Number(index)))
            : normalizedIndex(index);
        const destination = selectorMode === "zones" || boundedDetents
            ? angleForIndex(next)
            : nearestEquivalent(angleForIndex(next), visualAngle);
        stopMotion();
        pendingIndex = next;
        previewIndex = next;
        motionActive = true;
        pendingTargetAngle = destination;
        settleAnimation.from = visualAngle;
        settleAnimation.to = destination;
        settleAnimation.duration = 115;
        settleAnimation.start();
    }

    function requestNumericValue(value) {
        if (selectorMode !== "continuous" || !interactive || dragging)
            return;
        const bounded = Math.max(minimumValue, Math.min(maximumValue, Number(value)));
        const next = snapContinuousToStep ? steppedValue(bounded) : bounded;
        const destination = angleForValue(next);
        stopMotion();
        pendingNumeric = true;
        pendingNumericValue = next;
        motionActive = true;
        pendingTargetAngle = destination;
        settleAnimation.from = visualAngle;
        settleAnimation.to = destination;
        settleAnimation.duration = 115;
        settleAnimation.start();
    }

    function stepIndex(delta) {
        if (!interactive)
            return;
        if (selectorMode === "continuous") {
            const base = pendingNumeric ? pendingNumericValue : currentValue;
            const interval = numericDetentInterval > 0
                             ? numericDetentInterval : Math.max(0.000001, valueStep);
            requestNumericValue(base + Number(delta) * interval);
        } else {
            requestIndex((pendingIndex >= 0 ? pendingIndex : currentIndex) + Number(delta));
        }
    }

    function snapToCurrent() {
        if (selectorMode === "continuous") {
            visualAngle = angleForValue(currentValue);
            return;
        }
        if (optionCount() <= 0)
            return;
        visualAngle = selectorMode === "zones" || boundedDetents ? angleForIndex(currentIndex)
            : nearestEquivalent(angleForIndex(currentIndex), visualAngle);
    }

    onCurrentIndexChanged: {
        if (selectorMode === "zones" && currentIndex === echoZoneIndex) {
            echoZoneIndex = -1;
            return;
        }
        echoZoneIndex = -1;
        if (!dragging && !motionActive && selectorMode !== "continuous")
            snapToCurrent();
    }

    onCurrentValueChanged: {
        if (selectorMode === "continuous" && !dragging && !motionActive)
            snapToCurrent();
    }

    onSelectorModeChanged: {
        stopMotion();
        dragging = false;
        snapToCurrent();
    }
    onArcStartAngleChanged: {
        if (selectorMode !== "discrete" && !dragging && !motionActive)
            snapToCurrent();
    }
    onArcSweepAngleChanged: {
        if (selectorMode !== "discrete" && !dragging && !motionActive)
            snapToCurrent();
    }

    onOptionsChanged: {
        stopMotion();
        if (!dragging)
            snapToCurrent();
    }

    onInteractiveChanged: {
        if (!interactive) {
            stopMotion();
            dragging = false;
            snapToCurrent();
        }
    }

    Component.onCompleted: snapToCurrent()

    Keys.onSpacePressed: function(event) {
        if(activationEnabled&&!rotating&&!event.isAutoRepeat){activationPressed();activationRequested();event.accepted=true;}
    }
    Keys.onReturnPressed: function(event) {
        if(activationEnabled&&!rotating&&!event.isAutoRepeat){activationPressed();activationRequested();event.accepted=true;}
    }
    Keys.onLeftPressed: function(event) {
        stepIndex(-1);
        event.accepted = true;
    }

    Keys.onDownPressed: function(event) {
        stepIndex(-1);
        event.accepted = true;
    }

    Keys.onRightPressed: function(event) {
        stepIndex(1);
        event.accepted = true;
    }

    Keys.onUpPressed: function(event) {
        stepIndex(1);
        event.accepted = true;
    }

    NumberAnimation {
        id: settleAnimation
        target: dialRoot
        property: "visualAngle"
        duration: 165
        easing.type: Easing.OutBack
        easing.overshoot: 0.42
        onFinished: {
            if (!dialRoot.motionActive)
                return;
            if (dialRoot.selectorMode === "continuous") {
                const value = dialRoot.reportedValue(dialRoot.pendingNumericValue);
                dialRoot.motionActive = false;
                dialRoot.pendingNumeric = false;
                dialRoot.previewIndex = -1;
                if (value !== dialRoot.reportedValue(dialRoot.currentValue))
                    dialRoot.valueRequested(value);
                return;
            }
            if (dialRoot.pendingIndex < 0)
                return;
            const finishedIndex = dialRoot.pendingIndex;
            dialRoot.motionActive = false;
            dialRoot.pendingIndex = -1;
            dialRoot.previewIndex = -1;
            if (finishedIndex !== dialRoot.currentIndex)
                dialRoot.selectionRequested(finishedIndex, String(dialRoot.options[finishedIndex]));
        }
    }

    Timer {
        id: inertiaTimer
        interval: 16
        repeat: true
        onTriggered: {
            if (!dialRoot.inertial || !dialRoot.interactive) {
                stop();
                return;
            }
            dialRoot.angularVelocity *= dialRoot.frictionPerFrame;
            const nextAngle = dialRoot.visualAngle
                + dialRoot.angularVelocity * interval / 1000;
            if (dialRoot.selectorMode !== "discrete") {
                dialRoot.visualAngle = dialRoot.boundedAngle(nextAngle);
                if (nextAngle !== dialRoot.visualAngle) {
                    dialRoot.finishFreePosition();
                    return;
                }
            } else {
                dialRoot.visualAngle = nextAngle;
            }
            if (dialRoot.selectorMode !== "continuous")
                dialRoot.previewIndex = dialRoot.indexForAngle(dialRoot.visualAngle);
            if (Math.abs(dialRoot.angularVelocity) < dialRoot.settleThreshold)
                dialRoot.settleAtCurrentAngle();
        }
    }

    GohuText {
        anchors {
            top: parent.top
            horizontalCenter: parent.horizontalCenter
        }

        visible: !dialRoot.compactFace
        text: dialRoot.labelText
        width: parent.width-2
        horizontalAlignment: Text.AlignHCenter
        font.pixelSize: Math.min(dialRoot.titlePixelSize,Math.max(10,Math.floor(dialRoot.width*0.12)))
        fontSizeMode: Text.HorizontalFit
        minimumPixelSize: 9
        color: dialRoot.lampColor(dialRoot.titleColor)

        layer.enabled: dialRoot.powered
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: dialRoot.titleColor
            shadowOpacity: 0.42
            shadowBlur: 0.45
        }
    }

    // The shared mounting plate is a sibling of the legacy transformed knob,
    // so its screw slots are rasterized at actual layout size.
    Loader {
        anchors.centerIn: dialStage
        objectName: "selectorDialMount"
        active: dialRoot.showInstrumentChassis && !dialRoot.stopwatchFace
        sourceComponent: InstrumentChassis {
            faceDiameter: 106*dialRoot.legacyStageScale
            clearance: dialRoot.preserveUnplatedDialScale
                ? Math.max(0, Math.min(dialRoot.chassisClearance,
                    (Math.min(dialRoot.width, dialRoot.height - 34) - faceDiameter) / 2))
                : dialRoot.mountingClearance
            chassisStyle: dialRoot.chassisStyle
            showScrews: dialRoot.showChassisScrews
            screwColor: dialRoot.screwColor
            screwColorStrength: dialRoot.screwColorStrength
            compactScrewDiameter: dialRoot.compactFace ? 4.5 : 0
        }
    }

    Item {
        id: dialStage
        anchors.centerIn: parent
        anchors.verticalCenterOffset: dialRoot.stopwatchFace || dialRoot.compactFace ? 0 : -4
        width: dialRoot.stopwatchFace ? dialRoot.automotivePlateSize : 116
        height: width
        scale: dialRoot.stopwatchFace ? 1 : dialRoot.legacyStageScale

        // Deep dock well.
        Rectangle {
            visible: !dialRoot.stopwatchFace && !dialRoot.compactFace
            anchors.centerIn: parent
            width: 106
            height: 106
            radius: 53
            color: dialRoot.fixedBackplateColor ?? "#060108"

            border {
                width: 2
                color: "#332238"
            }
        }

        // Offset lower-right layer makes the hardware stand proud of the dock.
        Rectangle {
            visible: !dialRoot.stopwatchFace && !dialRoot.compactFace
            x: 10
            y: 12
            width: 94
            height: 94
            radius: 47
            color: dialRoot.fixedBackplateColor ?? "#09060D"

            border {
                width: 1
                color: "#211827"
            }
        }

        // Physical interaction ring: outside the cyan status ring.
        // Keep the original dark chassis edge; glow indicates hover/rotation.
        Rectangle {
            id: outerInteractionRing
            objectName: "selectorDialFixedBackplate"
            visible: !dialRoot.stopwatchFace && !dialRoot.compactFace
            anchors.centerIn: parent
            width: 98
            height: 98
            radius: 49
            color: dialRoot.fixedBackplateColor ?? "#121018"
            border.width: 1
            border.color: "#49414F"
            layer.enabled: dialRoot.powered
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: dialRoot.rotating || dialRoot.dialHovered ? dialRoot.interactionGlowColor : dialRoot.accentColor
                shadowOpacity: dialRoot.ringGlowStrength * 0.56
                shadowBlur: 0.72
            }
        }

        Rectangle {
            id: modeBody
            objectName: "selectorDialBody"
            visible: !dialRoot.stopwatchFace

            anchors.centerIn: parent
            width: dialRoot.compactFace ? 106 : 90
            height: width
            radius: width/2
            color: dialRoot.compactFace ? "#121018" : "#19171F"
            clip: true

            border {
                width: 1
                color: "#3D3746"
            }

            // Deterministic molded-plastic grain. It is deliberately static.
            Canvas {
                anchors.fill: parent
                visible: !dialRoot.compactFace
                opacity: 0.12

                function hash(n) {
                    const value = Math.sin(n * 12.9898 + 78.233) * 43758.5453;
                    return value - Math.floor(value);
                }

                onPaint: {
                    const ctx = getContext("2d");
                    ctx.reset();

                    for (let y = 2; y < height - 2; y += 4) {
                        for (let x = 2; x < width - 2; x += 4) {
                            const seed = ((x * 73856093) ^ (y * 19349663)) >>> 0;
                            const r = (seed % 1000) / 1000.0;

                            if (r < 0.085) {
                                ctx.fillStyle = ((seed >> 5) & 1) === 1
                                    ? "#FFFFFF"
                                    : "#000000";
                                ctx.globalAlpha = 0.20 + (((seed >> 10) % 35) / 170.0);
                                ctx.fillRect(x + (seed % 2), y + ((seed >> 2) % 2), 1, 1);
                            }
                        }
                    }

                    ctx.globalAlpha = 1.0;
                }
            }

            // The operator's middle cyan ring. At idle it retains its
            // accepted appearance; during work it becomes a dim track for
            // a visible loading/progress arc at the SAME circumference.
            Rectangle {
                id: centerStatusRing
                objectName: "selectorInnerRing"
                visible: !dialRoot.stopwatchFace
                anchors.centerIn: parent
                width: dialRoot.compactFace ? 78 : 72
                height: width
                radius: width/2
                color: "transparent"
                border.width: dialRoot.compactFace ? 3.5 : 2
                border.color: dialRoot.lampColor(dialRoot.accentColor)
                opacity: dialRoot.loadingState === "idle" ? 1.0 : 0.16
                layer.enabled: dialRoot.powered
                layer.effect: MultiEffect {
                    shadowEnabled: true
                    shadowColor: dialRoot.accentColor
                    shadowOpacity: dialRoot.loadingState === "idle"
                                   ? (dialRoot.compactFace ? Math.max(0.45,dialRoot.ringGlowStrength) : dialRoot.ringGlowStrength) : 0.0
                    shadowBlur: 0.78
                }
            }

            // Slightly recessed center plate.
            Rectangle {
                visible: !dialRoot.compactFace
                x: (parent.width - 35) / 2 + 2
                y: (parent.height - 35) / 2 + 3
                width: 35
                height: 35
                radius: 17.5
                color: "#09060C"

                border {
                    width: 1
                    color: "#18121C"
                }
            }

            Rectangle {
                anchors.centerIn: parent
                visible: !dialRoot.compactFace
                width: 33
                height: 33
                radius: 16.5
                color: "#28232D"

                border {
                    width: 1
                    color: "#5B5361"
                }

            }

            Rectangle {
                anchors.centerIn: parent
                visible: !dialRoot.compactFace
                width: 17
                height: 17
                radius: 8.5
                color: Colors.white

                border {
                    width: 1
                    color: "#A0B2B7"
                }
            }

            // Animated feedback ON the 72px middle cyan ring, not the
            // white hub. The pointer stays in front of the ring.
            Item {
                id: loadingCenter
                anchors.centerIn: parent
                width: 78
                height: 78
                visible: dialRoot.powered && dialRoot.loadingState !== "idle"

                Canvas {
                    id: progressCanvas
                    anchors.fill: parent
                    property real sweep: dialRoot.loadingState !== "loading" ? 360
                        : dialRoot.loadingProgress < 0 ? 100
                        : Math.max(0, Math.min(1, dialRoot.loadingProgress)) * 360
                    onSweepChanged: requestPaint()
                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.reset();
                        ctx.clearRect(0, 0, width, height);
                        ctx.beginPath();
                        ctx.arc(width / 2, height / 2, 34,
                                -Math.PI / 2,
                                -Math.PI / 2 + sweep * Math.PI / 180);
                        ctx.strokeStyle = dialRoot.loadingState === "error"
                            ? dialRoot.failureColor.toString()
                            : dialRoot.accentColor.toString();
                        ctx.lineWidth = 3.5;
                        ctx.lineCap = "round";
                        ctx.stroke();
                    }
                    opacity: dialRoot.loadingState === "loading" ? 1.0
                        : dialRoot.loadingState === "error" && dialRoot.persistentFailure ? 1.0
                        : dialRoot.feedbackPulsePhase % 2 === 0 ? 1.0 : 0.12
                    layer.enabled: true
                    layer.effect: MultiEffect {
                        shadowEnabled: true
                        shadowColor: dialRoot.loadingState === "error"
                            ? dialRoot.failureColor : dialRoot.accentColor
                        shadowOpacity: 0.85
                        shadowBlur: 0.72
                    }
                    RotationAnimation on rotation {
                        from: 0
                        to: 360
                        duration: 950
                        loops: Animation.Infinite
                        running: dialRoot.powered && dialRoot.loadingState === "loading"
                                 && dialRoot.loadingProgress < 0
                        onStopped: progressCanvas.rotation = 0
                    }
                }
            }

            // Full-diameter physical selector handle.
            Item {
                id: selectorHandle

                anchors.centerIn: parent
                width: dialRoot.compactFace ? 94 : 78
                height: dialRoot.compactFace ? 18 : 11
                transformOrigin: Item.Center
                rotation: dialRoot.visualAngle

                Rectangle {
                    x: dialRoot.compactFace ? 77 : 3
                    y: dialRoot.compactFace ? 1 : 4
                    width: dialRoot.compactFace ? 17 : 72
                    height: dialRoot.compactFace ? 16 : 7
                    radius: dialRoot.compactFace ? 3 : 0
                    color: dialRoot.compactFace ? "#060108" : "#78858A"
                }

                Rectangle {
                    x: dialRoot.compactFace ? 78 : 3
                    y: dialRoot.compactFace ? 3 : 1
                    width: dialRoot.compactFace ? 15 : 72
                    height: dialRoot.compactFace ? 12 : 7
                    radius: dialRoot.compactFace ? 2 : 0
                    color: dialRoot.compactFace ? dialRoot.markerColor : Colors.white

                    border {
                        width: 1
                        color: dialRoot.compactFace ? "#101014" : "#B8C8CC"
                    }
                }

                Rectangle {
                    id: selectorHead

                    visible: !dialRoot.compactFace
                    x: 67
                    y: 2
                    width: 5
                    height: 5
                    color: dialRoot.lampColor(dialRoot.markerColor)

                    layer.enabled: dialRoot.powered
                    layer.effect: MultiEffect {
                        shadowEnabled: true
                        shadowColor: dialRoot.markerColor
                        shadowOpacity: 0.85
                        shadowBlur: 0.75
                    }
                }
            }
        }

        // Six-hour tactile detents get understated cyan marks, not 28
        // competing labels. Where a DAY number exists, its label replaces
        // the tick. This feature is opt-in for the Clock interval dial.
        Repeater {
            model: !dialRoot.stopwatchFace && dialRoot.selectorMode === "continuous"
                   && dialRoot.showNumericDetentTicks
                   && dialRoot.numericDetentInterval > 0
                   ? Math.max(0, Math.floor(
                       (dialRoot.maximumValue - dialRoot.numericDetentOrigin)
                       / dialRoot.numericDetentInterval))
                   : 0

            delegate: Item {
                id: detentTick
                required property int index
                readonly property real numericValue:
                    dialRoot.numericDetentOrigin
                    + (index + 1) * dialRoot.numericDetentInterval
                readonly property real angle: dialRoot.angleForValue(numericValue)
                readonly property real radians: angle * Math.PI / 180
                readonly property real radiusFromCenter: 51
                readonly property bool active:
                    Math.abs(dialRoot.previewNumericValue - numericValue) < 0.1

                visible: numericValue >= dialRoot.minimumValue
                         && numericValue <= dialRoot.maximumValue
                         && (!dialRoot.numericReferenceValues
                             || dialRoot.numericReferenceValues.indexOf(numericValue) < 0)

                width: 6
                height: 6
                x: dialStage.width / 2 + Math.cos(radians) * radiusFromCenter - width / 2
                y: dialStage.height / 2 + Math.sin(radians) * radiusFromCenter - height / 2

                Rectangle {
                    anchors.centerIn: parent
                    width: 2
                    height: 5
                    rotation: detentTick.angle - 90
                    color: dialRoot.lampColor(detentTick.active ? dialRoot.activeDetentColor : dialRoot.labelColor)
                    opacity: detentTick.active ? 1.0 : 0.66
                    layer.enabled: dialRoot.powered && detentTick.active
                    layer.effect: MultiEffect {
                        shadowEnabled: true
                        shadowColor: dialRoot.activeDetentColor
                        shadowOpacity: 0.95
                        shadowBlur: 0.82
                    }
                }
            }
        }

        // Each printed position is itself a direct-jump control.
        Repeater {
            model: dialRoot.stopwatchFace || dialRoot.compactFace ? 0 : dialRoot.optionCount()

            delegate: Item {
                id: optionMark

                required property int index

                readonly property real labelAngle: dialRoot.angleForIndex(index)
                readonly property real labelRadius: 48
                readonly property real radians: labelAngle * Math.PI / 180

                width: 42
                height: 18

                x: dialStage.width / 2
                   + Math.cos(radians) * labelRadius
                   - width / 2
                y: dialStage.height / 2
                   + Math.sin(radians) * labelRadius
                   - height / 2

                GohuText {
                    anchors.centerIn: parent
                    text: dialRoot.optionDisplay(index)
                    font.pixelSize:
                        /^[+-]?\d/.test(dialRoot.optionDisplay(index))
                        ? dialRoot.numericLabelPixelSize
                        : dialRoot.textLabelPixelSize
                    color: dialRoot.lampColor(dialRoot.isOptionActive(index)
                           ? (dialRoot.selectorMode === "continuous"
                              ? dialRoot.activeDetentColor : dialRoot.markerColor)
                           : dialRoot.labelColor)
                    style: dialRoot.outlinedOptionLabels ? Text.Outline : Text.Normal
                    styleColor: "#08060D"

                    layer.enabled: dialRoot.powered
                    layer.effect: MultiEffect {
                        shadowEnabled: true
                        shadowColor: dialRoot.isOptionActive(optionMark.index)
                                     ? (dialRoot.selectorMode === "continuous"
                                        ? dialRoot.activeDetentColor : dialRoot.markerColor)
                                     : dialRoot.labelColor
                        shadowOpacity: dialRoot.optionGlowStrength(optionMark.index)
                        shadowBlur: dialRoot.isOptionActive(optionMark.index) ? 0.95 : 0.46
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -4
                    preventStealing: true
                    enabled: dialRoot.interactive
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor

                    onEntered: {
                        dialRoot.hoveredOptionIndex = optionMark.index;
                        if (dialRoot.keyboardHost)
                            dialRoot.keyboardHost.selectGitControlFromMouse(dialRoot);
                    }

                    onExited: {
                        if (dialRoot.hoveredOptionIndex === optionMark.index)
                            dialRoot.hoveredOptionIndex = -1;
                    }

                    onPositionChanged: {
                        if (dialRoot.keyboardHost)
                            dialRoot.keyboardHost.selectGitControlFromMouse(dialRoot);
                    }

                    onClicked: {
                        if (dialRoot.keyboardHost)
                            dialRoot.keyboardHost.selectGitControlFromMouse(dialRoot);

                        dialRoot.forceActiveFocus();
                        dialRoot.requestIndex(optionMark.index);

                        if (dialRoot.keyboardHost)
                            dialRoot.keyboardHost.restoreGitKeyboardFocus(false);
                    }
                }
            }
        }

        Loader {
            anchors.centerIn:parent
            objectName:"selectorCompactArtwork"
            width:60;height:60
            active:dialRoot.compactFace&&!!dialRoot.centerArtwork
            sourceComponent:dialRoot.centerArtwork
        }

        // Passive shared automotive face, retaining rotary input and capture locks.
        Loader {
            anchors.fill: parent
            active: dialRoot.stopwatchFace
            sourceComponent: AutomotiveDial {
                objectName: "selectorAutomotiveDial"
                faceDiameter: Math.max(0,dialStage.width-2*dialRoot.mountingClearance)
                armStyle: dialRoot.stopwatchArmStyle
                armReach: dialRoot.stopwatchArmReach
                gaugeStyle: dialRoot.stopwatchGaugeStyle
                scaleStyle: dialRoot.stopwatchScaleStyle
                chassisStyle: dialRoot.chassisStyle
                chassisClearance: dialRoot.chassisClearance
                showChassis: dialRoot.showInstrumentChassis
                showScrews: dialRoot.showChassisScrews
                screwColor: dialRoot.screwColor
                screwColorStrength: dialRoot.screwColorStrength
                accentColor: dialRoot.accentColor
                powered: dialRoot.powered
                fraction: dialRoot.stopwatchVisualFraction
                rotationDegrees: dialRoot.stopwatchActive ? 360*boundedFraction : dialRoot.visualAngle+90
                flash: dialRoot.stopwatchFlash
                valueText: dialRoot.readoutText
                valueUnit: dialRoot.readoutUnit
                externalUnitReadout: true
                setText: "SET <font color='"+Colors.white+"'>//</font> "+dialRoot.stopwatchSetSeconds
                compactSetText: "SET "+dialRoot.stopwatchSetSeconds
                scaleMinimum: dialRoot.minimumValue
                scaleMaximum: dialRoot.maximumValue
            }
        }

        MouseArea {
            id: rotaryMouse

            // Flickable must never steal a rotation midway through a drag.
            preventStealing: true
            anchors.centerIn: parent
            width: dialRoot.stopwatchFace ? Math.max(0,dialStage.width-2*dialRoot.mountingClearance) : dialRoot.compactFace ? Math.min(dialRoot.width,dialRoot.height)/dialRoot.legacyStageScale : 90
            height: width

            enabled: dialRoot.interactive || dialRoot.activationEnabled
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton
            property real pressX:0
            property real pressY:0
            property bool moved:false
            cursorShape: dialRoot.dragging
                         ? Qt.ClosedHandCursor
                         : Qt.OpenHandCursor

            onEntered: {
                dialRoot.dialHovered = true;
                if (dialRoot.keyboardHost)
                    dialRoot.keyboardHost.selectGitControlFromMouse(dialRoot);
            }

            onExited: {
                if (!dialRoot.dragging)
                    dialRoot.dialHovered = false;
            }

            onPositionChanged: function(mouse) {
                if (dialRoot.keyboardHost)
                    dialRoot.keyboardHost.selectGitControlFromMouse(dialRoot);

                if (!pressed || !dialRoot.dragging)
                    return;
                if (Math.hypot(mouse.x-pressX,mouse.y-pressY)>(dialRoot.compactFace?3/dialRoot.legacyStageScale:9)) { if(!moved)dialRoot.activationCanceled(); moved=true; }
                if (!dialRoot.interactive || (dialRoot.compactFace&&!moved)) return;

                const cx = mouse.x - width / 2;
                const cy = mouse.y - height / 2;
                const radius = Math.sqrt(cx * cx + cy * cy);

                if (radius < 15)
                    return;

                const angle = dialRoot.pointerAngle(mouse.x, mouse.y, width, height);
                const delta = dialRoot.normalizeDelta(angle - dialRoot.lastPointerAngle);

                if (dialRoot.selectorMode === "continuous"
                        && dialRoot.snapContinuousToStep) {
                    dialRoot.continuousDragRawAngle = dialRoot.boundedAngle(
                        dialRoot.continuousDragRawAngle + delta);
                    dialRoot.visualAngle = dialRoot.angleForValue(
                        dialRoot.steppedValue(dialRoot.valueForAngle(
                            dialRoot.continuousDragRawAngle)));
                } else {
                    dialRoot.visualAngle = dialRoot.selectorMode === "discrete" && !dialRoot.boundedDetents
                        ? dialRoot.visualAngle + delta
                        : dialRoot.boundedAngle(dialRoot.visualAngle + delta);
                }
                dialRoot.lastPointerAngle = angle;
                const now = Date.now();
                const elapsed = now - dialRoot.lastMoveTime;
                if (elapsed > 0 && elapsed < 120) {
                    const instantaneous = delta * 1000 / elapsed;
                    dialRoot.angularVelocity = dialRoot.angularVelocity * 0.35
                                               + instantaneous * 0.65;
                }
                dialRoot.lastMoveTime = now;

                if (dialRoot.selectorMode !== "continuous") {
                    const detent = dialRoot.indexForAngle(dialRoot.visualAngle);
                    if (detent !== dialRoot.dragDetentIndex) {
                        dialRoot.dragDetentIndex = detent;
                        dialRoot.previewIndex = detent;
                    }
                }
            }

            onPressed: function(mouse) {
                if (dialRoot.keyboardHost)
                    dialRoot.keyboardHost.selectGitControlFromMouse(dialRoot);

                dialRoot.forceActiveFocus();
                pressX=mouse.x;pressY=mouse.y;moved=false;
                if(dialRoot.activationEnabled&&!dialRoot.motionActive)dialRoot.activationPressed();
                dialRoot.stopMotion();
                dialRoot.angularVelocity = 0;
                dialRoot.lastMoveTime = Date.now();
                dialRoot.dragging = true;
                dialRoot.continuousDragRawAngle = dialRoot.visualAngle;
                dialRoot.dragDetentIndex = dialRoot.currentIndex;
                dialRoot.previewIndex = dialRoot.selectorMode === "continuous"
                    ? -1 : dialRoot.currentIndex;
                dialRoot.lastPointerAngle = dialRoot.pointerAngle(
                    mouse.x,
                    mouse.y,
                    width,
                    height
                );
            }

            onReleased: {
                if (!dialRoot.dragging)
                    return;

                dialRoot.dragging = false;
                dialRoot.dialHovered = containsMouse;
                if(dialRoot.compactFace&&!moved){
                    const dx=pressX-width/2,dy=pressY-height/2;
                    const target=dialRoot.indexForAngle(dialRoot.pointerAngle(pressX,pressY,width,height));
                    dialRoot.stopMotion();dialRoot.snapToCurrent();
                    // Outer detents select directly; only a center press can activate audio.
                    if(dialRoot.interactive&&dy<0&&Math.hypot(dx,dy)>30){
                        dialRoot.activationCanceled();dialRoot.requestIndex(target);
                    }else if(dialRoot.activationEnabled&&Math.hypot(dx,dy)<=30)dialRoot.activationRequested();
                    else dialRoot.activationCanceled();
                    return;
                }
                if(!dialRoot.interactive){dialRoot.stopMotion();dialRoot.snapToCurrent();return;}
                dialRoot.motionActive = true;
                // A stale velocity reading after holding the pointer still
                // must not cause accidental inertia.
                const recentlyMoving = Date.now() - dialRoot.lastMoveTime < 85;
                const atBound = dialRoot.selectorMode !== "discrete"
                    && (dialRoot.visualAngle <= dialRoot.arcStartAngle
                        || dialRoot.visualAngle >= dialRoot.arcStartAngle + dialRoot.boundedSweep);
                if (dialRoot.selectorMode === "continuous"
                        && dialRoot.snapContinuousToStep) {
                    // Hourly physical detents, no flick overshoot or wraparound.
                    dialRoot.finishFreePosition();
                } else if (!dialRoot.boundedDetents && !atBound && recentlyMoving
                        && Math.abs(dialRoot.angularVelocity) >= dialRoot.flickThreshold) {
                    dialRoot.inertial = true;
                    inertiaTimer.start();
                } else {
                    dialRoot.settleAnimationReset();
                    dialRoot.settleAtCurrentAngle();
                }

                if (dialRoot.keyboardHost)
                    dialRoot.keyboardHost.restoreGitKeyboardFocus(false);
            }

            onCanceled: {
                dialRoot.activationCanceled();
                dialRoot.dragging = false;
                dialRoot.dialHovered = containsMouse;
                dialRoot.stopMotion();
                dialRoot.snapToCurrent();

                if (dialRoot.keyboardHost)
                    dialRoot.keyboardHost.restoreGitKeyboardFocus(false);
            }
        }

        // Keyboard ring appears both while the dial is selected by the
        // Git spatial navigator and while it owns direct dial focus.
        Rectangle {
            anchors.centerIn: parent
            width: dialRoot.stopwatchFace ? Math.max(0,dialStage.width-2*dialRoot.mountingClearance) : dialRoot.compactFace ? 106 : 110
            height: width
            radius: width/2
            color: "transparent"
            border.width:
                dialRoot.powered && (dialRoot.activeFocus || dialRoot.keyboardSelected)
                ? 2 : 0
            border.color:
                dialRoot.activeFocus
                ? Colors.magenta
                : Colors.orange
            opacity:
                dialRoot.powered && (dialRoot.activeFocus || dialRoot.keyboardSelected)
                ? 0.82 : 0.0
        }
    }

    GohuText {
        anchors {
            horizontalCenter: parent.horizontalCenter
            bottom: parent.bottom
            bottomMargin: 1
        }

        width: parent.width - 6
        visible: !dialRoot.compactFace
        objectName: "selectorDialReadableValue"
        text: dialRoot.readoutUnit === "" ? dialRoot.readoutText
            : dialRoot.readoutText.replace(/&/g,"&amp;").replace(/</g,"&lt;").replace(/>/g,"&gt;")
                + ' <font color="'+Colors.white+'">'+dialRoot.readoutUnit.replace(/&/g,"&amp;").replace(/</g,"&lt;").replace(/>/g,"&gt;")+'</font>'
        textFormat: dialRoot.readoutUnit !== "" ? Text.RichText : Text.PlainText
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        font.pixelSize: dialRoot.stopwatchFace ? Math.max(12,Math.min(18,Math.floor(dialRoot.width*0.13))) : Math.min(dialRoot.readoutPixelSize,Math.max(10,Math.floor(dialRoot.width*0.15)))
        fontSizeMode: Text.HorizontalFit
        minimumPixelSize: 9
        color: dialRoot.interactive || dialRoot.readoutGlowEnabled ? dialRoot.readoutColor : Colors.orange
        opacity: !dialRoot.powered ? 0.32 : dialRoot.interactive ? 1.0 : 0.78
        layer.enabled: dialRoot.powered && dialRoot.readoutGlowEnabled && !dialRoot.stopwatchFace
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: dialRoot.readoutColor
            shadowOpacity: 0.85
            shadowBlur: 0.65
        }
    }
}
