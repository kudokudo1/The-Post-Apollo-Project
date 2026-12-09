import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"
import "FinanceChassisPolicy.js" as ChassisPolicy
import "WidgetPositionPolicy.js" as PositionPolicy
import "../services/tomograph/ServiceCatalog.js" as Catalog
import "../services/tomograph/RuntimeObservation.js" as Observation
import "../services/tomograph/ActivityHistory.js" as History

PanelWindow {
    id: root
    objectName: "tomographWindow"
    property bool menuOpen: false
    // The window owns actual geometry. Managed chrome only emits requests.
    property string chassisLevel: "compact"
    property var requestedPosition: null
    property bool positionLocked: false
    property bool dimensionLocked: false
    readonly property var positionOutput: screen ? ({x: 0, y: 0, width: viewportWidth, height: viewportHeight}) : null
    readonly property var positionArea: screen ? ({x: 15, y: 92, width: viewportWidth - 30, height: viewportHeight - 165}) : null
    readonly property var positionFootprint: ({width: implicitWidth, height: implicitHeight})
    readonly property var resolvedPosition: requestedPosition && screen && requestedPosition.output === screen.name
        ? PositionPolicy.leftBottomMargins(positionOutput, positionArea, positionFootprint, requestedPosition) : null
    readonly property bool manualPositionActive: !!resolvedPosition && resolvedPosition.ok
    readonly property int effectiveLeft: manualPositionActive ? resolvedPosition.left : 15
    readonly property int effectiveBottom: manualPositionActive ? resolvedPosition.bottom : 73
    function requestChassisLevel(level) {
        if (!menuOpen || dimensionLocked || ChassisPolicy.levels.indexOf(level) < 0) return false;
        chassisLevel = level;
        return true;
    }
    function requestPosition(output, x, y) {
        if (!menuOpen || positionLocked || !screen || screen.name !== output) return false;
        const target = PositionPolicy.leftBottomMargins(positionOutput, positionArea, positionFootprint, {x:x, y:y});
        if (!target.ok) return false;
        requestedPosition = {output: output, x: Math.round(target.x), y: Math.round(target.y)};
        return true;
    }
    function requestLocks(lockPosition, lockDimensions) {
        if (!menuOpen || typeof lockPosition !== "boolean" || typeof lockDimensions !== "boolean") return false;
        if (lockPosition && !positionLocked) {
            if (!screen || !requestPosition(screen.name, effectiveLeft, viewportHeight - effectiveBottom - implicitHeight)) return false;
        }
        positionLocked = lockPosition;
        dimensionLocked = lockDimensions;
        return true;
    }
    readonly property int viewportWidth: screen && screen.width > 0 ? screen.width : 420
    readonly property int viewportHeight: screen && screen.height > 0 ? screen.height : 525
    readonly property int targetWidth: chassisLevel === "compact" ? 420 : chassisLevel === "expanded" ? 800 : viewportWidth
    readonly property int targetHeight: chassisLevel === "compact" ? 360 : chassisLevel === "expanded" ? 720 : viewportHeight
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
    property var notificationActive: null
    property var notificationHistoryEnabled: null
    property var notificationStorage: null
    property var alarmEnabled: null
    property var alarmRinging: null
    property var alarmStorage: null
    property var todoStorage: null
    property var notesStorage: null
    property var notesAttachmentBusy: null
    property var placeStorage: null
    property var spatialRegistrations: null
    property var favoriteMemberships: null
    property var favoriteDetailMemberships: null
    property var favoriteMonitorMemberships: null
    property var favoriteTaskMemberships: null
    property var hubLayoutIssue: null
    property var connectionsPublicSources: null
    property var connectionsKeyRequired: null
    property var connectionsUnverifiedAccounts: null
    property var soundBusy: null
    property var soundLoaded: null
    // The mapped window survives menu close; history is independent of delegates.
    property var activityBank: null
    property int historyCount: 0
    property double historySequence: 0
    property var selectedEvent: null
    property bool selectionExpired: false
    readonly property double oldestSequence: historyCount ? historySequence-historyCount+1 : 0
    property bool historyView: false
    property bool resourcesView: false
    property var resourceReader: null
    property bool resourceStartSelf: false
    function openServiceActivity(id) {
        const link=Catalog.evidenceLinks(id).activity;
        if (!link) return;
        selectHistoryFilter(link);
        resourcesView=false;
        historyView=true;
    }
    function openServiceResources(id) {
        if (Catalog.evidenceLinks(id).resource!=="mini-history-bank") return;
        resourceStartSelf=false;
        historyView=false;
        resourcesView=true;
    }
    property bool timelineView: false
    function selectHistorySequence(sequence) {
        const event=History.eventAt(activityBank,sequence);
        if(event && History.matches(event,historyFilter)) {
            selectedEvent=event;
            selectionExpired=false;
        }
    }
    property string historyFilter: "ALL"
    readonly property var historyFilters: History.filters()
    function selectHistoryFilter(filter) {
        if (historyFilters.indexOf(filter)<0 || historyFilter===filter) return;
        historyFilter=filter;
        if (selectedEvent && !History.matches(selectedEvent,filter)) selectedEvent=null;
        selectionExpired=false;
    }
    function recordActivity(id, value) {
        if (activityBank && History.append(activityBank, id, value, Date.now())) {
            historyCount = activityBank.size;
            historySequence = activityBank.sequence;
            if (selectedEvent && selectedEvent.sequence < oldestSequence) {
                selectedEvent = null;
                selectionExpired = true;
            }
        }
    }
    function selectHistoryGroup(group) {
        selectedEvent = activityBank ? History.filteredGroup(activityBank, group, historyFilter) : null;
        selectionExpired = false;
    }
    function stepHistory(direction) {
        const event = History.filteredStep(activityBank, selectedEvent ? selectedEvent.sequence : 0, direction, historyFilter);
        if (event) { selectedEvent = event; selectionExpired = false; }
    }
    function selectLatest() {
        selectedEvent = History.filteredStep(activityBank, 0, -1, historyFilter);
        selectionExpired = false;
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
        recordActivity("notificationActive", root.notificationActive);
        recordActivity("notificationHistoryEnabled", root.notificationHistoryEnabled);
        recordActivity("notificationStorage", root.notificationStorage);
        recordActivity("alarmEnabled", root.alarmEnabled);
        recordActivity("alarmRinging", root.alarmRinging);
        recordActivity("alarmStorage", root.alarmStorage);
        recordActivity("todoStorage", root.todoStorage);
        recordActivity("notesStorage", root.notesStorage);
        recordActivity("notesAttachmentBusy", root.notesAttachmentBusy);
        recordActivity("placeStorage", root.placeStorage);
        recordActivity("spatialRegistrations", root.spatialRegistrations);
        recordActivity("favoriteMemberships", root.favoriteMemberships);
        recordActivity("favoriteDetailMemberships", root.favoriteDetailMemberships);
        recordActivity("favoriteMonitorMemberships", root.favoriteMonitorMemberships);
        recordActivity("favoriteTaskMemberships", root.favoriteTaskMemberships);
        recordActivity("hubLayoutIssue", root.hubLayoutIssue);
        recordActivity("connectionsPublicSources", root.connectionsPublicSources);
        recordActivity("connectionsKeyRequired", root.connectionsKeyRequired);
        recordActivity("connectionsUnverifiedAccounts", root.connectionsUnverifiedAccounts);
        recordActivity("soundBusy", root.soundBusy);
        recordActivity("soundLoaded", root.soundLoaded);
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
    onNotificationActiveChanged: recordActivity("notificationActive", root.notificationActive)
    onNotificationHistoryEnabledChanged: recordActivity("notificationHistoryEnabled", root.notificationHistoryEnabled)
    onNotificationStorageChanged: recordActivity("notificationStorage", root.notificationStorage)
    onAlarmEnabledChanged: recordActivity("alarmEnabled", root.alarmEnabled)
    onAlarmRingingChanged: recordActivity("alarmRinging", root.alarmRinging)
    onAlarmStorageChanged: recordActivity("alarmStorage", root.alarmStorage)
    onTodoStorageChanged: recordActivity("todoStorage", root.todoStorage)
    onNotesStorageChanged: recordActivity("notesStorage", root.notesStorage)
    onNotesAttachmentBusyChanged: recordActivity("notesAttachmentBusy", root.notesAttachmentBusy)
    onPlaceStorageChanged: recordActivity("placeStorage", root.placeStorage)
    onSpatialRegistrationsChanged: recordActivity("spatialRegistrations", root.spatialRegistrations)
    onFavoriteMembershipsChanged: recordActivity("favoriteMemberships", root.favoriteMemberships)
    onFavoriteDetailMembershipsChanged: recordActivity("favoriteDetailMemberships", root.favoriteDetailMemberships)
    onFavoriteMonitorMembershipsChanged: recordActivity("favoriteMonitorMemberships", root.favoriteMonitorMemberships)
    onFavoriteTaskMembershipsChanged: recordActivity("favoriteTaskMemberships", root.favoriteTaskMemberships)
    onHubLayoutIssueChanged: recordActivity("hubLayoutIssue", root.hubLayoutIssue)
    onConnectionsPublicSourcesChanged: recordActivity("connectionsPublicSources", root.connectionsPublicSources)
    onConnectionsKeyRequiredChanged: recordActivity("connectionsKeyRequired", root.connectionsKeyRequired)
    onConnectionsUnverifiedAccountsChanged: recordActivity("connectionsUnverifiedAccounts", root.connectionsUnverifiedAccounts)
    onSoundBusyChanged: recordActivity("soundBusy", root.soundBusy)
    onSoundLoadedChanged: recordActivity("soundLoaded", root.soundLoaded)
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
    margins { bottom: root.effectiveBottom; left: root.effectiveLeft }
    implicitWidth: Math.max(1, Math.min(targetWidth, screen ? viewportWidth - 30 : 420))
    implicitHeight: Math.max(1, Math.min(targetHeight, screen ? viewportHeight - 165 : 360))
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
        managed: true
        widgetName: "TOMOGRAPH"
        soulExplanation: "Read-only source inventory, activity history and resource evidence. Closing the window does not stop monitored services."
        prismExplanation: "Cyan identifies the observation chassis; state colors describe individual evidence, not control authority."
        currentSize: root.chassisLevel
        sizeOptions: ChassisPolicy.levels.map(level => ({id: level, label: level === "fullscreen" ? "FULL" : level.toUpperCase()}))
        positionSupported: true
        geometryOutputName: root.screen ? root.screen.name : ""
        geometryOutput: root.positionOutput
        geometryArea: root.positionArea
        geometryFootprint: root.positionFootprint
        positionCustom: root.requestedPosition !== null
        positionReadout: root.manualPositionActive ? "CUSTOM" : "DOCK DEFAULT"
        lockSupported: true
        positionLocked: root.positionLocked
        dimensionLocked: root.dimensionLocked
        // Persistence and startup respawn await explicit store enrollment.
        onManagedSizeRequested: level => root.requestChassisLevel(level)
        onManagedPositionRequested: (output,x,y) => root.requestPosition(output,x,y)
        onManagedPositionResetRequested: if (root.menuOpen && !root.positionLocked) root.requestedPosition = null
        onManagedLocksRequested: (lockPosition,lockDimensions) => root.requestLocks(lockPosition,lockDimensions)
        onManagedCloseRequested: root.menuOpen = false
        managedBodyItem: tomographBody
        Column {
            id: tomographBody
            parent: panel.managedBodyHost
            anchors.fill: parent
            spacing: 10
            Row {
                width: parent.width
                height: 30
                spacing: 6
                ActionButton {
                    width: (parent.width-12)/3; height: 30
                    label: "SERVICES"
                    selected: !root.historyView && !root.resourcesView
                    onLeftClicked: { root.historyView=false; root.resourcesView=false; }
                }
                ActionButton {
                    width: (parent.width-12)/3; height: 30
                    label: "ACTIVITY"
                    selected: root.historyView
                    onLeftClicked: { root.resourcesView=false; root.historyView=true; }
                }
                ActionButton {
                    width: (parent.width-12)/3; height: 30
                    label: "RESOURCES"
                    selected: root.resourcesView
                    onLeftClicked: { root.historyView=false; root.resourcesView=true; }
                }
            }
            Loader {
                width: parent.width
                height: Math.max(0,parent.height-y)
                active: root.menuOpen && root.resourcesView
                visible: active
                sourceComponent: TomographResourcePane {
                    reader: root.resourceReader
                    selfView: root.resourceStartSelf
                    selfReader: function() { return History.resourceUsage(root.activityBank); }
                }
            }
            Loader {
                width: parent.width
                height: Math.max(0,parent.height-y)
                active: root.menuOpen && root.historyView
                visible: active
                sourceComponent: Component {
                    Column {
                        id: activityPage
                        spacing: 4
                        // Sequence is the explicit invalidation signal for the mutable ring.
                        readonly property var summary: {
                            const revision = root.historySequence;
                            return History.filterSummary(root.activityBank, root.historyFilter);
                        }
                        Flickable {
                            width: parent.width
                            height: 26
                            clip: true
                            flickableDirection: Flickable.HorizontalFlick
                            boundsBehavior: Flickable.StopAtBounds
                            contentWidth: historyFilterButtons.implicitWidth
                            contentHeight: height
                            Row {
                                id: historyFilterButtons
                                spacing: 4
                                Repeater {
                                    model: root.historyFilters
                                    delegate: ActionButton {
                                        required property string modelData
                                        width: Math.max(44,modelData.length*7+12)
                                        height: 26
                                        label: modelData
                                        accentColor: Colors.cyan
                                        selected: root.historyFilter===modelData
                                        acceptedButtons: Qt.LeftButton
                                        onLeftClicked: root.selectHistoryFilter(modelData)
                                    }
                                }
                            }
                        }
                        Row {
                            width: parent.width
                            height: 26
                            spacing: 4
                            ActionButton {
                                width: (parent.width-4)/2; height: 26
                                label: "DIAL"
                                selected: !root.timelineView
                                accentColor: Colors.cyan
                                acceptedButtons: Qt.LeftButton
                                onLeftClicked: root.timelineView=false
                            }
                            ActionButton {
                                width: (parent.width-4)/2; height: 26
                                label: "TIMELINE"
                                selected: root.timelineView
                                accentColor: Colors.cyan
                                acceptedButtons: Qt.LeftButton
                                onLeftClicked: root.timelineView=true
                            }
                        }
                        Loader {
                            anchors.horizontalCenter: parent.horizontalCenter
                            active: !root.timelineView
                            visible: active
                            width: Math.max(0,Math.min(parent.width,parent.height-150))
                            height: width
                            sourceComponent: TomographActivityDial {
                                count: root.historyCount
                                matchingCount: activityPage.summary.count
                                matchingGroups: activityPage.summary.groups
                                filterLabel: root.historyFilter
                                sequence: root.historySequence
                                selectedSequence: root.selectedEvent ? root.selectedEvent.sequence : 0
                                onSlotGroupRequested: function(group) { root.selectHistoryGroup(group) }
                            }
                        }
                        Loader {
                            active: root.timelineView
                            visible: active
                            width: parent.width
                            height: Math.max(0,parent.height-150)
                            sourceComponent: TomographActivityTimeline {
                                model: {
                                    const revision=root.historySequence;
                                    return History.timeline(root.activityBank,root.historyFilter);
                                }
                                selectedSequence: root.selectedEvent ? root.selectedEvent.sequence : 0
                                onEventRequested: function(sequence) { root.selectHistorySequence(sequence) }
                            }
                        }
                        Row {
                            width: parent.width
                            height: 28
                            spacing: 4
                            ActionButton {
                                width: 44; height: 28
                                label: "<"
                                accentColor: Colors.yellow
                                enabled: activityPage.summary.count > 0 && (!root.selectedEvent || root.selectedEvent.sequence > activityPage.summary.first)
                                onLeftClicked: root.stepHistory(-1)
                            }
                            GohuText {
                                width: Math.max(0,parent.width-44-44-74-12)
                                height: 28
                                text: root.selectedEvent ? "#" + root.selectedEvent.sequence : "--"
                                color: Colors.yellow
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                font.pixelSize: 12
                            }
                            ActionButton {
                                width: 44; height: 28
                                label: ">"
                                accentColor: Colors.yellow
                                enabled: activityPage.summary.count > 0 && (!root.selectedEvent || root.selectedEvent.sequence < activityPage.summary.last)
                                onLeftClicked: root.stepHistory(1)
                            }
                            ActionButton {
                                width: 74; height: 28
                                label: "LATEST"
                                accentColor: Colors.cyan
                                enabled: activityPage.summary.count > 0
                                onLeftClicked: root.selectLatest()
                            }
                        }
                        GohuText {
                            width: parent.width
                            wrapMode: Text.Wrap
                            textFormat: Text.PlainText
                            color: Colors.white
                            font.pixelSize: 11
                            text: root.selectedEvent ? "#" + root.selectedEvent.sequence + " // " + root.selectedEvent.id + " = " + root.selectedEvent.value
                                + "\n" + new Date(root.selectedEvent.atMs).toLocaleTimeString() + (root.selectedEvent.initial ? " // INITIAL" : " // CHANGE")
                                : root.selectionExpired ? "EVENT OVERWRITTEN // SELECT ANOTHER" : activityPage.summary.count===0 ? "NO MATCHING EVENTS" : root.timelineView ? "SELECT AN EVENT MARK" : "SELECT A SEGMENT // 4 SLOTS PER GROUP"
                        }
                    }
                }
            }
            GohuText {
                width: parent.width
                visible: !root.historyView && !root.resourcesView
                text: root.filteredRows.length + "/" + root.catalogRows.length + " SOURCE RECORDS // PARTIAL INVENTORY"
                color: Colors.cyan
                font.pixelSize: 12
            }
            Flickable {
                visible: !root.historyView && !root.resourcesView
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
                        model: root.menuOpen && !root.historyView && !root.resourcesView ? root.catalogDomains : []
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
                visible: !root.historyView && !root.resourcesView
                width: parent.width
                height: Math.max(0, parent.height - y)
                contentExtent: catalogContent.implicitHeight
                Column {
                    id: catalogContent
                    width: Math.max(0, parent.width - 24)
                    spacing: 6
                    Repeater {
                        model: root.menuOpen && !root.historyView && !root.resourcesView ? root.filteredRows : []
                        delegate: Column {
                            required property var modelData
                            readonly property var evidence: Catalog.evidenceLinks(modelData.id)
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
                            Row {
                                width: parent.width
                                height: 28
                                spacing: 4
                                visible: root.selectedServiceId === modelData.id && (!!evidence.activity || !!evidence.resource)
                                ActionButton {
                                    visible: !!evidence.activity
                                    width: (parent.width-4)/2; height: 28
                                    label: "ACTIVITY"
                                    accentColor: Colors.cyan
                                    acceptedButtons: Qt.LeftButton
                                    onLeftClicked: root.openServiceActivity(modelData.id)
                                }
                                ActionButton {
                                    visible: !!evidence.resource
                                    width: (parent.width-4)/2; height: 28
                                    label: "RESOURCES"
                                    accentColor: Colors.magenta
                                    acceptedButtons: Qt.LeftButton
                                    onLeftClicked: root.openServiceResources(modelData.id)
                                }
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
                                    + "\nACTIVITY HISTORY // " + (evidence.activity || "NOT CONNECTED")
                                    + "\nRESOURCE ACCOUNTING // " + (evidence.resource || "NOT CONNECTED")
                                    + "\n" + Observation.describe(modelData.id, root.voiceState, root.voiceBusy, root.killEnabled, root.snapshotLoading, root.miniLoading, root.diagnosticBusy, root.diagnosticFaulted, root.archiveBusy, root.workflowBusy, root.memoryBusy, root.memoryWaiting, root.notificationActive, root.notificationHistoryEnabled, root.notificationStorage, root.alarmEnabled, root.alarmRinging, root.alarmStorage, root.todoStorage, root.notesStorage, root.notesAttachmentBusy, root.placeStorage, root.spatialRegistrations, root.favoriteMemberships, root.favoriteDetailMemberships, root.favoriteMonitorMemberships, root.favoriteTaskMemberships, root.hubLayoutIssue, root.connectionsPublicSources, root.connectionsKeyRequired, root.connectionsUnverifiedAccounts, root.soundBusy, root.soundLoaded)
                            }
                        }
                    }
                }
            }
        }
    }
}
