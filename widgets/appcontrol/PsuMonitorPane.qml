import QtQuick
import "../../components"

// Presentation only. The shared telemetry owner validates and owns every sample
// and both calibration anchors. Neither view writes hardware or starts a timer.
Column {
    id: root
    objectName: "psuMonitorPane"
    required property var telemetry
    property bool advanced: false
    required property string demandToken
    property bool observe: false
    property bool calibrating: false
    property bool heldDemand: false
    property string notice: ""
    readonly property bool editingText: !!(anchorsEditor.item && anchorsEditor.item.editingText)
        || !!(identityEditor.item && identityEditor.item.editingText)
    readonly property var reading: telemetry ? telemetry.psuReading || ({}) : ({})
    readonly property int captures: telemetry ? telemetry.psuCalibrationCount || 0 : 0
    spacing: 6

    function syncDemand() {
        const wanted = observe && visible && !!telemetry;
        if (wanted === heldDemand || !telemetry)
            return;
        heldDemand = wanted;
        if (wanted)
            telemetry.acquirePsuDemand(demandToken);
        else
            telemetry.releasePsuDemand(demandToken);
    }
    Component.onCompleted: syncDemand()
    Component.onDestruction: if (heldDemand && telemetry) telemetry.releasePsuDemand(root)
    onVisibleChanged: syncDemand()
    onObserveChanged: syncDemand()

    function watts(value) {
        return typeof value === "number" && Number.isFinite(value)
            ? value.toFixed(1) + " W" : "UNAVAILABLE";
    }
    function estimateLabel() {
        if (reading.estimateState === "estimated")
            return watts(reading.estimatedAcWatts);
        if (reading.estimateState === "out_of_range")
            return "OUTSIDE CALIBRATED RANGE";
        if (reading.estimateState === "missing_basis")
            return "COMPONENT POWER UNAVAILABLE";
        return "NOT CALIBRATED";
    }

    Repeater {
        model: root.advanced ? [] : [
            ["WALL INPUT // MEASURED AC", root.watts(root.reading.measuredAcWatts)],
            ["POWER SUPPLY // MEASURED DC", root.watts(root.reading.measuredDcWatts)],
            ["WALL INPUT // ESTIMATED AC", root.estimateLabel()]
        ]
        delegate: Rectangle {
            required property var modelData
            width: root.width
            height: measurement.implicitHeight + 12
            color: Colors.black
            border.color: Colors.yellow
            Column {
                id: measurement
                x: 6
                y: 6
                width: Math.max(0, parent.width - 12)
                spacing: 4
                GohuText {
                    width: parent.width
                    text: modelData[0]
                    wrapMode: Text.Wrap
                    font.pixelSize: 10
                    color: Colors.yellow
                }
                GohuText {
                    width: parent.width
                    text: modelData[1]
                    wrapMode: Text.Wrap
                    font.pixelSize: 13
                    color: Colors.white
                }
            }
        }
    }
    GohuText {
        visible: !root.advanced
        width: parent.width
        text: typeof root.reading.measuredAcWatts === "number" || typeof root.reading.measuredDcWatts === "number"
            ? "METER SOURCE // " + root.reading.source : "NO COMPATIBLE AC/DC METER FOUND"
        textFormat: Text.PlainText
        wrapMode: Text.Wrap
        color: Colors.white
        font.pixelSize: 9
    }
    GohuText {
        visible: !root.advanced && typeof root.reading.basisWatts === "number"
        width: parent.width
        text: (root.reading.basis === "gpu_only" ? "GPU-ONLY BASIS // " : "COMPONENT BASIS // ")
              + root.watts(root.reading.basisWatts)
              + " // NOT TOTAL PSU POWER"
        wrapMode: Text.Wrap
        color: Colors.yellow
        font.pixelSize: 9
    }
    Rectangle {
        visible: !root.advanced
        width: parent.width
        height: 1
        color: Colors.yellow
        opacity: 0.55
    }
    ActionButton {
        visible: !root.advanced
        width: parent.width
        height: 29
        accentColor: Colors.yellow
        label: "CALIBRATE"
        selected: root.calibrating
        onLeftClicked: root.calibrating = !root.calibrating
    }
    GohuText {
        visible: root.advanced || root.calibrating
        width: parent.width
        text: "MANUAL // METER ANCHORS " + root.captures + "/2"
        font.pixelSize: 10
        color: Colors.yellow
        wrapMode: Text.Wrap
    }
    GohuText {
        visible: root.advanced || root.calibrating
        width: parent.width
        text: "Enter wall meter watts at steady idle, then at a different steady workload."
              + (root.reading.basis === "gpu_only" ? " GPU-only calibration does not account for changes in CPU or other loads." : "")
        wrapMode: Text.Wrap
        font.pixelSize: 10
        color: Colors.white
    }
    Loader {
        id: anchorsEditor
        width: root.width
        active: root.advanced || root.calibrating
        visible: active
        sourceComponent: Column {
            readonly property bool editingText: meter.editor.activeFocus
            spacing: 6
            GohuText { text: "WALL METER // WATTS"; font.pixelSize: 9; color: Colors.yellow }
            Rectangle {
                width: parent.width
                height: 27
                color: Colors.black
                border.color: Colors.yellow
                PromptTextEditor {
                    id: meter
                    anchors.fill: parent
                    anchors.margins: 4
                    fontPixelSize: 11
                    textColor: Colors.yellow
                    accessibleName: "Meter input watts"
                }
            }
            ActionButton {
                width: parent.width
                height: 29
                label: "CAPTURE WALL WATTS"
                labelPixelSize: 9
                accentColor: Colors.yellow
                available: !!root.telemetry && root.reading.basis === "gpu_only" && root.captures < 2
                    && /^\d{1,4}(\.\d{1,2})?$/.test(meter.text.trim())
                onLeftClicked: {
                    const ok = root.telemetry.capturePsuCalibration(Number(meter.text.trim()));
                    root.notice = ok ? "ANCHOR CAPTURED" : "NOT CAPTURED // CHECK FRESH COMPONENT SAMPLE AND LOAD";
                    if (ok) meter.text = "";
                }
            }
            ActionButton {
                width: parent.width
                height: 29
                label: "CLEAR ANCHORS"
                labelPixelSize: 9
                accentColor: Colors.yellow
                available: root.captures > 0
                onLeftClicked: {
                    if (root.telemetry.clearPsuCalibration())
                        root.notice = "ANCHORS CLEARED";
                }
            }
        }
    }
    Loader {
        id: identityEditor
        width: root.width
        active: root.advanced
        visible: active
        sourceComponent: Column {
            readonly property bool editingText: modelInput.editor.activeFocus || ratedInput.editor.activeFocus
            spacing: 6
            GohuText {
                width: parent.width
                text: "MANUAL // PSU NAMEPLATE"
                font.pixelSize: 10
                color: Colors.yellow
            }
            GohuText {
                width: parent.width
                text: "Model and rated watts (not a live reading)."
                wrapMode: Text.Wrap
                font.pixelSize: 10
                color: Colors.white
            }
            Rectangle {
                width: parent.width
                height: 27
                color: Colors.black
                border.color: Colors.yellow
                PromptTextEditor {
                    id: modelInput
                    anchors.fill: parent
                    anchors.margins: 4
                    fontPixelSize: 11
                    text: root.telemetry ? root.telemetry.psuModel : ""
                    textColor: Colors.yellow
                    accessibleName: "PSU model"
                }
            }
            Rectangle {
                width: parent.width
                height: 27
                color: Colors.black
                border.color: Colors.yellow
                PromptTextEditor {
                    id: ratedInput
                    anchors.fill: parent
                    anchors.margins: 4
                    fontPixelSize: 11
                    text: root.telemetry && root.telemetry.psuRatedWatts
                        ? String(root.telemetry.psuRatedWatts) : ""
                    textColor: Colors.yellow
                    accessibleName: "PSU rated watts"
                }
            }
            ActionButton {
                width: parent.width
                height: 29
                label: "SAVE NAMEPLATE"
                labelPixelSize: 9
                accentColor: Colors.yellow
                available: !!root.telemetry && /^\d{0,4}$/.test(ratedInput.text.trim())
                onLeftClicked: {
                    const ok = root.telemetry.setPsuIdentity(modelInput.text.trim(), Number(ratedInput.text.trim()));
                    root.notice = ok ? "NAMEPLATE SAVED" : "INVALID NAMEPLATE";
                }
            }
        }
    }
    GohuText {
        visible: (root.advanced || root.calibrating) && root.notice !== ""
        width: parent.width
        text: root.notice
        wrapMode: Text.Wrap
        font.pixelSize: 9
        color: Colors.yellow
    }
}
