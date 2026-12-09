import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"
import "../services/tomograph/ServiceCatalog.js" as Catalog
import "../services/tomograph/RuntimeObservation.js" as Observation
import "../services/tomograph/ActivityHistory.js" as History

PanelWindow {
    id: root
    objectName: "tomographWindow"
    property bool menuOpen: false
    function toggle() { menuOpen = !menuOpen }
    readonly property var catalogRows: Catalog.entries()
    property string voiceState: ""
    property var voiceBusy: null
    property var killEnabled: null
    property var snapshotLoading: null
    property var miniLoading: null
    property var diagnosticBusy: null
    property var diagnosticFaulted: null
    property var archiveBusy: null
    property var workflowBusy: null
    property var memoryBusy: null
    property var memoryWaiting: null
    // The mapped window survives menu close; history is independent of delegates.
    property var activityBank: null
    property int historyCount: 0
    property double historySequence: 0
    property var selectedEvent: null
    property bool historyView: false
    function recordActivity(id, value) {
        if (activityBank && History.append(activityBank, id, value, Date.now())) {
            historyCount = activityBank.size;
            historySequence = activityBank.sequence;
            if (selectedEvent && selectedEvent.sequence <= historySequence - 256)
                selectedEvent = null;
        }
    }
    function selectHistoryGroup(group) {
        selectedEvent = activityBank ? History.groupEvent(activityBank, group) : null;
    }
    Component.onCompleted: {
        activityBank = History.create();
        recordActivity("voiceState", root.voiceState);
        recordActivity("voiceBusy", root.voiceBusy);
        recordActivity("killEnabled", root.killEnabled);
        recordActivity("snapshotLoading", root.snapshotLoading);
        recordActivity("miniLoading", root.miniLoading);
        recordActivity("diagnosticBusy", root.diagnosticBusy);
        recordActivity("diagnosticFaulted", root.diagnosticFaulted);
        recordActivity("archiveBusy", root.archiveBusy);
        recordActivity("workflowBusy", root.workflowBusy);
        recordActivity("memoryBusy", root.memoryBusy);
        recordActivity("memoryWaiting", root.memoryWaiting);
    }
    onVoiceStateChanged: recordActivity("voiceState", root.voiceState)
    onVoiceBusyChanged: recordActivity("voiceBusy", root.voiceBusy)
    onKillEnabledChanged: recordActivity("killEnabled", root.killEnabled)
    onSnapshotLoadingChanged: recordActivity("snapshotLoading", root.snapshotLoading)
    onMiniLoadingChanged: recordActivity("miniLoading", root.miniLoading)
    onDiagnosticBusyChanged: recordActivity("diagnosticBusy", root.diagnosticBusy)
    onDiagnosticFaultedChanged: recordActivity("diagnosticFaulted", root.diagnosticFaulted)
    onArchiveBusyChanged: recordActivity("archiveBusy", root.archiveBusy)
    onWorkflowBusyChanged: recordActivity("workflowBusy", root.workflowBusy)
    onMemoryBusyChanged: recordActivity("memoryBusy", root.memoryBusy)
    onMemoryWaitingChanged: recordActivity("memoryWaiting", root.memoryWaiting)
    property string selectedServiceId: ""
    property string selectedDomain: "ALL"
    readonly property var catalogDomains: Catalog.domains(catalogRows)
    readonly property var filteredRows: Catalog.filter(catalogRows, selectedDomain)
    function selectDomain(domain) {
        if (catalogDomains.indexOf(domain) < 0 || selectedDomain === domain) return;
        selectedDomain = domain;
        selectedServiceId = "";
        catalogPane.flickable.contentY = 0;
    }
    property color frameColor: Colors.cyan
    anchors { bottom: true; left: true }
    margins { bottom: 73; left: 15 }
    implicitWidth: Math.max(1, Math.min(420, screen ? screen.width - 30 : 420))
    implicitHeight: Math.max(1, Math.min(360, screen ? screen.height - 165 : 360))
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {
        x: panel.x
        y: panel.y
        width: root.menuOpen ? panel.width : 0
        height: root.menuOpen ? panel.height : 0
    }
    WindowPanelFrame {
        id: panel
        anchors.fill: parent
        anchors.margins: 10
        visible: root.menuOpen
        fillColor: Colors.black
        borderColor: root.frameColor
        borderWidth: 1
        clipContent: true
        Column {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 10
            Row {
                width: parent.width
                height: 34
                spacing: 7
                GohuText {
                    width: Math.max(0, parent.width - 41)
                    height: parent.height
                    verticalAlignment: Text.AlignVCenter
                    text: "TOMOGRAPH //"
                    color: root.frameColor
                    font.pixelSize: 16
                }
                CloseButton { onCloseRequested: root.menuOpen = false }
            }
            Rectangle { width: parent.width; height: 1; color: root.frameColor }
            Row {
                width: parent.width
                height: 30
                spacing: 6
                ActionButton {
                    width: (parent.width-6)/2; height: 30
                    label: "SERVICES"
                    selected: !root.historyView
                    onLeftClicked: root.historyView = false
                }
                ActionButton {
                    width: (parent.width-6)/2; height: 30
                    label: "ACTIVITY"
                    selected: root.historyView
                    onLeftClicked: root.historyView = true
                }
            }
            Loader {
                width: parent.width
                height: Math.max(0,parent.height-y)
                active: root.menuOpen && root.historyView
                visible: active
                sourceComponent: Component {
                    Column {
                        spacing: 4
                        TomographActivityDial {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: Math.max(0,Math.min(parent.width,parent.height-58))
                            height: width
                            count: root.historyCount
                            sequence: root.historySequence
                            selectedSequence: root.selectedEvent ? root.selectedEvent.sequence : 0
                            onSlotGroupRequested: function(group) { root.selectHistoryGroup(group) }
                        }
                        GohuText {
                            width: parent.width
                            wrapMode: Text.Wrap
                            textFormat: Text.PlainText
                            color: Colors.white
                            font.pixelSize: 11
                            text: root.selectedEvent ? "#" + root.selectedEvent.sequence + " // " + root.selectedEvent.id + " = " + root.selectedEvent.value
                                + "\n" + new Date(root.selectedEvent.atMs).toLocaleTimeString() + (root.selectedEvent.initial ? " // INITIAL" : " // CHANGE")
                                : "SELECT A SEGMENT // 4 SLOTS PER GROUP"
                        }
                    }
                }
            }
            GohuText {
                width: parent.width
                visible: !root.historyView
                text: root.filteredRows.length + "/" + root.catalogRows.length + " SOURCE RECORDS // PARTIAL INVENTORY"
                color: Colors.cyan
                font.pixelSize: 12
            }
            Flickable {
                visible: !root.historyView
                width: parent.width
                height: 30
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                flickableDirection: Flickable.HorizontalFlick
                contentWidth: domainButtons.implicitWidth
                contentHeight: height
                Row {
                    id: domainButtons
                    spacing: 5
                    Repeater {
                        model: root.menuOpen && !root.historyView ? root.catalogDomains : []
                        delegate: ActionButton {
                            required property string modelData
                            width: Math.max(48, modelData.length * 8 + 16)
                            height: 28
                            label: modelData.toUpperCase()
                            accentColor: Colors.cyan
                            selected: root.selectedDomain === modelData
                            acceptedButtons: Qt.LeftButton
                            onLeftClicked: root.selectDomain(modelData)
                        }
                    }
                }
            }
            NeonScrollPaneV2 {
                id: catalogPane
                visible: !root.historyView
                width: parent.width
                height: Math.max(0, parent.height - y)
                contentExtent: catalogContent.implicitHeight
                Column {
                    id: catalogContent
                    width: Math.max(0, parent.width - 24)
                    spacing: 6
                    Repeater {
                        model: root.menuOpen && !root.historyView ? root.filteredRows : []
                        delegate: Column {
                            required property var modelData
                            width: catalogContent.width
                            spacing: 4
                            ActionButton {
                                width: parent.width
                                height: 30
                                label: modelData.label
                                accentColor: Colors.cyan
                                selected: root.selectedServiceId === modelData.id
                                acceptedButtons: Qt.LeftButton
                                onLeftClicked: root.selectedServiceId =
                                    selected ? "" : modelData.id
                            }
                            GohuText {
                                width: parent.width
                                visible: root.selectedServiceId === modelData.id
                                wrapMode: Text.Wrap
                                textFormat: Text.PlainText
                                color: Colors.white
                                font.pixelSize: 12
                                text: modelData.domain + " // " + modelData.kind
                                    + "\nID // " + modelData.id
                                    + "\nSOURCE // " + modelData.source
                                    + "\nOWNER // " + modelData.owner
                                    + "\n" + modelData.detail + "\nRELATIONSHIPS // " + Catalog.relationshipText(modelData)
                                    + "\nDEFINED // SOURCE VERIFIED"
                                    + "\n" + Observation.describe(modelData.id, root.voiceState, root.voiceBusy, root.killEnabled, root.snapshotLoading, root.miniLoading, root.diagnosticBusy, root.diagnosticFaulted, root.archiveBusy, root.workflowBusy, root.memoryBusy, root.memoryWaiting)
                            }
                        }
                    }
                }
            }
        }
    }
}
