import QtQuick
import "../components"
import "../services/forest"
import "../services/forest/ForestCapacityPolicy.js" as CapacityPolicy

// Read-only P2C hardware view inside Forest's independent diagnostics popup.
// CHECK is an explicit local diagnostic, NOT a model readiness/admission gate.
// This view does not change the shared P0 source for header/model LIVE badges.
Item {
    id: hardware
    property string documentSelectionRole:"owned"
    // The actual Diagnostics menu supplies one document scope spanning the
    // heading, status, report, and subordinate visible labels. Standalone
    // mounts retain a local scope. Mixed/dynamic report is local-copy only.
    property var documentSelection: localSelection
    DocumentSelectionScope {
        id:localSelection
        anchors.fill:parent
        sessionEnabled:hardware.documentSelection===localSelection&&hardware.visible
        selectedTextDraftHandoff: selectionDraftEligible
            && typeof SelectedTextDraftRouter.notesDestination==="function"
            && typeof SelectedTextDraftRouter.cherryDestination==="function"
            ? function(destination,text){return SelectedTextDraftRouter.request(destination,text);} : null
    }
    component CapacityValueText: GohuText {
        id: reportText
        property int documentOrder: 0
        property bool guide: false
        textFormat: text.indexOf("<") >= 0 ? Text.AutoText : Text.PlainText
        DocumentSelectionFragment {
            owner:hardware.documentSelection;source:reportText
            sequence:reportText.documentOrder;draftEligible:reportText.guide
        }
    }
    component CapacityGuideText: CapacityValueText {guide:true}
    // Selected Tree is a UI presentation choice, not a C5 access grant.
    property string selectedModelName: ""
    property bool checkEnabled: false
    readonly property bool currentModelObservation:
        selectedModelName !== ""
        && capacity.status === "OBSERVED"
        && capacity.requestedModel === selectedModelName
        && capacity.data.model.name === selectedModelName
        && capacity.data.model.matched === true
    readonly property var memoryPlacement: currentModelObservation
        ? capacity.data.model.placement : {state:"UNKNOWN",share:null,label:"?"}
    // Explicitly retained samples are historical, not current resource hints.
    property var observationA: null
    property var observationB: null
    readonly property var captureCandidate: currentModelObservation && !capacity.scanning
        ? CapacityPolicy.holdMemoryObservation(capacity.status, selectedModelName,
            capacity.data, capacity.observationSequence, capacity.lastObservedLocalTime) : null
    function clearObservations() {
        observationA = null;
        observationB = null;
    }
    onSelectedModelNameChanged: clearObservations()
    function captureObservation(slot) {
        if (!captureCandidate || !visible) return false;
        if (slot === "A") observationA = captureCandidate;
        else if (slot === "B") observationB = captureCandidate;
        else return false;
        return true;
    }
    readonly property string snapshotStatus: capacity.status
    readonly property string lastObservedLocalTime: capacity.lastObservedLocalTime
    readonly property bool checking: capacity.scanning
    readonly property var snapshot: capacity.data
    readonly property var passiveCapacityReport: CapacityPolicy.passiveReport(capacity.status, capacity.data)
    function checkNow() {
        // The only P2C request for the selected model is this operator click.
        // Switching Tree cannot reinterpret prior report as a new model.
        if (!visible || !checkEnabled) return false;
        return capacity.inspectCapacity(selectedModelName);
    }

    ForestCapacityAdapter {
        id: capacity
    }

    Flickable {
        id: hardwareReportScroll
        anchors.fill: parent
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        contentHeight: reportColumn.height
        contentWidth: width
        flickableDirection: Flickable.VerticalFlick
        onContentYChanged:if(hardware.documentSelection)hardware.documentSelection.geometryEpoch++
        onWidthChanged:if(hardware.documentSelection)hardware.documentSelection.geometryChanged()
        // Same canonical wheel owner as the previous per-text editor, now
        // across the report instead of each independent surface.
        WheelHandler {
            target:null;blocking:true
            acceptedDevices:PointerDevice.Mouse|PointerDevice.TouchPad
            onWheel:event=>hardwareReportRail.handleWheel(event)
        }

        Column {
            id: reportColumn
            width: Math.max(0, hardwareReportScroll.width - hardwareReportRail.reservedExtent)
            spacing: 5

            Rectangle {
                width: parent.width
                height: 28
                color: Colors.dark
                border.width: 1
                border.color: Colors.cyan
                CapacityValueText {
                    documentOrder:100
                    anchors.left: parent.left
                    anchors.leftMargin: 7
                    anchors.right: checkButton.left
                    anchors.rightMargin: 6
                    anchors.verticalCenter: parent.verticalCenter
                    text: capacity.scanning ? "READING LOCAL DIAGNOSTICS"
                        : capacity.status === "OBSERVED"
                            ? "P2C OBSERVED " + capacity.lastObservedLocalTime
                        : capacity.status === "STALE" ? "P2C SNAPSHOT EXPIRED"
                        : capacity.status === "NOT_CHECKED" ? "PRESS CHECK"
                        : "OBSERVATION UNAVAILABLE"
                    font.pixelSize: 10
                    color: capacity.status === "OBSERVED" ? Colors.green : Colors.orange
                    elide: Text.ElideRight
                }
                Rectangle {
                    id: checkButton
                    anchors.right: parent.right
                    anchors.rightMargin: 5
                    anchors.verticalCenter: parent.verticalCenter
                    width: 61
                    height: 21
                    color: Colors.black
                    border.width: 1
                    border.color: Colors.cyan
                    Accessible.name: "Check local Forest P2C hardware diagnostics, read-only"
                    GohuText {
                        id:checkLabel
                        anchors.centerIn: parent
                        DocumentSelectionFragment {owner:hardware.documentSelection;source:checkLabel;sequence:110}
                        text: capacity.scanning ? "..." : "CHECK"
                        font.pixelSize: 9
                        color: Colors.cyan
                    }
                    MouseArea {
                        anchors.fill: parent
                        enabled: hardware.checkEnabled && hardware.visible && !capacity.scanning
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: hardware.checkNow()
                    }
                }
            }

            CapacityValueText {

                documentOrder:120
                width: parent.width
                text: "MODEL PREFLIGHT // " + (hardware.selectedModelName || "NONE SELECTED")
                textFormat: Text.PlainText
                font.pixelSize: 10
                color: Colors.magenta
                elide: Text.ElideRight
            }
            Rectangle {
                width: parent.width
                height: 48
                color: Colors.dark
                border.width: 1
                border.color: Colors.cyan
                CapacityValueText {
                    documentOrder:130
                    anchors.top: parent.top
                    anchors.topMargin: 8
                    anchors.left: parent.left
                    anchors.leftMargin: 7
                    anchors.right: parent.right
                    anchors.rightMargin: 7
                    text: hardware.currentModelObservation
                        ? ("INSTALLED " + (capacity.data.model.installed ? "YES" : "NO")
                            + " // RESIDENT " + (capacity.data.model.resident ? "YES" : "NO"))
                        : hardware.selectedModelName
                            ? "SELECTED MODEL NOT CHECKED // PRESS CHECK"
                            : "SELECT A MODEL TO CHECK EXACT MATCH"
                    textFormat: Text.PlainText
                    font.pixelSize: 9
                    elide: Text.ElideRight
                    color: hardware.currentModelObservation ? Colors.green : Colors.orange
                }
                CapacityValueText {
                    documentOrder:140
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 8
                    anchors.left: parent.left
                    anchors.leftMargin: 7
                    anchors.right: parent.right
                    anchors.rightMargin: 7
                    text: hardware.currentModelObservation
                        ? ("ARTIFACT " + capacity.data.model.artifactMiB
                            + " / RES MEM " + capacity.data.model.residentMiB
                            + " / VRAM REP " + capacity.data.model.vramMiB + " MiB")
                        : "MODEL METRICS // UNKNOWN"
                    textFormat: Text.PlainText
                    font.pixelSize: 9
                    elide: Text.ElideRight
                    color: Colors.cyan
                }
            }
            CapacityValueText {
                documentOrder:150
                width: parent.width
                text: hardware.currentModelObservation
                    ? "P2C TAGS/PS CROSS-CHECK // MATCH (ONE RESPONSE)"
                    : "P2C MODEL EVIDENCE // UNCHECKED OR REFUSED"
                textFormat: Text.PlainText
                font.pixelSize: 9
                color: hardware.currentModelObservation ? Colors.cyan : Colors.orange
                elide: Text.ElideRight
            }
            Rectangle {
                width: parent.width
                height: placementColumn.implicitHeight + 12
                color: Colors.dark
                border.width: 1
                border.color: Colors.cyan
                Column {
                    id: placementColumn
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 6
                    spacing: 4
                    CapacityGuideText {
                        documentOrder:160
                        width: parent.width
                        text: "MODEL MEMORY // REPORTED VRAM SHARE"
                        font.pixelSize: 10
                        color: Colors.magenta
                        wrapMode: Text.WordWrap
                    }
                    CapacityValueText {
                        documentOrder:170
                        width: parent.width
                        text: hardware.memoryPlacement.state === "NOT_RESIDENT"
                            ? "NOT RESIDENT // NO SHARE"
                            : hardware.memoryPlacement.share === null
                                ? "SHARE UNKNOWN // INSUFFICIENT COUNTERS"
                                : "VRAM / REPORTED RESIDENT BYTES // " + hardware.memoryPlacement.label
                        font.pixelSize: 9
                        color: Colors.cyan
                        wrapMode: Text.WordWrap
                    }
                    Rectangle {
                        id: placementTrack
                        width: parent.width
                        height: 8
                        visible: hardware.memoryPlacement.share !== null
                        color: Colors.black
                        border.width: 1
                        border.color: Colors.cyan
                        Rectangle {
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            anchors.margins: 1
                            width: Math.max(0, placementTrack.width - 2)
                                * (hardware.memoryPlacement.share === null ? 0 : hardware.memoryPlacement.share)
                            color: Colors.cyan
                        }
                    }
                    CapacityGuideText {
                        documentOrder:180
                        width: parent.width
                        text: "CPU/GPU EXECUTION SHARE // UNKNOWN"
                        font.pixelSize: 9
                        color: Colors.orange
                        wrapMode: Text.WordWrap
                    }
                    CapacityGuideText {
                        documentOrder:190
                        width: parent.width
                        text: "MEMORY COUNTERS ONLY // NOT GPU UTILIZATION OR HOST RAM SHARE"
                        font.pixelSize: 9
                        color: Colors.orange
                        wrapMode: Text.WordWrap
                    }
                }
            }
            Rectangle {
                width: parent.width
                height: sampleColumn.implicitHeight + 12
                color: Colors.dark
                border.width: 1
                border.color: Colors.cyan
                Column {
                    id: sampleColumn
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 6
                    spacing: 4
                    CapacityGuideText {
                        documentOrder:200
                        width: parent.width
                        text: "CONTEXT // MEMORY OBSERVATIONS"
                        color: Colors.magenta
                        font.pixelSize: 10
                        wrapMode: Text.WordWrap
                    }
                    CapacityValueText {
                        documentOrder:210
                        width: parent.width
                        text: hardware.currentModelObservation
                            && capacity.data.model.contextTokens !== null
                            ? "REPORTED CONTEXT // " + capacity.data.model.contextTokens + " TOKENS"
                            : "REPORTED CONTEXT // UNKNOWN"
                        color: Colors.cyan
                        font.pixelSize: 9
                        wrapMode: Text.WordWrap
                    }
                    Row {
                        width: parent.width
                        spacing: 3
                        Repeater {
                            model: ["HOLD A", "HOLD B", "CLEAR"]
                            delegate: Rectangle {
                                required property string modelData
                                required property int index
                                width: (sampleColumn.width - 6) / 3
                                height: 23
                                readonly property bool available: modelData === "CLEAR"
                                    ? !!hardware.observationA || !!hardware.observationB
                                    : !!hardware.captureCandidate
                                color: Colors.black
                                border.width: 1
                                border.color: available ? Colors.cyan : Colors.orange
                                Accessible.name: modelData + " historical resident memory observation"
                                GohuText {
                                    id:sampleActionLabel
                                    anchors.centerIn: parent
                                    DocumentSelectionFragment {owner:hardware.documentSelection;source:sampleActionLabel;sequence:220+sampleActionLabel.parent.index}
                                    text: parent.modelData
                                    font.pixelSize: 9
                                    color: parent.available ? Colors.cyan : Colors.orange
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    enabled: parent.available
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: {
                                        if (parent.modelData === "CLEAR") hardware.clearObservations();
                                        else hardware.captureObservation(parent.modelData === "HOLD A" ? "A" : "B");
                                    }
                                }
                            }
                        }
                    }
                    Repeater {
                        model: [hardware.observationA, hardware.observationB]
                        delegate: CapacityValueText {
                            documentOrder:230+index
                            required property var modelData
                            required property int index
                            width: sampleColumn.width
                            text: (index === 0 ? "A" : "B") + " // " + (modelData
                                ? modelData.model + " / CHECK " + modelData.sequence
                                    + " / " + modelData.time + " / OLLAMA " + modelData.version
                                    + "\nCTX " + (modelData.contextTokens === null ? "?" : modelData.contextTokens)
                                    + " / RES " + CapacityPolicy.memoryObservationLabel(modelData.residentBytes)
                                    + " / VRAM " + CapacityPolicy.memoryObservationLabel(modelData.vramBytes)
                                : "NO HELD OBSERVATION")
                            textFormat: Text.PlainText
                            font.pixelSize: 9
                            color: Colors.cyan
                            wrapMode: Text.WrapAnywhere
                        }
                    }
                    CapacityValueText {
                        documentOrder:240
                        width: parent.width
                        text: CapacityPolicy.observationComparison(hardware.observationA, hardware.observationB)
                        font.pixelSize: 9
                        color: Colors.orange
                        wrapMode: Text.WordWrap
                    }
                    CapacityGuideText {
                        documentOrder:250
                        width: parent.width
                        text: "HISTORICAL COUNTERS ONLY // NO PEAK OR MINIMUM REQUIREMENT"
                        font.pixelSize: 9
                        color: Colors.orange
                        wrapMode: Text.WordWrap
                    }
                }
            }
            CapacityGuideText {
                documentOrder:260
                width: parent.width
                text: "MODEL MEMORY REQUIREMENTS UNCALIBRATED // BENCHMARK HOLD"
                textFormat: Text.PlainText
                font.pixelSize: 9
                color: Colors.orange
                elide: Text.ElideRight
            }

            CapacityGuideText {

                documentOrder:270
                width: parent.width
                text: "HOST // SYSTEM HINTS, NOT MODEL REQUIREMENTS"
                textFormat: Text.PlainText
                font.pixelSize: 9
                color: Colors.magenta
                elide: Text.ElideRight
            }

            Rectangle {
                width: parent.width
                height: 28
                color: Colors.black
                border.width: 1
                border.color: Colors.cyan
                CapacityValueText {
                    documentOrder:280
                    anchors.centerIn: parent
                    text: "MEM AVAILABLE // " + capacity.data.hostRam + " MiB"
                    textFormat: Text.PlainText
                    font.pixelSize: 10
                    color: Colors.white
                }
            }
            Rectangle {
                width: parent.width
                height: 28
                color: Colors.black
                border.width: 1
                border.color: Colors.cyan
                CapacityValueText {
                    documentOrder:290
                    anchors.centerIn: parent
                    text: "CPU VISIBLE " + capacity.data.cpuVisible
                        + " // AFFINITY " + capacity.data.cpuAffinity
                    textFormat: Text.PlainText
                    font.pixelSize: 10
                    color: Colors.white
                }
            }
            CapacityValueText {
                documentOrder:300
                width: parent.width
                text: "DRM GPU // " + capacity.data.gpuHint
                    + " (" + capacity.data.gpuCount + " COUNTER SETS)"
                textFormat: Text.PlainText
                font.pixelSize: 10
                color: Colors.orange
                elide: Text.ElideRight
            }
            Repeater {
                model: capacity.data.gpuCards
                delegate: Rectangle {
                    id:gpuRow
                    required property int index
                    required property var modelData
                    width: reportColumn.width
                    height: 44
                    color: Colors.dark
                    border.width: 1
                    border.color: Colors.magenta
                    CapacityValueText {
                        documentOrder:310+gpuRow.index*2
                        anchors.top: parent.top
                        anchors.topMargin: 6
                        anchors.left: parent.left
                        anchors.leftMargin: 7
                        anchors.right: parent.right
                        anchors.rightMargin: 7
                        text: modelData.card.toUpperCase()
                            + " // TOTAL " + modelData.totalMiB
                            + " MiB / USED " + modelData.usedMiB + " MiB"
                        textFormat: Text.PlainText
                        font.pixelSize: 9
                        color: Colors.white
                        elide: Text.ElideRight
                    }
                    CapacityValueText {
                        documentOrder:311+gpuRow.index*2
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 6
                        anchors.left: parent.left
                        anchors.leftMargin: 7
                        anchors.right: parent.right
                        anchors.rightMargin: 7
                        text: "HEADROOM EST // " + modelData.headroomMiB
                            + " MiB (NOT ALLOCATABLE PROOF)"
                        textFormat: Text.PlainText
                        font.pixelSize: 9
                        color: Colors.orange
                        elide: Text.ElideRight
                    }
                }
            }
            ForestGroupObservationView {
                documentSelection:hardware.documentSelection;documentBase:500
                width: parent.width
            }
            ForestResourceFitExample {
                documentSelection:hardware.documentSelection;documentBase:700
                width: parent.width
            }
            CapacityGuideText {
                documentOrder:900
                width: parent.width
                text: "NO VERIFIED OLLAMA GPU MAPPING OR C5 PERMIT"
                textFormat: Text.PlainText
                font.pixelSize: 9
                color: Colors.orange
                wrapMode: Text.WordWrap
            }
            CapacityGuideText {
                documentOrder:910
                width: parent.width
                text: "NO BENCHMARK / NO INFERENCE / CHECK AGAIN TO REFRESH"
                textFormat: Text.PlainText
                font.pixelSize: 9
                color: Colors.cyan
                wrapMode: Text.WordWrap
            }
        }
    }
    NeonScrollBar {
        id: hardwareReportRail
        flickable: hardwareReportScroll
        handleStyle: "star"
        geometryMode: "viewport"
        rightInset: 2
        visible: hardware.visible && scrollable
    }
}
