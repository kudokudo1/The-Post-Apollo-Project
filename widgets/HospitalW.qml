import QtQuick
import "../components/MenuKeyboardFocusPolicy.js" as MenuFocus
import Quickshell
import Quickshell.Wayland
import qs.components
import "../services/git"
import "../services/hospital"
import qs.services.notifications
import "../services/notifications/HospitalCertificationNotificationPolicy.js" as CertificationNotificationPolicy
import "../services/hospital/HospitalWorkforceRosterPolicy.js" as WorkforceRosterPolicy
import "../services/hospital/HospitalWorkforceViewPolicy.js" as WorkforceViewPolicy
import "../services/hospital/HospitalWorkerAttentionPolicy.js" as WorkerAttentionPolicy
import "../services/hospital/HospitalWorkerConnectionPolicy.js" as WorkerConnectionPolicy
import "../services/hospital/HospitalSurgeryStartupPolicy.js" as SurgeryStartupPolicy
import "../services/hospital/HospitalHorizontalChassisPolicy.js" as SurgeryWidthPolicy
import "ApolloMixerSizePolicy.js" as CustomSize
import "../services/github"
import QtQuick.Effects
import Qt5Compat.GraphicalEffects

PanelWindow {
    id: root

    readonly property bool tomographHospitalRuntimeOperating: doctorRuntimeService.operating
    readonly property bool tomographHospitalRuntimeRefreshing: doctorRuntimeService.refreshing
    readonly property bool tomographHospitalRuntimeCancelling: doctorRuntimeService.cancelling
    readonly property bool tomographHospitalRuntimeQuickRunning: doctorRuntimeService.quickRunning
    readonly property bool tomographHospitalRuntimeFeedbackRunning: doctorRuntimeService.feedbackRunning
    readonly property bool tomographHospitalDispatchBusy: persistentDispatchService.busy
    readonly property bool tomographHospitalReportLoading: roomReportService.loading
    readonly property bool tomographHospitalReportCatalogLoading: roomReportCatalogService.loading
    readonly property bool tomographHospitalAssignmentLoading: assignmentService.loading
    readonly property bool tomographHospitalAssignmentWriting: assignmentService.writing
    readonly property bool tomographHospitalAssignmentOrchestrating: assignmentService.orchestrating
    property bool menuOpen: false
    property var geometryStore:null
    readonly property alias placementOwner:placement
    // Cherry receives only the exclusive broker, never the raw recorder.
    property bool cherryMicrophoneEnabled: false
    readonly property var cherryMicrophoneBroker: workforceSpeechInputService.cherryMicrophoneBroker
    readonly property bool receptionistVoiceBusy: speechInputService.busy
    property bool keyboardActive: true
    property bool keyboardLock: false
    property bool relationshipFocusModeActive: false
    property bool relationshipFocused: false
    property bool focusKeyTraceEnabled: false

    // Hospital event producers keep their own execution/authority paths.
    // This is display-only fanout after confirmed Room operation signals.
    function publishRoomOutcome(title, description, severity, eventType) {
        const room = String(roomService.team || root.selectedRoomTeam || "").trim();
        const patient = String(roomService.repository || "").trim();
        if (!room || !patient)
            return;

        NotificationsService.pushRich({
            "source": "HOSPITAL",
            // Preserve the historical Hospital source-policy key. New
            // notifications must obey existing DND, snooze, and Favorites.
            "sourceId": "hospital",
            "category": "internal",
            "severity": severity,
            "title": title,
            "message": description + " // ROOM " + room,
            "tags": ["hospital", "room", eventType],
            "context": {
                "repository": patient,
                "roomId": room,
                "eventType": eventType
            }
        });
    }

    // Permanent-mapped overlay: initial owner claim may precede compositor
    // commitment of the changed keyboard input region. Notifications already
    // uses this one-shot, bounded retry. Never retry if focus changed away,
    // a text editor/dial owns keys, or Qt reports our window active.
    Timer {
        id: hospitalOpenFocusRetry
        interval: 48
        repeat: false
        onTriggered: {
            if (!root.menuOpen || !root.keyboardActive
                    || keyboardFocusAnchor.Window.active || root.intercomTyping || root.receptionistTyping)
                return;
            root.keyboardOwnershipRequested();
            Qt.callLater(function() {
                if (root.menuOpen && root.keyboardActive
                        && !root.intercomTyping && !root.receptionistTyping
                        && !MenuFocus.protectedFocus(root.activeFocusItem))
                    keyboardFocusAnchor.forceActiveFocus();
            });
        }
    }
    signal keyboardOwnershipRequested()

    // Passive diagnostics only: no printable keys, editor text or shortcuts
    // are recorded. Keys handlers must NOT accept events or alter focus.
    function traceFocusNavigation(phase, event) {
        if (!focusKeyTraceEnabled || !menuOpen)
            return;
        const navigationKeys = [
            Qt.Key_Tab, Qt.Key_Backtab, Qt.Key_Left, Qt.Key_Right,
            Qt.Key_Up, Qt.Key_Down, Qt.Key_Return, Qt.Key_Enter
        ];
        if (navigationKeys.indexOf(event.key) < 0)
            return;
        console.warn("FOCUS_KEY_TRACE // hospital // " + phase
                     + " key=" + event.key
                     + " qtWindowActive=" + keyboardFocusAnchor.Window.active
                     + " anchorActive=" + keyboardFocusAnchor.activeFocus
                     + " keyboardActive=" + keyboardActive
                     + " keyboardLock=" + keyboardLock
                     + " koinoikosActive=" + relationshipFocusModeActive
                     + " selected=" + relationshipFocused);
    }
    signal githubPullRequestRequested(string repository, int number)

    property string selectedCommitSha: ""
    property string selectedRoomTeam: ""
    property bool remoteRefreshPending: false
    property int openAuditStaleInterval: 600000
    // Repeated menu toggles should not rescan every local Git worktree.
    // Explicit LOCAL REFRESH still bypasses this short in-session window.
    property int floorDiscoveryReuseInterval: 120000
    property real lastFloorDiscoveryAt: 0
    property bool openAuditPending: false
    property var lastOpenAuditByFloor: ({})
    property string auditedRoomTeam: ""
    property string pendingRoomAuditTeam: ""
    property string roomAuditInFlightTeam: ""
    property bool roomControlMode: false
    property string roomControlAction: ""
    property bool bedControlMode: false
    property string operationsSurface: ""
    // Pilot display only: never confuse discovered Git branches with registered Doctors.
    // Surgery opens to registered workers. Git branch topology remains one
    // click away, but technical branches are not stand-ins for AI workers.
    property bool workforceRosterVisible: true
    // Expand one staffed management panel INSIDE Surgery, never another route.
    property bool workforceManagerExpanded: false
    // WORKERS naming controls are operator actions, not provider instructions.
    property string rosterEditingRoomId: ""
    property string rosterEditingDoctorId: ""
    property string rosterIdentityMessage: ""
    property bool rosterIdentityRefreshPending: false
    property bool rosterDoctorRefreshPending: false
    readonly property var workforceRosterRows: WorkforceRosterPolicy.buildRoster(
        responsibilityService.durableRooms,
        responsibilityService.durableSessions,
        doctorService.doctors
    )
    // A view over the complete PX registry. Original IDs and actions stay unchanged.
    // "ACTIVE" means an ACTIVE PX Assignment, NOT a verified running AI.
    property string workforceRosterView: "ACTIVE"
    readonly property var workforceViewCounts:
        WorkforceViewPolicy.counts(root.workforceRosterRows)
    readonly property var workforceShownRows:
        WorkforceViewPolicy.filter(root.workforceRosterRows, root.workforceRosterView)
    readonly property int workforceAttentionCount:
        WorkerAttentionPolicy.countAttention(root.workforceRosterRows)
    readonly property int workforceConnectionGaps:
        WorkerConnectionPolicy.countPending(root.workforceRosterRows)
    // Exact durable Room and PX Session pinned when opening card actions.
    // A matching Git Team must never substitute for the registered Session.
    property string rosterFocusedRoomId: ""
    property string rosterFocusedSessionId: ""
    property string rosterFocusedMode: "continuity"
    // One-shot navigation preference, never authorization for attachment.
    property var rosterFocusedStaffingSelection: ({})
    readonly property var rosterFocusedRoomData: {
        const rooms = root.workforceRosterRows || [];
        for (let i = 0; i < rooms.length; ++i) {
            const row = rooms[i] || {};
            if (String(row.roomId || "") === root.rosterFocusedRoomId)
                return row;
        }
        return { roomId: root.rosterFocusedRoomId };
    }
    property string attentionSubview: "triage"
    property string attentionQueueRepository: ""
    property string attentionQueueBranch: ""
    property bool phoneMenuOpen: false
    property bool intercomMenuOpen: false
    property bool intercomTyping: false
    property bool receptionistTyping: false
    property string pendingRoundsRoomTeam: ""
    property int pendingRoundsFloorIndex: -1
    // Opt-in F1 INDEX floor pilot, OFF on every menu session. Real floor
    // switching has downstream room/audit/bed context consequences.
    property bool floorIndexPilotEnabled: false
    property string pendingReceptionTeam: ""
    property string pendingPhoneAttachTeam: ""
    property var pendingReceptionRoundsSelection: null
    property string selectedDoctorId: ""
    property string selectedProviderId: ""
    // Per-Room operator action; defaults and reopened views are read-only.
    property string explicitRoomProviderId: ""
    property string explicitRoomProviderTeam: ""

    readonly property bool operationsOpen:
        root.operationsSurface.length > 0
    readonly property var selectedDoctor:
        doctorService.doctorById(root.selectedDoctorId)
    readonly property var selectedProvider:
        providerService.providerById(root.selectedProviderId)
    readonly property var selectedRoomData:
        auditService.roomFor(selectedRoomTeam)
    readonly property string selectedRoomBranch: {
        const room = selectedRoomData || {};
        return String(room.branch || "");
    }
    readonly property bool bedIsClean:
        String(floorService.bedWorktree || "")
            .trim()
            .toUpperCase() === "CLEAN"
    readonly property bool bedAlreadyInSelectedRoom:
        selectedRoomBranch.length > 0
        && String(floorService.bedBranch || "") === selectedRoomBranch
    readonly property bool bedMoveEnabled:
        selectedRoomBranch.length > 0
        && floorService.bedPath.length > 0
        && !bedAlreadyInSelectedRoom
        && bedIsClean
        && !floorService.moveRunning
        && !roomService.running
        && !roomService.rehearsing
        && !roomService.integrating
        && !roomService.postOpRunning
        && !roomService.armed

    function defaultDoctorIdForRoom() {
        const team = String(root.selectedRoomTeam || "").trim();

        if (!team)
            return "";

        return "doctor-"
            + team.toLowerCase().replace(/[^a-z0-9]+/g, "-");
    }

    function firstAvailableProviderId() {
        const rows =
            Array.isArray(providerService.providers)
            ? providerService.providers
            : [];

        for (let i = 0; i < rows.length; ++i) {
            const row = rows[i] || {};
            if (row.available && row.id)
                return String(row.id);
        }

        return "";
    }

    function syncRoomAISelection() {
        const room = root.selectedRoomData || {};
        const roomDoctor = String(room.doctorId || "").trim();
        // PX Room records retain the saved provider; Git audit room rows
        // may not carry provider staffing at all.
        const storedRoomProvider =
            roomChatView.roomId === root.selectedRoomTeam
            ? String(roomChatView.storedProviderId || "").trim()
            : "";
        const roomProvider =
            storedRoomProvider || String(room.providerId || "").trim();

        root.selectedDoctorId =
            roomDoctor || root.defaultDoctorIdForRoom();

        const explicitRoomProvider =
            root.explicitRoomProviderTeam === root.selectedRoomTeam
            ? String(root.explicitRoomProviderId || "").trim()
            : "";
        if (explicitRoomProvider) {
            root.selectedProviderId = explicitRoomProvider;
            return;
        }

        if (roomProvider
                && (!providerService.loaded
                    || (providerService.providerById(roomProvider) || {}).available)) {
            root.selectedProviderId = roomProvider;
            return;
        }

        if (!root.selectedProviderId
                || !(providerService.providerById(
                    root.selectedProviderId
                ) || {}).available)
            root.selectedProviderId = root.firstAvailableProviderId();
    }

    // Work registry selection is separate from the repository audit.
    // Switching views never dispatches, binds, or starts a worker.
    // Read-only polling while the actual WORKERS list is visible.
    // No dispatch, approval, or runtime heartbeat is implied.
    Timer {
        id: workforceRecordPoll
        interval: 30000
        repeat: true
        running: root.menuOpen && root.workforceRosterVisible
            && root.operationsSurface === ""
            && root.rosterEditingRoomId.length === 0
        onTriggered: {
            if (!responsibilityService.graphLoading)
                responsibilityService.refreshDurableGraph();
        }
    }

    function setWorkforceRosterVisible(nextValue) {
        const enabled = !!nextValue;
        if (!enabled && root.rosterEditingRoomId
                && !root.closeRosterIdentityEditor())
            return;
        workforceRosterVisible = enabled;
        if (!enabled)
            root.workforceManagerExpanded = false;
        if (enabled) {
            responsibilityService.refreshDurableGraph();
            if (!doctorService.refreshing)
                doctorService.refresh();
        } else {
            root.requestOpenAudit();
            root.ensureFirstRoomSelected();
        }
    }

    function openRosterIdentityEditor(rosterValue) {
        const room = rosterValue || {};
        const id = String(room.roomId || "").trim();
        if (!id)
            return false;
        root.rosterEditingRoomId = id;
        root.rosterEditingDoctorId = String(room.doctorId || "").trim();
        root.rosterIdentityMessage = "";
        roomNameService.clearStatus();
        Qt.callLater(function() {
            if (root.rosterEditingRoomId !== id)
                return;
            rosterRoomNameField.text = room.nameIsFallback
                ? "" : String(room.name || "");
            const doctor = doctorService.doctorById(root.rosterEditingDoctorId);
            rosterDoctorNameField.text = doctor
                ? String(doctor.name || doctor.id || "")
                : "";
            rosterRoomNameField.forceActiveFocus();
        });
        return true;
    }

    function closeRosterIdentityEditor() {
        if (roomNameService.saving || doctorNameService.saving || doctorService.saving)
            return false;
        root.rosterEditingRoomId = "";
        root.rosterEditingDoctorId = "";
        root.rosterIdentityMessage = "";
        return true;
    }

    function saveRosterRoomName() {
        if (!root.rosterEditingRoomId)
            return false;
        return roomNameService.saveName(
            root.rosterEditingRoomId,
            rosterRoomNameField.text
        );
    }

    function saveRosterDoctorName() {
        const id = String(root.rosterEditingDoctorId || "").trim();
        const doctor = doctorService.doctorById(id);
        if (!id || !doctor) {
            root.rosterIdentityMessage =
                "WORKER NAME // NO REGISTERED DOCTOR // NO CHANGE";
            return false;
        }
        const name = String(rosterDoctorNameField.text || "").trim();
        if (name.length > 96) {
            root.rosterIdentityMessage =
                "WORKER NAME // 96 CHARACTERS MAXIMUM";
            return false;
        }
        root.rosterIdentityMessage = "WORKER NAME // SAVING";
        // Narrow PX name writer never re-saves role or status.
        return doctorNameService.saveName(doctor.id, name);
    }

    function refreshRosterAfterIdentitySave() {
        if (!responsibilityService.refreshDurableGraph())
            root.rosterIdentityRefreshPending = true;
    }

    function openRosterSession(rosterValue, modeValue) {
        const room = rosterValue || {};
        const id = String(room.roomId || "").trim();
        if (!id || !root.workforceRosterVisible)
            return false;
        const rows = root.workforceRosterRows || [];
        let current = null;
        for (let i = 0; i < rows.length; ++i) {
            if (String((rows[i] || {}).roomId || "") === id) {
                current = rows[i];
                break;
            }
        }
        if (!current)
            return false;

        root.leaveRoomControls();
        root.leaveBedControls();
        root.phoneMenuOpen = false;
        root.intercomMenuOpen = false;
        root.rosterFocusedRoomId = id;
        root.rosterFocusedSessionId = String(current.sessionId || "");
        if (modeValue !== "attachPreview")
            root.rosterFocusedStaffingSelection = ({});
        root.rosterFocusedMode = modeValue === "connections" ? "connections"
            : modeValue === "quick" ? "quick"
            : modeValue === "chat" ? "chat"
            : modeValue === "attachPreview" ? "attachPreview" : "continuity";
        root.operationsSurface = "registeredWorker";
        return true;
    }

    function rosterCurrentRoomIndex(rosterValue) {
        const room = rosterValue || {};
        const repository = String(room.repository || "").trim().toLowerCase();
        const selected = String(githubService.repoSlug || "").trim().toLowerCase();
        const team = String(room.team || "").trim();
        // Same name on another Patient must never select the wrong Room.
        if (!repository || !selected || repository !== selected || !team)
            return -1;
        return root.roomIndexOfTeam(team);
    }

    function openRoomQuick() {
        if (!root.selectedRoomTeam
                || !roomChatView.activeSessionId)
            return false;

        root.leaveRoomControls();
        root.leaveBedControls();
        root.phoneMenuOpen = false;
        root.intercomMenuOpen = false;
        root.operationsSurface = "quick";
        doctorRuntimeService.refresh();
        roomCheckpointService.refresh();
        roomReportService.refresh();
        assignmentService.refresh();
        return true;
    }

    // These are the already existing registry refresh routes used by the
    // registered-worker and staffing views. They expose read receipts, not
    // authority or an additional invocation.
    function hospitalRegistryReloadRoutes(includeProvider) {
        const routes=[
            {life:responsibilityService.readLifecycle,invoke:function(){return responsibilityService.refreshDurableGraph();}},
            {life:doctorService.readLifecycle,invoke:function(){if(!doctorService.refreshing)return doctorService.refresh();return false;}}
        ];
        if(includeProvider)routes.push({life:providerService.readLifecycle,invoke:function(){if(!providerService.refreshing)return providerService.refresh();return false;}});
        return routes;
    }

    function openRoomReports() {
        if (!root.selectedRoomTeam)
            return false;

        root.leaveRoomControls();
        root.leaveBedControls();
        root.phoneMenuOpen = false;
        root.intercomMenuOpen = false;
        root.operationsSurface = "roomReports";
        roomReportService.refresh();
        return true;
    }

    function openRoomCharts() {
        if (!root.selectedRoomTeam)
            return false;

        root.leaveRoomControls();
        root.leaveBedControls();
        root.phoneMenuOpen = false;
        root.intercomMenuOpen = false;
        root.operationsSurface = "charts";
        chartService.refreshAll();
        return true;
    }

    function openRoomChartSuggestions() {
        if (!root.selectedRoomTeam)
            return false;

        root.leaveRoomControls();
        root.leaveBedControls();
        root.phoneMenuOpen = false;
        root.intercomMenuOpen = false;
        root.operationsSurface = "chartSuggestions";
        chartService.refreshSuggestions();
        return true;
    }

    function openRoomAssignments() {
        if (!root.selectedRoomTeam)
            return false;

        root.leaveRoomControls();
        root.leaveBedControls();
        root.phoneMenuOpen = false;
        root.intercomMenuOpen = false;
        root.operationsSurface = "assignments";
        assignmentService.refresh();
        return true;
    }

    function openRoomChat() {
        if (!root.selectedRoomTeam || !floorService.bedPath)
            return false;

        root.leaveRoomControls();
        root.leaveBedControls();
        root.phoneMenuOpen = false;
        root.intercomMenuOpen = false;
        root.operationsSurface = "chat";
        root.syncRoomAISelection();
        return true;
    }

    function openRoomDoctor() {
        if (!root.selectedRoomTeam)
            return false;

        root.leaveRoomControls();
        root.leaveBedControls();
        root.phoneMenuOpen = false;
        root.intercomMenuOpen = false;
        root.operationsSurface = "doctor";
        root.syncRoomAISelection();

        if (!doctorService.refreshing)
            doctorService.refresh();

        if (!providerService.refreshing)
            providerService.refresh();

        return true;
    }

    function toggleCommitSelection(sha) {
        const candidate = String(sha || "");
        selectedCommitSha = selectedCommitSha === candidate ? "" : candidate;
    }

    function toggleRoomSelection(team) {
        const candidate = String(team || "");
        selectedRoomTeam = selectedRoomTeam === candidate ? "" : candidate;
    }

    function roomIndexOfTeam(team) {
        const wanted = String(team || "");
        const rows = auditService.rooms || [];

        if (!wanted || !Array.isArray(rows))
            return -1;

        for (let i = 0; i < rows.length; ++i) {
            const row = rows[i] || {};
            const candidate = String(row.team || row.branch || "");

            if (candidate === wanted)
                return i;
        }

        return -1;
    }

    function ensureRoomVisible(index) {
        const count = (auditService.rooms || []).length;

        if (index < 0 || index >= count)
            return;

        const stride = 61;
        const rowTop = index * stride;
        const rowBottom = rowTop + 54;
        const viewTop = hospitalScroll.contentY;
        const viewBottom = viewTop + hospitalScroll.height;

        if (rowTop < viewTop)
            hospitalScroll.contentY = rowTop;
        else if (rowBottom > viewBottom)
            hospitalScroll.contentY = Math.min(
                scrollRail.maxContentY,
                Math.max(0, rowBottom - hospitalScroll.height)
            );
    }

    function selectRoomIndex(index) {
        const rows = auditService.rooms || [];

        if (!Array.isArray(rows) || rows.length === 0)
            return;

        const clamped = Math.max(0, Math.min(rows.length - 1, Number(index)));
        const row = rows[clamped] || {};
        const team = String(row.team || row.branch || "");

        if (!team)
            return;

        selectedRoomTeam = team;
        ensureRoomVisible(clamped);
    }

    function cycleRoom(delta) {
        const rows = auditService.rooms || [];

        if (!Array.isArray(rows) || rows.length === 0)
            return;

        let index = roomIndexOfTeam(selectedRoomTeam);

        if (index < 0)
            index = Number(delta || 0) < 0 ? rows.length : -1;

        index = Math.max(
            0,
            Math.min(rows.length - 1, index + Number(delta || 0))
        );

        selectRoomIndex(index);
    }

    readonly property var roomControlLayout: [
        { name: "STATUS", x: 0, y: 0 },
        { name: "DIFF", x: 1, y: 0 },
        { name: "LOG", x: 2, y: 0 },
        { name: "REFRESH", x: 0, y: 1 },
        { name: "LAZYGIT", x: 1, y: 1 },
        { name: "PREPARE", x: 2, y: 1 },
        { name: "REHEARSE", x: 1, y: 2 },
        { name: "ARM", x: 0, y: 3 },
        { name: "INTEGRATE", x: 2, y: 3 }
    ]

    readonly property bool roomBaseActionsEnabled:
        !root.operationsOpen
        && root.selectedRoomTeam.length > 0
        && !roomService.running
        && !roomService.rehearsing
        && !roomService.integrating
        && !roomService.postOpRunning
        && !roomService.armed

    function roomControlEnabled(name) {
        const action = String(name || "");

        if (action === "STATUS"
                || action === "DIFF"
                || action === "LOG"
                || action === "REFRESH"
                || action === "LAZYGIT"
                || action === "PREPARE")
            return roomBaseActionsEnabled;

        if (action === "REHEARSE")
            return rehearseButton.enabledAction;

        if (action === "ARM")
            return armButton.enabledAction && !roomService.armed;

        if (action === "INTEGRATE")
            return integrateButton.enabledAction;

        return false;
    }

    function firstEnabledRoomControl() {
        const layout = roomControlLayout || [];

        for (let i = 0; i < layout.length; ++i) {
            const name = String(layout[i].name || "");

            if (roomControlEnabled(name))
                return name;
        }

        return "";
    }

    function enterRoomControls() {
        if (root.operationsOpen || !selectedRoomTeam)
            return;

        bedControlMode = false;
        roomControlMode = true;

        if (!roomControlEnabled(roomControlAction))
            roomControlAction = firstEnabledRoomControl();
    }

    function leaveRoomControls() {
        roomControlMode = false;
        roomControlAction = "";
    }

    function enterBedControls() {
        if (root.operationsOpen || !selectedRoomTeam)
            return;

        roomControlMode = false;
        roomControlAction = "";
        bedControlMode = true;
    }

    function leaveBedControls() {
        bedControlMode = false;
    }

    function invokeMoveBed() {
        if (root.operationsOpen
                || !menuOpen
                || !moveBedButton.enabledAction)
            return;

        floorService.moveBedToRoom(root.selectedRoomBranch);
    }

    function moveRoomControl(dx, dy) {
        if (root.operationsOpen)
            return;

        if (bedControlMode) {
            // The Bed box has one keyboard-selectable action: MOVE BED.
            // Left returns to the Room action grid. Down exits back to the
            // Room selector while keeping the current Room selected.
            if (Number(dx || 0) < 0) {
                enterRoomControls();
                return;
            }

            if (Number(dy || 0) > 0) {
                leaveBedControls();
                return;
            }

            return;
        }

        if (!roomControlMode) {
            if (Number(dy || 0) < 0)
                cycleRoom(-1);
            else if (Number(dy || 0) > 0)
                cycleRoom(1);
            else if (Number(dx || 0) < 0)
                cycleFloor(-1);
            else if (Number(dx || 0) > 0)
                cycleFloor(1);
            return;
        }

        if (!roomControlEnabled(roomControlAction))
            roomControlAction = firstEnabledRoomControl();

        const layout = roomControlLayout || [];
        let current = null;

        for (let i = 0; i < layout.length; ++i) {
            if (String(layout[i].name || "") === roomControlAction) {
                current = layout[i];
                break;
            }
        }

        if (!current) {
            roomControlAction = firstEnabledRoomControl();
            return;
        }

        let bestName = "";
        let bestScore = Number.MAX_VALUE;
        const horizontal = Number(dx || 0) !== 0;

        for (let i = 0; i < layout.length; ++i) {
            const candidate = layout[i];
            const name = String(candidate.name || "");

            if (!name
                    || name === roomControlAction
                    || !roomControlEnabled(name))
                continue;

            const deltaX = Number(candidate.x) - Number(current.x);
            const deltaY = Number(candidate.y) - Number(current.y);

            if (dx < 0 && deltaX >= 0)
                continue;
            if (dx > 0 && deltaX <= 0)
                continue;
            if (dy < 0 && deltaY >= 0)
                continue;
            if (dy > 0 && deltaY <= 0)
                continue;

            const primary = horizontal ? Math.abs(deltaX) : Math.abs(deltaY);
            const secondary = horizontal ? Math.abs(deltaY) : Math.abs(deltaX);
            const score = primary * 100 + secondary;

            if (score < bestScore) {
                bestScore = score;
                bestName = name;
            }
        }

        if (bestName) {
            roomControlAction = bestName;
            return;
        }

        if (Number(dx || 0) > 0) {
            enterBedControls();
            return;
        }

        // When there is no enabled control below the current one, Down exits
        // the Room action grid back to the Room selector. The Room itself
        // stays selected, so the next Up/Down moves between Rooms.
        if (Number(dy || 0) > 0)
            leaveRoomControls();
    }

    function performRoomControl(actionName) {
        const action = String(actionName || "");

        if (!roomControlEnabled(action))
            return;

        if (action === "STATUS"
                || action === "DIFF"
                || action === "LOG") {
            roomService.runInspection(action.toLowerCase());
            return;
        }

        if (action === "REFRESH") {
            patientService.refresh();
            root.runAuditForCurrentRoom();
            roomService.runInspection("status");
            return;
        }

        if (action === "LAZYGIT") {
            roomService.launchLazygit();
            return;
        }

        if (action === "PREPARE") {
            certificationCoordinator.prepare();
            return;
        }

        if (action === "REHEARSE") {
            certificationCoordinator.rehearse();
            return;
        }

        if (action === "ARM") {
            const gateState = certificationCoordinator.state;

            if (gateState === "CANDIDATE") {
                certificationCoordinator.requestVerification("");
                return;
            }

            if (gateState === "VERIFIED") {
                certificationCoordinator.certify();
                return;
            }

            if (gateState === "CERTIFIED")
                certificationCoordinator.arm();

            return;
        }

        if (action === "INTEGRATE")
            certificationCoordinator.integrate();
    }

    function activateRoomControl() {
        if (!roomControlMode)
            return;

        performRoomControl(roomControlAction);
    }

    function invokeRoomShortcut(actionName) {
        if (root.operationsOpen
                || !menuOpen
                || !selectedRoomTeam)
            return;

        performRoomControl(actionName);
    }

    function handleRoomEnter() {
        if (root.operationsOpen)
            return;

        if (!selectedRoomTeam) {
            selectRoomIndex(0);
            return;
        }

        if (bedControlMode) {
            invokeMoveBed();
            return;
        }

        if (!roomControlMode) {
            enterRoomControls();
            return;
        }

        activateRoomControl();
    }

    function ensureFirstRoomSelected() {
        const rows = auditService.rooms || [];

        // The WORKERS view must never auto-select a guessed Git Room.
        // This also avoids a second immediate Room audit on first opening.
        if (root.workforceRosterVisible || !menuOpen
                || selectedRoomTeam
                || !Array.isArray(rows)
                || rows.length === 0)
            return;

        selectRoomIndex(0);
    }

    function scheduleRoomEntryAudit(team) {
        const candidate = String(team || "").trim();

        auditedRoomTeam = "";
        pendingRoomAuditTeam = candidate;

        if (!candidate || !menuOpen)
            return;

        // Room entry owns the audit trigger. There is no settle/debounce
        // window: run immediately, or remain queued behind an audit that is
        // already in flight.
        runPendingRoomAudit();
    }

    function runPendingRoomAudit() {
        const candidate = String(pendingRoomAuditTeam || "");

        if (!candidate
                || !menuOpen
                || selectedRoomTeam !== candidate
                || auditService.running)
            return;

        roomAuditInFlightTeam = candidate;
        auditService.runAudit(false);
    }

    function runAuditForCurrentRoom() {
        const candidate = String(selectedRoomTeam || "").trim();

        if (candidate) {
            auditedRoomTeam = "";
            pendingRoomAuditTeam = candidate;
        }

        if (!auditService.running)
            roomAuditInFlightTeam = candidate;

        auditService.runAudit(false);
    }

    readonly property bool floorSwitchEnabled:
        !root.operationsOpen
        && floorService.floorCount > 1
        && !floorService.discovering
        && !patientService.refreshing
        && !roomService.running
        && !roomService.rehearsing
        && !roomService.integrating
        && !roomService.postOpRunning
        && !roomService.armed

    function selectFloor(index) {
        if (!floorSwitchEnabled)
            return;

        const requested = Number(index);
        const current = floorService.selectedFloorIndex;

        if (requested < 0
                || requested >= floorService.floorCount
                || requested === current)
            return;

        selectedCommitSha = "";
        selectedRoomTeam = "";
        roomService.clearResult();
        certificationCoordinator.bindRoom(roomService);
        auditService.resetResult();
        floorService.selectFloor(requested);
    }

    function cycleFloor(delta) {
        if (!floorSwitchEnabled)
            return;

        const count = floorService.floorCount;
        let current = floorService.selectedFloorIndex;

        if (count <= 0)
            return;

        if (current < 0)
            current = 0;

        const requested =
            (current + Number(delta || 0) + count) % count;

        selectFloor(requested);
    }

    readonly property bool bedSwitchEnabled:
        !root.operationsOpen
        && floorService.bedCount > 1
        && !floorService.discovering
        && !patientService.refreshing
        && !roomService.running
        && !roomService.rehearsing
        && !roomService.integrating
        && !roomService.postOpRunning
        && !roomService.armed

    function selectBed(index) {
        if (!bedSwitchEnabled)
            return;

        const requested = Number(index);

        if (requested < 0
                || requested >= floorService.bedCount
                || requested === floorService.selectedBedIndex)
            return;

        selectedCommitSha = "";
        roomService.clearResult();
        certificationCoordinator.bindRoom(roomService);
        floorService.selectBed(requested);
    }

    function cycleBed(delta) {
        if (!bedSwitchEnabled)
            return;

        const count = floorService.bedCount;
        let current = floorService.selectedBedIndex;

        if (count <= 0)
            return;

        if (current < 0)
            current = 0;

        selectBed(
            (current + Number(delta || 0) + count) % count
        );
    }

    onSelectedRoomTeamChanged: {
        // A choice for Room A can never become a write for Room B.
        root.explicitRoomProviderId = "";
        root.explicitRoomProviderTeam = "";
        root.selectedProviderId = "";
        root.leaveRoomControls();
        root.leaveBedControls();
        roomService.clearResult();
        certificationCoordinator.bindRoom(roomService);
        root.syncRoomAISelection();
        root.scheduleRoomEntryAudit(root.selectedRoomTeam);
    }

    // The panel is full height and anchored left at all widths.
    property int panelWidthTick: 0
    readonly property var panelWidthStops: CustomSize.stops
    // The shell uses level 3 to hide its tray. No intermediate tick, even
    // when its width is display-clamped to the maximum, enters that mode.
    readonly property int panelWidthLevel: panelWidthTick === 100 ? 3
        : panelWidthTick >= 67 ? 2 : panelWidthTick >= 33 ? 1 : 0
    readonly property int panelDisplayWidth:
        root.screen ? root.screen.width : 744 + panelLeftMargin + glowGutter
    readonly property var widthKnots: panelWidthStops.map((tick, level) => ({
        width: SurgeryWidthPolicy.panelWidth(level, panelDisplayWidth, panelLeftMargin, glowGutter),
        height: 0, right: 0
    }))
    readonly property int panelWidth: CustomSize.frameAt(panelWidthTick, widthKnots).width

    readonly property var managedWidthOptions: {
        const options = [];
        const widths = [];
        for (let i = 0; i < panelWidthStops.length; ++i) {
            const width = widthKnots[i].width;
            const previous = widths.indexOf(width);
            const option = { id: String(i), label: width + " PX" };
            if (previous < 0) {
                widths.push(width);
                options.push(option);
            } else if (panelWidthStops[i] === panelWidthTick) {
                options[previous] = option;
            }
        }
        return options;
    }

    function requestHospitalWidthTick(tick) {
        if (!menuOpen || !placement.ready || placement.dimensionLocked || !CustomSize.validTick(tick) || tick === panelWidthTick)
            return false;
        panelWidthTick = tick;
        return true;
    }

    function requestHospitalWidth(level) {
        if (!managedWidthOptions.some(option => option.id === level)
                || !requestHospitalWidthTick(panelWidthStops[Number(level)]))
            return false;
        keyboardOwnershipRequested();
        return true;
    }

    // Notifications' *visible* WindowPanelFrame is inset by frameInset=8
    // at BOTH ends of its stretched layer-shell window. Match that real
    // content rectangle rather than comparing physical screen heights.
    property var notificationsReference: null
    readonly property int notificationBottomGap:
        notificationsReference ? notificationsReference.panelBottomMargin : 5
    property int panelHeight: Math.max(1, height - frameInset * 2)
    property int panelTopMargin: 0
    // Extend the new floor-selector lane to the screen edge while keeping
    // the original Hospital content at the same desktop position.
    property int panelLeftMargin: 6
    property int frameInset: 8
    property int glowGutter: 14
    property int topGlowGutter: 9

    // Keep the same horizontal glow gutter as before. Vertically, the
    // compositor determines the panel's full height from top/bottom anchors.
    // No competing implicitHeight may reintroduce output overflow.
    implicitWidth: panelWidth + glowGutter * 2

    anchors {
        top: true
        bottom: true
        left: true
        right: false
    }

    ManagedTopLeftPlacement {
        id:placement
        widgetId:"hospital";geometryStore:root.geometryStore;outputScreen:root.screen;open:root.menuOpen
        movable:root.panelWidthTick!==100
        // The stretched top/bottom frame remains exactly aligned. Only
        // horizontal travel is admissible for the fixed-height Hospital.
        footprint:({width:root.implicitWidth,height:root.height})
        usableArea:root.screen?({x:0,y:root.panelTopMargin,width:root.screen.width,height:root.height}):null
        defaultOrigin:Qt.point(root.panelLeftMargin-root.glowGutter,root.panelTopMargin)
        allowedLevels:["width-0","width-1","width-2","width-3"]
        storedLevel:root.panelWidthStops.includes(root.panelWidthTick)?"width-"+root.panelWidthStops.indexOf(root.panelWidthTick):""
        restoreLevel:level=>{const i=placement.allowedLevels.indexOf(level);if(i<0)return false;root.panelWidthTick=root.panelWidthStops[i];return true;}
    }
    // A negative layer-shell margin crosses the neighboring monitor's
    // global origin; Qt then attributes this window to that other screen.
    // Keep the native surface on its admitted output and shift only the
    // already-offscreen glow gutter; visible chassis and custom position stay.
    readonly property real logicalLeftMargin: placement.custom?placement.left:panelLeftMargin-glowGutter
    readonly property real clippedLeftGutter: Math.max(0,-logicalLeftMargin)
    margins {
        top: panelTopMargin
        left: Math.max(0,logicalLeftMargin)
        right: 0
        bottom: notificationBottomGap
    }

    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus:
        !root.menuOpen || !root.keyboardActive
        ? WlrKeyboardFocus.None
        : root.keyboardLock
        ? WlrKeyboardFocus.Exclusive
        : WlrKeyboardFocus.OnDemand

    color: "transparent"
    surfaceFormat.opaque: false

    // Live opening/closing A/B test (October 13, 2026) reproduced crashes
    // under repeated unmap/remap. Retain the mapped, click-through surface
    // while closed; do not alter existing focus or mask rules.
    visible: true

    mask: Region {
        x: 0
        y: 0
        width: root.menuOpen ? Math.max(0,root.width-root.clippedLeftGutter) : 0
        height: root.menuOpen ? root.height : 0
    }

    Item {
        id: keyboardFocusAnchor

        Keys.onShortcutOverride: function(event) {
            root.traceFocusNavigation("shortcut-override", event);
            event.accepted = false;
        }
        Keys.onPressed: function(event) {
            root.traceFocusNavigation("pressed", event);
            event.accepted = false;
        }
        onActiveFocusChanged: {
            if (root.focusKeyTraceEnabled && root.menuOpen)
                console.warn("FOCUS_KEY_TRACE // hospital // anchorFocus="
                             + keyboardFocusAnchor.activeFocus
                             + " windowActive=" + keyboardFocusAnchor.Window.active);
        }

        anchors.fill: parent
        focus: root.menuOpen && root.keyboardActive
        enabled: root.menuOpen
        z: -1000
    }

    // The seven actual Hospital Main Modes use AppControl's Tab/Shift+Tab
    // navigation family. Floors, Rooms and Beds retain their own selectors.
    readonly property var mainModeOrder: [
        "reception", "surgery", "attention", "archive",
        "reports", "rounds", "staff"
    ]
    readonly property bool menuShortcutFocusAvailable:keyboardFocusAnchor.Window.active
        && !MenuFocus.protectedFocus(root.activeFocusItem)
    readonly property bool mainModeKeysAvailable:
        root.menuOpen
        && root.keyboardActive
        && keyboardFocusAnchor.activeFocus
        && root.menuShortcutFocusAvailable
        && !root.intercomTyping
        && !root.receptionistTyping
        && !root.intercomMenuOpen
        && !root.phoneMenuOpen
        && (
            root.operationsSurface === ""
            || root.mainModeOrder.indexOf(root.operationsSurface) >= 0
        )

    function cycleHospitalMainMode(direction) {
        if (!mainModeKeysAvailable)
            return;

        // The Surgery tab corresponds to the empty operationsSurface.
        // Nested Room/Doctor/Chat surfaces are not top-level tabs: do not
        // steal Tab from their own input/focus handlers.
        const current = root.operationsSurface === ""
                        ? "surgery" : root.operationsSurface;
        const index = root.mainModeOrder.indexOf(current);
        if (index < 0)
            return;

        // This method is called directly by the existing Tab shortcuts.
        // Observe the actual navigation path; never replace their bindings.
        const tracing = root.focusKeyTraceEnabled;
        const started = tracing ? Date.now() : 0;
        if (tracing)
            console.warn("FOCUS_KEY_TRACE // hospital // tab-shortcut-activated"
                         + " tsMs=" + started
                         + " direction=" + direction
                         + " from=" + current
                         + " qtWindowActive=" + keyboardFocusAnchor.Window.active
                         + " anchorActive=" + keyboardFocusAnchor.activeFocus
                         + " keyboardActive=" + root.keyboardActive
                         + " keyboardLock=" + root.keyboardLock);

        const count = root.mainModeOrder.length;
        const step = Number(direction || 0) < 0 ? -1 : 1;
        const target = root.mainModeOrder[(index + step + count) % count];

        // Call each existing page opener so its cleanup, service refresh,
        // and receptionist-visit ownership remain exactly as for a click.
        if (target === "reception")
            root.openReception();
        else if (target === "surgery")
            root.showSurgery();
        else if (target === "attention")
            root.openAttention();
        else if (target === "archive")
            root.openArchive();
        else if (target === "reports")
            root.openReports();
        else if (target === "rounds")
            root.openRounds();
        else if (target === "staff")
            root.openStaff();
        if (tracing)
            console.warn("FOCUS_KEY_TRACE // hospital // tab-shortcut-completed"
                         + " tsMs=" + Date.now()
                         + " elapsedMs=" + (Date.now() - started)
                         + " to=" + (root.operationsSurface === ""
                                    ? "surgery" : root.operationsSurface));
    }

    Shortcut {
        sequence: "Tab"
        context: Qt.ApplicationShortcut
        enabled: root.mainModeKeysAvailable
        onActivated: root.cycleHospitalMainMode(1)
    }

    Shortcut {
        sequence: "Shift+Tab"
        context: Qt.ApplicationShortcut
        enabled: root.mainModeKeysAvailable
        onActivated: root.cycleHospitalMainMode(-1)
    }

    Shortcut {
        sequence: "Esc"
        context: Qt.ApplicationShortcut
        enabled: root.menuOpen && root.keyboardActive && keyboardFocusAnchor.Window.active
        onActivated: {
            if (root.intercomMenuOpen) {
                root.intercomMenuOpen = false;
                root.intercomTyping = false;
                keyboardFocusAnchor.forceActiveFocus();
                return;
            }

            if (root.phoneMenuOpen) {
                root.phoneMenuOpen = false;
                return;
            }

            if (root.operationsOpen) {
                root.closeOperationsSurface();
                return;
            }

            root.close();
        }
    }

    Shortcut {
        sequence: "Up"
        context: Qt.ApplicationShortcut
        enabled: root.menuOpen && root.keyboardActive && root.menuShortcutFocusAvailable && !root.intercomTyping && !root.receptionistTyping
        onActivated: root.moveRoomControl(0, -1)
    }

    Shortcut {
        sequence: "Down"
        context: Qt.ApplicationShortcut
        enabled: root.menuOpen && root.keyboardActive && root.menuShortcutFocusAvailable && !root.intercomTyping && !root.receptionistTyping
        onActivated: root.moveRoomControl(0, 1)
    }

    Shortcut {
        sequence: "Left"
        context: Qt.ApplicationShortcut
        enabled: root.menuOpen && root.keyboardActive && root.menuShortcutFocusAvailable && !root.intercomTyping && !root.receptionistTyping
        onActivated: root.moveRoomControl(-1, 0)
    }

    Shortcut {
        sequence: "Right"
        context: Qt.ApplicationShortcut
        enabled: root.menuOpen && root.keyboardActive && root.menuShortcutFocusAvailable && !root.intercomTyping && !root.receptionistTyping
        onActivated: root.moveRoomControl(1, 0)
    }

    Shortcut {
        sequence: "Return"
        context: Qt.ApplicationShortcut
        enabled: root.menuOpen && root.keyboardActive && root.menuShortcutFocusAvailable && !root.intercomTyping && !root.receptionistTyping
        onActivated: root.handleRoomEnter()
    }

    Shortcut {
        sequence: "Enter"
        context: Qt.ApplicationShortcut
        enabled: root.menuOpen && root.keyboardActive && root.menuShortcutFocusAvailable && !root.intercomTyping && !root.receptionistTyping
        onActivated: root.handleRoomEnter()
    }

    Shortcut {
        sequence: "Shift+Left"
        context: Qt.ApplicationShortcut
        enabled: root.menuOpen && root.keyboardActive && root.menuShortcutFocusAvailable && !root.intercomTyping && !root.receptionistTyping
        onActivated: root.cycleBed(-1)
    }

    Shortcut {
        sequence: "Shift+Right"
        context: Qt.ApplicationShortcut
        enabled: root.menuOpen && root.keyboardActive && root.menuShortcutFocusAvailable && !root.intercomTyping && !root.receptionistTyping
        onActivated: root.cycleBed(1)
    }

    Shortcut {
        sequence: "Shift+S"
        context: Qt.ApplicationShortcut
        enabled: root.menuOpen && root.keyboardActive && root.menuShortcutFocusAvailable && !root.intercomTyping && !root.receptionistTyping
        onActivated: root.invokeRoomShortcut("STATUS")
    }

    Shortcut {
        sequence: "Shift+D"
        context: Qt.ApplicationShortcut
        enabled: root.menuOpen && root.keyboardActive && root.menuShortcutFocusAvailable && !root.intercomTyping && !root.receptionistTyping
        onActivated: root.invokeRoomShortcut("DIFF")
    }

    Shortcut {
        sequence: "Shift+F"
        context: Qt.ApplicationShortcut
        enabled: root.menuOpen && root.keyboardActive && root.menuShortcutFocusAvailable && !root.intercomTyping && !root.receptionistTyping
        onActivated: root.invokeRoomShortcut("LOG")
    }

    Shortcut {
        sequence: "Shift+R"
        context: Qt.ApplicationShortcut
        enabled: root.menuOpen && root.keyboardActive && root.menuShortcutFocusAvailable && !root.intercomTyping && !root.receptionistTyping
        onActivated: root.invokeRoomShortcut("REFRESH")
    }

    Shortcut {
        sequence: "Shift+G"
        context: Qt.ApplicationShortcut
        enabled: root.menuOpen && root.keyboardActive && root.menuShortcutFocusAvailable && !root.intercomTyping && !root.receptionistTyping
        onActivated: root.invokeRoomShortcut("LAZYGIT")
    }

    Shortcut {
        sequence: "Shift+P"
        context: Qt.ApplicationShortcut
        enabled: root.menuOpen && root.keyboardActive && root.menuShortcutFocusAvailable && !root.intercomTyping && !root.receptionistTyping
        onActivated: root.invokeRoomShortcut("PREPARE")
    }

    Shortcut {
        sequence: "Shift+M"
        context: Qt.ApplicationShortcut
        enabled: root.menuOpen && root.keyboardActive && root.menuShortcutFocusAvailable && !root.intercomTyping && !root.receptionistTyping
        onActivated: root.invokeRoomShortcut("REHEARSE")
    }

    Shortcut {
        sequence: "Shift+A"
        context: Qt.ApplicationShortcut
        enabled: root.menuOpen && root.keyboardActive && root.menuShortcutFocusAvailable && !root.intercomTyping && !root.receptionistTyping
        onActivated: root.invokeRoomShortcut("ARM")
    }

    Shortcut {
        sequence: "Shift+I"
        context: Qt.ApplicationShortcut
        enabled: root.menuOpen && root.keyboardActive && root.menuShortcutFocusAvailable && !root.intercomTyping && !root.receptionistTyping
        onActivated: root.invokeRoomShortcut("INTEGRATE")
    }

    Shortcut {
        sequence: "Shift+B"
        context: Qt.ApplicationShortcut
        enabled: root.menuOpen && root.keyboardActive && root.menuShortcutFocusAvailable && !root.intercomTyping && !root.receptionistTyping
        onActivated: root.invokeMoveBed()
    }

    function closeOperationsSurface() {
        receptionistService.endVisit();
        root.operationsSurface = "";
    }

    function showSurgery() {
        root.closeOperationsSurface();
    }

    function syncReceptionistActivity() {
        receptionistService.syncRounds(roundsService.rooms);
        receptionistService.syncStaff(
            specialistRegistryService.specialists
        );
        receptionistService.syncReports(
            certificationCoordinator.historyService.events
        );
    }

    // Shared header refresh is observation only. The currently visible
    // Hospital pane selects its own existing reader; none of these routes
    // performs a Room operation, certification, merge, or process restart.
    function refreshHospitalView() {
        if (!root.menuOpen || root.operationsSurface === "archive")
            return false;
        if (root.operationsSurface === "attention")
            return root.refreshGithubAttention();
        if (root.operationsSurface === "reports")
            return roomReportCatalogService.refresh();
        if (root.operationsSurface === "rounds")
            return roundsService.refresh();
        if (root.operationsSurface === "staff")
            return specialistRegistryService.refreshPresence();
        if (root.operationsSurface === "reception") {
            // Unlike a passive reopen, an explicit header click requests
            // fresh local reads before rebuilding the receptionist summary.
            if (!roundsService.running)
                roundsService.refresh();
            if (specialistRegistryService.loaded
                    && !specialistRegistryService.probing)
                specialistRegistryService.refreshPresence();
            root.refreshReceptionData();
            return true;
        }
        // SURGERY displays the locally discovered Floor/Patient sources.
        if (!patientService.refreshing)
            patientService.refresh();
        floorService.discover();
        return true;
    }

    function refreshReceptionData() {
        root.syncReceptionistActivity();

        if (!roundsService.running && !roundsService.available)
            roundsService.refresh();

        if (specialistRegistryService.loaded
                && !specialistRegistryService.probing
                && !specialistRegistryService.lastRefreshedAt)
            specialistRegistryService.refreshPresence();
    }

    function openReception() {
        root.leaveRoomControls();
        root.leaveBedControls();
        root.phoneMenuOpen = false;
        root.intercomMenuOpen = false;
        root.intercomTyping = false;
        root.operationsSurface = "reception";
        root.refreshReceptionData();
        receptionistService.beginVisit();
    }

    function handleReceptionRoute(route) {
        const target = String(route || "").toLowerCase();

        if (target === "surgery") {
            root.showSurgery();
            return;
        }

        if (target === "archive") {
            root.openArchive();
            return;
        }

        if (target === "reports") {
            root.openReports();
            return;
        }

        if (target === "attention") {
            root.openAttention();
            return;
        }

        if (target === "merge_queue") {
            const repo = String(githubService.repoSlug || "").trim();

            if (/^[^/\s]+\/[^/\s]+$/.test(repo))
                root.openAttentionQueue(repo, "");
            else
                root.openAttention();

            return;
        }

        if (target === "rounds") {
            root.openRounds();
            return;
        }

        if (target === "staff") {
            root.openStaff();
            return;
        }

        if (target === "phone") {
            if (!root.phoneMenuOpen)
                root.togglePhoneMenu();
            return;
        }

        if (target === "intercom") {
            if (!root.intercomMenuOpen)
                root.toggleIntercomMenu();
        }
    }

    function specialistMentionedIn(textValue) {
        const query =
            String(textValue || "").trim().toLowerCase();
        const rows =
            specialistRegistryService
            && Array.isArray(
                specialistRegistryService.specialists
            )
            ? specialistRegistryService.specialists
            : [];

        if (!query)
            return null;

        for (let i = 0; i < rows.length; ++i) {
            const row = rows[i] || {};
            const id =
                String(row.id || "").trim().toLowerCase();
            const name =
                String(row.name || "").trim().toLowerCase();

            if ((id && query.indexOf(id) >= 0)
                    || (name && query.indexOf(name) >= 0))
                return row;
        }

        return null;
    }

    function syncHospitalContextFromReception(questionValue) {
        const item = receptionistService.contextItem;
        const target =
            String(
                receptionistService.contextTarget
                || ""
            ).trim();

        if (item) {
            hospitalContextService.captureActivity(
                item,
                questionValue
            );
            return true;
        }

        if (target) {
            hospitalContextService.captureTeam(target);
            hospitalContextService.setOperatorQuestion(
                questionValue
            );
            return true;
        }

        if (hospitalContextService.active) {
            hospitalContextService.setOperatorQuestion(
                questionValue
            );
            return true;
        }

        if (root.selectedRoomTeam) {
            hospitalContextService.captureTeam(
                root.selectedRoomTeam
            );
            hospitalContextService.setOperatorQuestion(
                questionValue
            );
            return true;
        }

        return false;
    }

    function executeReceptionSpecialistHandoff(
            modeValue,
            specialistValue,
            operatorTextValue) {
        const mode =
            String(modeValue || "").trim().toLowerCase();
        const operatorText =
            String(operatorTextValue || "").trim();
        const specialist = specialistValue || null;

        if (!specialist) {
            receptionistService.append(
                "RECEPTION",
                "HANDOFF // SPECIALIST NOT FOUND IN LIVE REGISTRY"
            );
            return false;
        }

        if (!root.syncHospitalContextFromReception(
                operatorText)) {
            receptionistService.append(
                "RECEPTION",
                "HANDOFF // NO LIVE ROOM, REPORT, EVENT, OR STAFF CONTEXT"
            );
            return false;
        }

        const body =
            hospitalContextService.handoffBody(
                operatorText
            );
        const specialistName =
            String(
                specialist.name
                || specialist.id
                || "SPECIALIST"
            );

        if (mode === "phone") {
            if (!phoneService.callSpecialist(
                    specialist,
                    floorService.bedPath,
                    body)) {
                receptionistService.append(
                    "RECEPTION",
                    phoneService.lastError
                    || "HANDOFF // PHONE FAILED"
                );
                return false;
            }

            receptionistService.append(
                "RECEPTION",
                "HANDOFF // PHONE // "
                + specialistName
                + " // CONTEXT ATTACHED"
            );
            return true;
        }

        if (mode !== "intercom") {
            receptionistService.append(
                "RECEPTION",
                "HANDOFF // REFUSED UNKNOWN MODE"
            );
            return false;
        }

        const channelType =
            hospitalContextService.team
            ? "ROOM"
            : "HOSPITAL";
        const channelLabel =
            hospitalContextService.team
            || "HOSPITAL WIDE";

        if (!intercomService.sendMessage(
                specialist,
                channelType,
                channelLabel,
                body,
                floorService.bedPath)) {
            receptionistService.append(
                "RECEPTION",
                intercomService.lastError
                || "HANDOFF // INTERCOM FAILED"
            );
            return false;
        }

        receptionistService.append(
            "RECEPTION",
            "HANDOFF // INTERCOM // "
            + specialistName
            + " // "
            + hospitalContextService.label
        );
        return true;
    }

    function requestReceptionSpecialistHandoff(
            modeValue,
            operatorTextValue) {
        const operatorText =
            String(operatorTextValue || "").trim();
        const specialist =
            root.specialistMentionedIn(operatorText);

        if (!specialist) {
            receptionistService.append(
                "RECEPTION",
                "HANDOFF // NAME A SPECIALIST FROM THE LIVE STAFF REGISTRY"
            );
            return false;
        }

        return root.executeReceptionSpecialistHandoff(
            modeValue,
            specialist,
            operatorText
        );
    }

    function openReceptionReportEvent(itemValue) {
        const item = itemValue || {};
        const context = item.context || {};
        const identity = {
            team: String(context.team || ""),
            eventType: String(context.eventType || ""),
            state: String(context.state || ""),
            recordedAt: String(
                context.recordedAt
                || item.recordedAt
                || ""
            )
        };

        root.openReports(identity.team);

        Qt.callLater(function() {
            if (reportsView.selectEventIdentity(identity))
                return;

            receptionistService.append(
                "RECEPTION",
                "REPORT // "
                + (
                    identity.team
                    ? identity.team + " // "
                    : ""
                  )
                + "EXACT EVENT NOT FOUND IN RETAINED REPORTS"
            );
        });
    }

    function receptionRoundsIdentity(itemValue) {
        const item = itemValue || {};
        const context = item.context || {};
        const room = context.room || {};

        return {
            team: String(
                context.team
                || room.team
                || room.branch
                || ""
            ),
            repository: String(room.repository || ""),
            floorIndex:
                Number.isFinite(Number(room.floorIndex))
                ? Number(room.floorIndex)
                : -1
        };
    }

    function finishPendingReceptionRoundsSelection(reportMissing) {
        const identity =
            root.pendingReceptionRoundsSelection;

        if (!identity)
            return false;

        if (roundsView.selectRoomIdentity(identity)) {
            root.pendingReceptionRoundsSelection = null;
            return true;
        }

        if (!reportMissing)
            return false;

        root.pendingReceptionRoundsSelection = null;
        receptionistService.append(
            "RECEPTION",
            "ROUNDS // "
            + String(identity.team || "ROOM")
            + " // NOT FOUND IN LIVE ROUNDS"
        );
        return false;
    }

    function openReceptionRoundsEvent(itemValue) {
        const identity =
            root.receptionRoundsIdentity(itemValue);

        root.pendingReceptionRoundsSelection = identity;
        root.openRounds();

        Qt.callLater(function() {
            if (root.finishPendingReceptionRoundsSelection(false))
                return;

            // openRounds() starts a refresh whenever the lane is free.
            // If no refresh is running, there will be no later callback.
            if (!roundsService.running)
                root.finishPendingReceptionRoundsSelection(true);
        });
    }

    function activateReceptionActivity(item) {
        const row = item || {};

        hospitalContextService.captureActivity(
            row,
            ""
        );

        const kind =
            String(row.kind || "").toLowerCase();
        const source =
            String(row.source || "").toLowerCase();
        const context = row.context || {};
        const specialistId =
            String(context.specialistId || "").trim();

        if (source === "reports") {
            root.openReceptionReportEvent(row);
            return;
        }

        if (source === "rounds") {
            root.openReceptionRoundsEvent(row);
            return;
        }

        if (kind === "room") {
            root.openRoomFromRounds(context.room || {});
            return;
        }

        if (kind === "staff") {
            root.openStaff();

            if (specialistId) {
                Qt.callLater(function() {
                    if (specialistsView.selectSpecialistById(
                            specialistId))
                        return;

                    receptionistService.append(
                        "RECEPTION",
                        "STAFF // "
                        + specialistId
                        + " // NOT FOUND IN LIVE REGISTRY"
                    );
                });
            }
            return;
        }

        if (source === "phone") {
            if (!root.phoneMenuOpen)
                root.togglePhoneMenu();

            if (specialistId
                    && !phoneDropdown.focusSpecialistId(
                        specialistId))
                receptionistService.append(
                    "RECEPTION",
                    "PHONE // "
                    + specialistId
                    + " // NOT FOUND IN LIVE REGISTRY"
                );
            return;
        }

        if (source === "intercom") {
            if (!root.intercomMenuOpen)
                root.toggleIntercomMenu();

            const focused =
                intercomDropdown.focusActivityContext(
                    specialistId,
                    context.channelType,
                    context.channelLabel
                );

            if (specialistId && !focused)
                receptionistService.append(
                    "RECEPTION",
                    "INTERCOM // "
                    + specialistId
                    + " // NOT FOUND IN LIVE REGISTRY"
                );
            return;
        }

        if (row.route)
            root.handleReceptionRoute(row.route);
    }

    function roundsRoomForTeam(teamValue) {
        const wanted =
            String(teamValue || "").trim().toUpperCase();
        const rooms =
            Array.isArray(roundsService.rooms)
            ? roundsService.rooms
            : [];

        if (!wanted)
            return null;

        for (let i = 0; i < rooms.length; ++i) {
            const room = rooms[i] || {};
            const candidate =
                String(room.team || room.branch || "")
                    .trim()
                    .toUpperCase();

            if (candidate === wanted)
                return room;
        }

        return null;
    }

    function finishPendingReceptionTeam() {
        const team =
            String(root.pendingReceptionTeam || "")
                .trim()
                .toUpperCase();

        if (!team)
            return false;

        const room = root.roundsRoomForTeam(team);

        root.pendingReceptionTeam = "";

        if (!room) {
            receptionistService.append(
                "RECEPTION",
                "ROOM // "
                + team
                + " // NOT FOUND IN LIVE ROUNDS"
            );
            return false;
        }

        root.openRoomFromRounds(room);
        return true;
    }

    function requestReceptionTeamNavigation(teamValue) {
        const team =
            String(teamValue || "").trim().toUpperCase();

        if (!team)
            return false;

        const room = root.roundsRoomForTeam(team);

        if (room) {
            root.pendingReceptionTeam = "";
            root.openRoomFromRounds(room);
            return true;
        }

        root.pendingReceptionTeam = team;

        if (roundsService.running)
            return true;

        const started = roundsService.refresh();

        if (!started) {
            root.pendingReceptionTeam = "";
            receptionistService.append(
                "RECEPTION",
                "ROOM // "
                + team
                + " // LIVE ROUNDS UNAVAILABLE"
            );
            return false;
        }

        return true;
    }

    function togglePhoneMenu() {
        root.phoneMenuOpen = !root.phoneMenuOpen;

        if (root.phoneMenuOpen) {
            root.intercomMenuOpen = false;
            root.intercomTyping = false;
        }

        if (root.phoneMenuOpen
                && specialistRegistryService.loaded
                && !specialistRegistryService.probing)
            specialistRegistryService.refreshPresence();
    }

    function toggleIntercomMenu() {
        root.intercomMenuOpen = !root.intercomMenuOpen;

        if (root.intercomMenuOpen)
            root.phoneMenuOpen = false;
        else
            root.intercomTyping = false;

        if (root.intercomMenuOpen
                && specialistRegistryService.loaded
                && !specialistRegistryService.probing)
            specialistRegistryService.refreshPresence();
    }

    function openArchive() {
        receptionistService.endVisit();
        root.leaveRoomControls();
        root.leaveBedControls();
        root.operationsSurface = "archive";
    }

    function openReports(teamValue) {
        receptionistService.endVisit();
        root.leaveRoomControls();
        root.leaveBedControls();

        const requestedTeam = String(teamValue || "");

        // This is the Hospital-wide view: start with ALL ROOMS unless a
        // caller explicitly requested a particular team.
        reportsView.teamFilter = requestedTeam;
        reportsView.stateFilter = "";
        root.operationsSurface = "reports";
        roomReportCatalogService.refresh();
    }

    function openRounds() {
        receptionistService.endVisit();
        root.leaveRoomControls();
        root.leaveBedControls();
        root.operationsSurface = "rounds";

        if (!roundsService.running)
            roundsService.refresh();
    }

    function openStaff() {
        receptionistService.endVisit();
        root.leaveRoomControls();
        root.leaveBedControls();
        root.operationsSurface = "staff";

        if (specialistRegistryService.loaded
                && !specialistRegistryService.probing)
            specialistRegistryService.refreshPresence();
    }

    function attentionRepositories() {
        const rows = attentionCatalogGitService.repoModel;
        const seen = {};
        const out = [];

        for (let i = 0; i < rows.count; ++i) {
            const slug = String(rows.get(i).remoteSlug || "").trim();

            if (!slug || seen[slug.toLowerCase()])
                continue;

            seen[slug.toLowerCase()] = true;
            out.push(slug);
        }

        return out;
    }

    function refreshGithubAttention() {
        responsibilityService.refreshDurableGraph();

        if (githubAttentionProvider.busy)
            return false;

        if (attentionCatalogGitService.discoveringRepos)
            return false;

        if (attentionCatalogGitService.repoCount <= 0) {
            attentionCatalogGitService.discoverRepos();
            return true;
        }

        const repositories = root.attentionRepositories();

        githubAttentionProvider.setRepositories(repositories);
        return githubAttentionProvider.refresh(repositories);
    }

    function openAttention() {
        receptionistService.endVisit();
        root.leaveRoomControls();
        root.leaveBedControls();
        root.phoneMenuOpen = false;
        root.intercomMenuOpen = false;
        root.attentionSubview = "triage";
        root.attentionQueueRepository = "";
        root.attentionQueueBranch = "";
        root.operationsSurface = "attention";
        root.refreshGithubAttention();
    }

    function openAttentionQueue(repository, branch) {
        const repo = String(repository || "").trim();
        const base = String(branch || "").trim();

        if (!/^[^/\s]+\/[^/\s]+$/.test(repo))
            return false;

        root.attentionQueueRepository = repo;
        root.attentionQueueBranch = base;
        root.attentionSubview = "queue";
        root.operationsSurface = "attention";
        responsibilityService.refreshDurableGraph();

        if (!hospitalMergeQueueProvider.busy)
            hospitalMergeQueueProvider.refresh(repo, base);

        return true;
    }

    function closeAttentionQueue() {
        root.attentionSubview = "triage";
        root.refreshGithubAttention();
    }

    function resolvePendingRoundsRoom() {
        const team = String(root.pendingRoundsRoomTeam || "");

        if (!team)
            return false;

        if (root.pendingRoundsFloorIndex >= 0
                && root.pendingRoundsFloorIndex
                   !== floorService.selectedFloorIndex)
            return false;

        const index = root.roomIndexOfTeam(team);

        if (index < 0)
            return false;

        root.selectRoomIndex(index);
        root.pendingRoundsRoomTeam = "";
        root.pendingRoundsFloorIndex = -1;
        root.scheduleRoomEntryAudit(team);

        if (String(root.pendingPhoneAttachTeam || "") === team) {
            root.pendingPhoneAttachTeam = "";
            Qt.callLater(root.openRoomChat);
        }

        return true;
    }

    function openRoomFromRounds(room) {
        const row = room || {};
        const team = String(row.team || "");
        const floorIndex = Number(row.floorIndex);

        if (!team)
            return;

        hospitalContextService.captureRoom(row);
        root.closeOperationsSurface();
        root.pendingRoundsRoomTeam = team;
        root.pendingRoundsFloorIndex =
            Number.isFinite(floorIndex) ? floorIndex : -1;

        if (root.pendingRoundsFloorIndex >= 0
                && root.pendingRoundsFloorIndex
                   !== floorService.selectedFloorIndex) {
            if (root.floorSwitchEnabled)
                root.selectFloor(root.pendingRoundsFloorIndex);
            return;
        }

        if (!root.resolvePendingRoundsRoom()
                && !auditService.running)
            auditService.runAudit(false);
    }

    function open() {
        root.keyboardOwnershipRequested();
        root.operationsSurface = "reception";
        root.menuOpen = true;
        root.refreshReceptionData();
        receptionistService.beginVisit();
    }

    function close() {
        receptionistService.endVisit();
        root.phoneMenuOpen = false;
        root.intercomMenuOpen = false;
        root.intercomTyping = false;
        root.receptionistTyping = false;
        root.pendingReceptionRoundsSelection = null;
        root.operationsSurface = "";
        root.menuOpen = false;
    }

    function toggle() {
        if (root.menuOpen)
            root.close();
        else
            root.open();
    }

    function requestOpenAudit() {
        openAuditPending = true;
        maybeRunOpenAudit();
    }

    function maybeRunOpenAudit() {
        if (!openAuditPending
                || !menuOpen
                || floorService.discovering
                || auditService.running)
            return;

        const key = String(floorService.floorId || "");
        const repo = String(auditService.repository || "");

        if (!key || !repo)
            return;

        const stamps = lastOpenAuditByFloor;
        const last = Number(stamps[key] || 0);
        const now = Date.now();

        // A timestamp is not a usable cache. Floor changes clear audit data;
        // a failed/stalled scan must not suppress the next available scan.
        if (SurgeryStartupPolicy.canReuseAudit(
                last, now, openAuditStaleInterval,
                auditService.available, auditService.lastError,
                auditService.snapshotFloorKey === key
                    && auditService.snapshotRepository === repo)) {
            openAuditPending = false;
            return;
        }

        stamps[key] = now;
        lastOpenAuditByFloor = stamps;
        openAuditPending = false;

        // First open after a Quickshell restart, or an open after the stale
        // window, gets one shared freshness pass. Audit and GitHub use the
        // same per-Floor timestamp, so they run together or not at all.
        auditService.runAudit(false);
        githubService.refresh();
    }

    onOperationsSurfaceChanged: {
        // The slider is just a pointer-mode experiment, not a Floor-data gate.
        if (root.operationsOpen)
            root.floorIndexPilotEnabled = false;
        if (root.operationsSurface !== "reception"
                && speechInputService.busy)
            speechInputService.cancel();

        // Show the workforce right when Surgery becomes visible. Do not wait
        // for the slower Git audit, and never dispatch or attach sessions.
        if (root.operationsSurface === "" && root.workforceRosterVisible) {
            Qt.callLater(function() {
                if (!root.menuOpen || root.operationsSurface !== ""
                        || !root.workforceRosterVisible)
                    return;
                if (!responsibilityService.graphLoading)
                    responsibilityService.refreshDurableGraph();
                if (!doctorService.refreshing)
                    doctorService.refresh();
            });
        }
    }

    onMenuOpenChanged: {
        if (root.menuOpen && root.keyboardActive)
            hospitalOpenFocusRetry.restart();
        else if (!root.menuOpen)
            hospitalOpenFocusRetry.stop();
        if (!root.menuOpen) {
            root.floorIndexPilotEnabled = false;
            // The next opening should start from the useful registered roster,
            // not from an old Git branch-only inspection mode.
            root.workforceRosterVisible = true;
            root.workforceManagerExpanded = false;
            if (speechInputService.busy)
                speechInputService.cancel();

            if (intercomSpeechInputService.busy)
                intercomSpeechInputService.cancel();
            if (workforceSpeechInputService.busy)
                workforceSpeechInputService.cancel();

            root.leaveRoomControls();
            root.leaveBedControls();
            return;
        }

        Qt.callLater(function() {
            if (!root.menuOpen || !root.keyboardActive)
                return;

            keyboardFocusAnchor.forceActiveFocus();
        });

        root.ensureFirstRoomSelected();

        // Discover on first open or after the lightweight reuse window.
        // A known Floor stays visible instantly across rapid menu toggles.
        // Explicit LOCAL REFRESH is never throttled by this startup policy.
        if (!SurgeryStartupPolicy.canReuseFloor(
                root.lastFloorDiscoveryAt, Date.now(),
                root.floorDiscoveryReuseInterval, floorService.floorCount))
            floorService.discover();

        // Never launch a pre-discovery audit against an outdated Floor.
        root.requestOpenAudit();
    }

    onKeyboardActiveChanged: {
        if (!root.menuOpen || !root.keyboardActive) {
            hospitalOpenFocusRetry.stop();
            return;
        }
        hospitalOpenFocusRetry.restart();

        Qt.callLater(function() {
            if (!root.menuOpen || !root.keyboardActive)
                return;

            keyboardFocusAnchor.forceActiveFocus();
        });
    }

    Component.onCompleted: {
        certificationCoordinator.bindRoom(roomService);
    }

    Timer {
        id: openAuditKick
        interval: 75
        repeat: false
        onTriggered: root.maybeRunOpenAudit()
    }

    HospitalFloorService {
        id: floorService
        preferredFloorQuery: "taskbars-post-apollo"

        onFloorChanged: {
            root.selectedCommitSha = "";
            root.selectedRoomTeam = "";
            roomService.clearResult();
            certificationCoordinator.bindRoom(roomService);
            auditService.resetResult();

            if (root.menuOpen) {
                root.openAuditPending = true;
                openAuditKick.restart();
            }
        }

        onFloorsChanged: {
            root.lastFloorDiscoveryAt = Date.now();
            if (root.menuOpen)
                openAuditKick.restart();
        }

        onBedChanged: {
            root.selectedCommitSha = "";
            roomService.clearResult();
            certificationCoordinator.bindRoom(roomService);
            patientService.refresh();
        }
    }

    HospitalRoundsService {
        id: roundsService
        floorService: floorService
    }

    HospitalSpecialistRegistryService {
        id: specialistRegistryService
    }

    HospitalResponsibilityService {
        id: responsibilityService
        roundsService: roundsService
        registryService: specialistRegistryService
        assignmentService: assignmentService
        currentRoomId: root.selectedRoomTeam

        onGraphRefreshed: {
            if (root.rosterIdentityRefreshPending) {
                root.rosterIdentityRefreshPending = false;
                Qt.callLater(function() {
                    responsibilityService.refreshDurableGraph();
                });
            }
        }
    }

    HospitalRoomNameService {
        id: roomNameService
        onNameSaved: {
            root.rosterIdentityMessage = "ROOM NAME // SAVED";
            root.refreshRosterAfterIdentitySave();
        }
    }

    HospitalDoctorService {
        id: doctorService

        onDoctorsRefreshed: {
            root.syncRoomAISelection();
            if (root.rosterDoctorRefreshPending) {
                root.rosterDoctorRefreshPending = false;
                Qt.callLater(function() { doctorService.refresh(); });
            }
        }
    }

    HospitalDoctorNameService {
        id: doctorNameService
        onNameSaved: {
            root.rosterIdentityMessage = "WORKER NAME // SAVED";
            if (!doctorService.refresh())
                root.rosterDoctorRefreshPending = true;
        }
    }

    HospitalProviderService {
        id: providerService

        onProvidersRefreshed: root.syncRoomAISelection()
    }

    HospitalDoctorRuntimeService {
        id: doctorRuntimeService

        sessionId: roomChatView.activeSessionId

        onQuickCompleted: function(command, result) {
            roomChatView.refresh();
            roomCheckpointService.refresh();
            roomReportService.refresh();

            if (String(command || "") === "SUGGEST")
                chartService.refreshSuggestions();
        }

        onReportFeedbackCompleted: function(reportId, result) {
            roomChatView.refresh();
            roomReportService.refresh();
        }

        onTurnCancelled: function(result) {
            roomChatView.refresh();
        }
    }

    HospitalRoomCheckpointService {
        id: roomCheckpointService

        roomId: root.selectedRoomTeam
    }

    HospitalRoomReportService {
        id: roomReportService

        roomId: root.selectedRoomTeam
    }

    // Passive newly-listed reports; initial per-Room read is silent and
    // never claims operator acceptance of any report's contents.
    HospitalReportArrivalNotificationProducer {
        reportService: roomReportService
        roomId: root.selectedRoomTeam
        repository: roomService.repository
    }

    HospitalRoomReportCatalogService {
        id: roomReportCatalogService
    }

    HospitalChartService {
        id: chartService

        patientId: floorService.floorId
        roomId: root.selectedRoomTeam
        sourceSessionId: roomChatView.activeSessionId
    }

    HospitalAssignmentService {
        id: assignmentService

        roomId: root.selectedRoomTeam
    }

    HospitalPersistentDispatchService {
        id: persistentDispatchService
    }

    HospitalPhoneService {
        id: phoneService
        registryService: specialistRegistryService
        responsibilityService: responsibilityService
    }

    HospitalIntercomService {
        id: intercomService
        registryService: specialistRegistryService
        responsibilityService: responsibilityService
        dispatchService: persistentDispatchService
    }

    HospitalReceptionistService {
        id: receptionistService
        aiInterpretationEnabled: interpretationService.enabled
    }

    // U5d // Only Reception owns the pin/archive FileView. This snapshot is
    // derived from hydrated local records without exporting activity keys,
    // names, titles, reports, bodies, private context or navigation routes.
    // Its ref is an ephemeral metadata identity, NOT a Hospital action token.
    readonly property var receptionPinnedReadOnlySnapshot: {
        const hydrated=receptionistService.activityHydrated;
        const pinned=receptionistService.pinnedKeys;
        const archive=receptionistService.activityEvents;
        if (!hydrated) return ({state:"loading",pins:[]});
        if (!Array.isArray(pinned) || !Array.isArray(archive)
                || pinned.length>receptionistService.maxPinnedEvents)
            return ({state:"invalid",pins:[]});
        const byKey=Object.create(null);
        for (const activity of archive) {
            if (activity && typeof activity.key==="string" && activity.key)
                byKey[activity.key]=activity;
        }
        const used=Object.create(null),out=[];
        const sources=["rounds","staff","reports","phone","intercom"];
        const kinds=["room","staff","report","phone","intercom"];
        for (const privateKey of pinned) {
            if (typeof privateKey!=="string" || !privateKey
                    || !Object.prototype.hasOwnProperty.call(byKey,privateKey))
                return ({state:"invalid",pins:[]});
            const event=byKey[privateKey];
            const rawSource=String(event.source || "").toLowerCase();
            const rawKind=String(event.kind || "").toLowerCase();
            const source=sources.indexOf(rawSource)>=0?rawSource:"activity";
            const kind=kinds.indexOf(rawKind)>=0?rawKind:"activity";
            const value=event.recordedAt;
            const at=typeof value==="string"
                && /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{3}Z$/.test(value)
                && !Number.isNaN(Date.parse(value)) ? value : "";
            const base=source+"|"+kind+"|"+(at || "undated");
            const serial=(used[base] || 0)+1;
            used[base]=serial;
            out.push({
                ref:"pinned|"+base+"|"+serial,
                source:source,kind:kind,recordedAt:at
            });
        }
        // 'hydrated' deliberately does not assert that the existing FileView
        // read succeeded: its current onLoadFailed also hydrates empty arrays.
        return ({state:"hydrated",pins:out});
    }

    HospitalContextService {
        id: hospitalContextService
    }

    HospitalInterpretationService {
        id: interpretationService
        registryService: specialistRegistryService
        contextService: hospitalContextService
    }

    HospitalSpeechInputService {
        id: speechInputService
        liveStreaming: true
        liveEngine: workforceSpeechInputService
        otherVoiceBusy: intercomSpeechInputService.busy
            || workforceSpeechInputService.busy

        onVoiceError: function(message) {
            receptionistService.append(
                "RECEPTION",
                String(message || "VOICE INPUT ERROR")
            );
        }
    }

    HospitalSpeechInputService {
        id: intercomSpeechInputService
        liveStreaming: true
        liveEngine: workforceSpeechInputService
        otherVoiceBusy: speechInputService.busy
            || workforceSpeechInputService.busy
        audioFileName: "hospital-intercom-voice.wav"
    }

    // Reception, Intercom and Manage all use the SAME owner/process, instead
    // of independent nested workers competing for CPU, PipeWire and Whisper.
    // Front-desk wrappers retain their own UI/submit state; no parallel mics.
    HospitalLiveDictationService {
        id: workforceSpeechInputService
        cherryMicrophoneEnabled: root.cherryMicrophoneEnabled
        // Operator observed no host crash with the one-chunk trial, but it
        // auto-closed capture before the first partial could appear.
        // Continue recording across guarded sequential Whisper chunks; the
        // pilot remains limited to 6 model jobs and 25s of recorded PCM.
        // Keep the standalone service fail-closed by default.
        safetyHold: false
        pilotOneChunk: false
        pilotLiveChunks: 6
        // Prefer one CPU-only private Unix-socket model per recording.
        // If whisper-server is absent, retain prior guarded CLI inference.
        preferPersistentModel: true
        // Natural phrase pauses may flush one guarded chunk early while
        // continuous speech retains the previous two-second cadence.
        speechPauseMs: 450
        chunkSeconds: 2
        firstChunkMs: 1400
        maxPackets: 48
    }

    HospitalRemoteWatcher {
        id: remoteWatcher
        repoPath: floorService.bedPath
        floorKey: floorService.floorId
        active:
            root.menuOpen
            && floorService.bedPath.length > 0
            && !floorService.moveRunning
            && !floorService.liveMoveArmed
            && !roomService.integrating
            && !roomService.postOpRunning

        onRemoteSnapshotReady: function(changed) {
            // Remote refs changed (or this is the first baseline for the
            // Quickshell session). Refresh local topology only after fetch.
            root.remoteRefreshPending = true;
            patientService.refresh();
        }

        onRemoteCheckCompleted: function(refsChanged) {
            // Every later freshness check also performs a quiet PX audit.
            // If the visible first-open audit is still running, runAudit()
            // simply refuses the duplicate request.
            auditService.runAudit(true);
        }
    }

    GitService {
        id: hospitalEvidenceGitService
        repoPath: patientService.repoRoot
        repoLabel: "HOSPITAL PATIENT"
    }

    GitService {
        id: attentionCatalogGitService
        // Attention owns discovery on entry; no speculative remote scan at boot.
        discoverOnStartup: false
        preferredRepoQuery: "taskbars-post-apollo"
    }

    GitHubAttentionProvider {
        id: githubAttentionProvider
    }

    GitHubMergeQueueProvider {
        id: hospitalMergeQueueProvider
    }

    Connections {
        target: attentionCatalogGitService

        function onRepositoriesChanged() {
            if (root.operationsSurface === "attention")
                root.refreshGithubAttention();
        }
    }

    Timer {
        id: attentionRefreshTimer
        interval: 300000
        repeat: true
        running:
            root.menuOpen
            && root.operationsSurface === "attention"
            && root.attentionSubview === "triage"

        onTriggered: root.refreshGithubAttention()
    }

    Timer {
        id: attentionQueueRefreshTimer
        interval: 300000
        repeat: true
        running:
            root.menuOpen
            && root.operationsSurface === "attention"
            && root.attentionSubview === "queue"

        onTriggered: {
            if (!hospitalMergeQueueProvider.busy
                    && root.attentionQueueRepository) {
                hospitalMergeQueueProvider.refresh(
                    root.attentionQueueRepository,
                    root.attentionQueueBranch
                );
            }
        }
    }

    HospitalService {
        id: patientService
        repoPath: floorService.bedPath
    }

    GitHubService {
        id: githubService
        // Floor discovery already knows the remote identity before the async
        // patient refresh finishes. Using it here removes the first-open race
        // where the watcher could request an audit before repoSlug existed.
        originUrl: floorService.floorOrigin
    }

    HospitalAuditService {
        id: auditService
        repository: githubService.repoSlug
        floorKey: floorService.floorId
    }

    HospitalRoomService {
        id: roomService
        repository: githubService.repoSlug
        team: root.selectedRoomTeam
        localRepoPath: patientService.repoRoot
    }

    HospitalRoomPresenceService {
        id: roomPresenceService
        repoPath: floorService.bedPath
        branchName: root.selectedRoomBranch
    }

    GitEvidenceProvider {
        id: gitEvidenceProvider
        gitService: hospitalEvidenceGitService
        githubService: githubService
    }

    HospitalCertificationCoordinator {
        id: certificationCoordinator
        evidenceProvider: gitEvidenceProvider
    }

    Connections {
        target: receptionistService

        function onActivityHydratedChanged() {
            if (receptionistService.activityHydrated)
                root.syncReceptionistActivity();
        }

        function onActivityActionRequested(item) {
            root.activateReceptionActivity(item);
        }

        function onTeamNavigationRequested(team) {
            root.requestReceptionTeamNavigation(team);
        }

        function onContextEventKeyChanged() {
            Qt.callLater(function() {
                root.syncHospitalContextFromReception("");
            });
        }

        function onContextTargetChanged() {
            Qt.callLater(function() {
                root.syncHospitalContextFromReception("");
            });
        }

        function onSpecialistHandoffRequested(
                mode,
                operatorText) {
            root.requestReceptionSpecialistHandoff(
                mode,
                operatorText
            );
        }

        function onInterpretationRequested(operatorText) {
            interpretationService.interpret(
                operatorText
            );
        }
    }

    Connections {
        target: interpretationService

        function onInterpretationFinished(success, detail) {
            receptionistService.append(
                "RECEPTION",
                String(detail || "AI // NO RESULT")
            );
        }

        function onSuggestionAccepted(suggestion) {
            const row = suggestion || {};
            const intent =
                String(row.intent || "").toLowerCase();

            if (intent === "route") {
                const target =
                    String(row.target || "").toLowerCase();

                receptionistService.append(
                    "RECEPTION",
                    "AI ACCEPTED // ROUTE // "
                    + target.toUpperCase()
                );
                root.handleReceptionRoute(target);
                return;
            }

            if (intent === "handoff") {
                const specialist =
                    specialistRegistryService
                        .specialistById(
                            String(row.specialistId || "")
                        );

                receptionistService.append(
                    "RECEPTION",
                    "AI ACCEPTED // HANDOFF // "
                    + String(row.mode || "").toUpperCase()
                    + " // "
                    + String(
                        row.specialistName
                        || row.specialistId
                        || "SPECIALIST"
                    ).toUpperCase()
                );

                root.executeReceptionSpecialistHandoff(
                    row.mode,
                    specialist,
                    row.operatorText
                );
            }
        }

        function onSuggestionDismissed() {
            receptionistService.append(
                "RECEPTION",
                "AI SUGGESTION // DISMISSED"
            );
        }
    }

    Connections {
        target: specialistRegistryService

        function onRegistryLoaded() {
            receptionistService.syncStaff(
                specialistRegistryService.specialists
            );

            if ((root.operationsSurface === "staff"
                    || root.operationsSurface === "reception"
                    || root.phoneMenuOpen
                    || root.intercomMenuOpen)
                    && !specialistRegistryService.probing)
                specialistRegistryService.refreshPresence();
        }

        function onPresenceRefreshed() {
            receptionistService.syncStaff(
                specialistRegistryService.specialists
            );
        }
    }

    Connections {
        target: roundsService

        function onRefreshed() {
            receptionistService.syncRounds(roundsService.rooms);

            if (root.pendingReceptionTeam)
                root.finishPendingReceptionTeam();

            if (root.pendingReceptionRoundsSelection)
                root.finishPendingReceptionRoundsSelection(true);
        }
    }

    Connections {
        target: phoneService

        function onPersistentCallRequested(roomTeam, specialist) {
            root.pendingPhoneAttachTeam =
                String(roomTeam || "");
            root.phoneMenuOpen = false;

            if (!root.requestReceptionTeamNavigation(roomTeam))
                root.pendingPhoneAttachTeam = "";
        }

        function onCallLaunched(specialist) {
            receptionistService.recordPhoneCall(specialist);
        }
    }

    Connections {
        target: persistentDispatchService

        function onDispatchCompleted(roomId, sessionId, result) {
            intercomService.lastStatus =
                "INTERCOM DELIVERED // ROOM "
                + String(roomId || "");

            if (String(root.selectedRoomTeam || "")
                    === String(roomId || "")) {
                roomChatView.refresh();
            }
        }

        function onDispatchFailed(roomId, message) {
            intercomService.lastStatus = "";
            intercomService.lastError =
                String(message || "INTERCOM DELIVERY FAILED");
        }
    }

    Connections {
        target: intercomService

        function onMessageLaunched(entry) {
            receptionistService.recordIntercomMessage(entry);
        }
    }

    Connections {
        target: certificationCoordinator.historyService
        ignoreUnknownSignals: true

        function onEventsChanged() {
            receptionistService.syncReports(
                certificationCoordinator.historyService.events
            );
        }

        function onEventRecorded(event) {
            receptionistService.recordReportEvent(event);
        }
    }

    Connections {
        target: patientService

        function onRefreshed() {
            roomPresenceService.refresh();

            if (!root.remoteRefreshPending)
                return;

            root.remoteRefreshPending = false;
            githubService.refresh();
        }
    }

    // Certification events are emitted after the Hospital records its
    // transition. Do not interpret passive status updates as acceptance.
    Connections {
        target: certificationCoordinator

        function onCertificationChanged(previousState, nextState, eventType) {
            const outcome = CertificationNotificationPolicy.classify(
                previousState, nextState, eventType);
            if (!outcome)
                return;
            // Retain the existing Room/Patient gate and Hospital policy key.
            // Never publish raw certification failure diagnostics.
            root.publishRoomOutcome(
                outcome.title, outcome.message, outcome.severity, outcome.kind);
        }
    }

    Connections {
        target: roomService

        function onIntegrationFailed(reason, uncertain) {
            // Never surface raw PX stderr in a popup. The Room owns full
            // diagnostics, including anything sensitive in the error text.
            root.publishRoomOutcome(
                "ROOM INTEGRATION REFUSED",
                uncertain
                    ? "Integration result uncertain. Review Hospital before retrying."
                    : "Integration did not complete. Review Hospital for details.",
                "warning",
                "integration-refused"
            );
        }

        function onIntegrated() {
            // Emitted only after POST_OP_CLEAN, not merely PX exit code 0.
            root.publishRoomOutcome(
                "ROOM POST-OP VERIFIED",
                "Integration completed and post-op verification passed.",
                "normal",
                "post-op-clean"
            );
        }

        function onPostOpFinished() {
            patientService.refresh();

            const status = String(roomService.postOpStatus || "");
            if (status === "VERIFY_FAILED" || status === "VERIFY_TIMEOUT") {
                root.publishRoomOutcome(
                    "ROOM POST-OP WARNING",
                    "Post-op verification did not pass. Review Hospital before proceeding.",
                    "warning",
                    "post-op-failed"
                );
            }
        }
    }

    Connections {
        target: auditService

        function onAudited() {
            // Capture ownership before auto-selecting a Room. Otherwise the
            // first Room can start its own audit inside this callback and the
            // just-finished Floor audit would be mistaken for that Room audit.
            const candidate = String(root.roomAuditInFlightTeam || "");

            if (candidate) {
                root.roomAuditInFlightTeam = "";

                if (root.selectedRoomTeam === candidate) {
                    root.auditedRoomTeam = candidate;
                    root.pendingRoomAuditTeam = "";
                    return;
                }

                // The operator can move to another Room while this audit is
                // finishing. Immediately hand the audit lane to the newest Room.
                if (root.pendingRoomAuditTeam
                        && root.pendingRoomAuditTeam === root.selectedRoomTeam)
                    root.runPendingRoomAudit();

                return;
            }

            if (!root.resolvePendingRoundsRoom())
                root.ensureFirstRoomSelected();
        }

        function onRunningChanged() {
            if (auditService.running)
                return;

            // The initial audit may have been queued while the Floor was
            // discovering or another Room audit owned the one audit slot.
            // Retry the pending request after that slot becomes available.
            if (root.openAuditPending && root.menuOpen
                    && !floorService.discovering)
                openAuditKick.restart();

            // A failed Room-entry audit does not count as fresh.
            if (root.roomAuditInFlightTeam && auditService.lastError)
                root.roomAuditInFlightTeam = "";

            // If Room entry happened while another audit was running, launch
            // the queued Room audit immediately when that audit releases.
            if (!root.roomAuditInFlightTeam
                    && root.pendingRoomAuditTeam
                    && root.pendingRoomAuditTeam === root.selectedRoomTeam)
                root.runPendingRoomAudit();
        }
    }

    component HospitalModeTab: Rectangle {
        id: modeTab

        property string label: ""
        property bool selected: false
        property color idleAccent: Colors.cyan

        signal triggered()

        readonly property bool hovered: modeTabMouse.containsMouse
        readonly property bool pressed: modeTabMouse.pressed

        height: 36
        color:
            pressed
            ? Colors.magenta
            : hovered || selected
            ? Colors.yellow
            : Colors.black
        border.width: 1
        border.color:
            pressed
            ? Colors.magenta
            : hovered || selected
            ? Colors.orange
            : modeTab.idleAccent

        GohuText {
            anchors.centerIn: parent
            text: modeTab.label
            font.pixelSize: 12
            color:
                modeTab.pressed
                ? Colors.black
                : modeTab.selected
                ? Colors.magenta
                : modeTab.hovered
                ? Colors.orange
                : modeTab.idleAccent

            layer.enabled: !modeTab.pressed
            layer.effect: DropShadow {
                radius: 10
                samples: 11
                opacity:
                    modeTab.hovered
                    ? 0.64
                    : modeTab.selected
                    ? 0.60
                    : 0.34
                color:
                    modeTab.selected
                    ? Colors.magenta
                    : modeTab.hovered
                    ? Colors.orange
                    : modeTab.idleAccent
                transparentBorder: true
            }
        }

        MouseArea {
            id: modeTabMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: modeTab.triggered()
        }
    }

    component SectionLabel: GohuText {
        font.pixelSize: 12
        color: Colors.magenta

        layer.enabled: true
        layer.effect: DropShadow {
            radius: 6
            samples: 7
            opacity: 0.46
            color: Colors.magenta
            transparentBorder: true
        }
    }

    component MetaLabel: GohuText {
        font.pixelSize: 10
        color: Colors.cyan

        layer.enabled: true
        layer.effect: DropShadow {
            radius: 4
            samples: 5
            opacity: 0.28
            color: Colors.cyan
            transparentBorder: true
        }
    }

    component MetaValue: GohuText {
        font.pixelSize: 11
        color: Colors.white
        elide: Text.ElideRight

        layer.enabled: true
        layer.effect: DropShadow {
            radius: 5
            samples: 7
            opacity: 0.10
            color: Colors.cyan
            transparentBorder: true
        }
    }

    component OrangeLabel: GohuText {
        font.pixelSize: 10
        color: Colors.orange

        layer.enabled: true
        layer.effect: DropShadow {
            radius: 5
            samples: 7
            opacity: 0.38
            color: Colors.orange
            transparentBorder: true
        }
    }

    component CyanValue: GohuText {
        font.pixelSize: 11
        color: Colors.cyan
        elide: Text.ElideRight

        layer.enabled: true
        layer.effect: DropShadow {
            radius: 5
            samples: 7
            opacity: 0.30
            color: Colors.cyan
            transparentBorder: true
        }
    }

    component BlueValue: GohuText {
        font.pixelSize: 11
        color: Colors.blue
        elide: Text.ElideRight

        layer.enabled: true
        layer.effect: DropShadow {
            radius: 7
            samples: 9
            opacity: 0.48
            color: Colors.cyan
            transparentBorder: true
        }
    }

    component WorkforceRosterRow: Rectangle {
        id: rosterRow
        property var rosterData: ({})
        readonly property int linkedIndex:
            root.rosterCurrentRoomIndex(rosterData)
        readonly property bool selected:
            linkedIndex >= 0 && root.selectedRoomTeam === rosterData.team
        readonly property string sessionState:
            String(rosterData.sessionStatus || "NO SESSION")
        readonly property var attention:
            WorkerAttentionPolicy.describe(rosterData)
        readonly property var connection:
            WorkerConnectionPolicy.inspect(rosterData)
        readonly property color connectionColor:
            connection.canRequestTurn ? Colors.cyan
            : connection.code === "DOCTOR_MISMATCH"
              || connection.code === "PROVIDER_MISMATCH"
              || connection.code === "BED_MISMATCH" ? Colors.red
            : Colors.orange
        readonly property color attentionColor:
            attention.severity >= 3 ? Colors.red
            : attention.severity === 2 ? Colors.orange
            : attention.severity === 1 ? Colors.yellow
            : attention.label === "WORKING" ? Colors.green
            : Colors.cyan
        readonly property color sessionColor:
            sessionState === "OPERATING" ? Colors.green
            : sessionState === "FAILED" ? Colors.red
            : sessionState === "PAUSED" ? Colors.orange
            : rosterData.hasActiveSession ? Colors.cyan : Colors.magenta

        width: roomsColumn.width
        height: 175
        color: Colors.dark
        border.width: selected ? 2 : 1
        border.color: selected ? Colors.orange : Colors.magenta
        clip: true

        // The row selection is still Git/Patient guarded; the EDIT
        // button is a separate, operator-controlled PX identity action.
        MouseArea {
            anchors.fill: parent
            enabled: rosterRow.linkedIndex >= 0
            hoverEnabled: true
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: root.selectRoomIndex(rosterRow.linkedIndex)
        }

        Column {
            anchors.fill: parent
            anchors.margins: 8
            spacing: 4

            Row {
                width: parent.width
                height: 17
                spacing: 6

                GohuText {
                    width: parent.width - 120
                    text: String(rosterRow.rosterData.name || "UNNAMED ROOM")
                    font.pixelSize: 12
                    color: Colors.orange
                    elide: Text.ElideRight
                }
                GohuText {
                    width: 114
                    text: "REC // " + rosterRow.sessionState
                    font.pixelSize: 9
                    color: rosterRow.sessionColor
                    horizontalAlignment: Text.AlignRight
                    elide: Text.ElideRight
                }
            }

            GohuText {
                width: parent.width
                text: "WORKER // "
                    + String(rosterRow.rosterData.doctorName || "UNASSIGNED")
                    + "  //  " + String(rosterRow.rosterData.providerId || "NO PROVIDER")
                font.pixelSize: 9
                color: Colors.cyan
                elide: Text.ElideRight
            }
            GohuText {
                width: parent.width
                text: "ASSIGNMENT // "
                    + (String(rosterRow.rosterData.assignmentTitle || "").trim()
                       || (rosterRow.rosterData.assignmentId
                           ? "#" + String(rosterRow.rosterData.assignmentId)
                           : "NONE"))
                    + (rosterRow.rosterData.assignmentTitle
                       && rosterRow.rosterData.assignmentId
                       ? "  [#" + String(rosterRow.rosterData.assignmentId) + "]"
                       : "")
                font.pixelSize: 9
                color: Colors.white
                elide: Text.ElideRight
            }
            GohuText {
                width: parent.width
                text: "PATIENT // "
                    + String(rosterRow.rosterData.patientLabel
                        || rosterRow.rosterData.repository || "UNKNOWN")
                font.pixelSize: 9
                color: Colors.blue
                elide: Text.ElideRight
            }
            Rectangle {
                id: attentionStrip
                width: parent.width
                height: 20
                color: Colors.black
                border.width: 1
                border.color: rosterRow.attentionColor

                GohuText {
                    anchors.fill: parent
                    anchors.leftMargin: 6
                    anchors.rightMargin: 6
                    text: rosterRow.attention.label
                        + " // " + rosterRow.attention.reason
                    font.pixelSize: 9
                    color: rosterRow.attentionColor
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.openRosterSession(
                        rosterRow.rosterData, "quick"
                    )
                }
            }

            Rectangle {
                width: parent.width
                height: 18
                color: Colors.black
                border.width: 1
                border.color: rosterRow.connectionColor
                GohuText {
                    anchors.fill: parent
                    anchors.leftMargin: 6
                    anchors.rightMargin: 6
                    text: "LINK // " + rosterRow.connection.label
                        + " // " + rosterRow.connection.next
                    font.pixelSize: 8
                    color: rosterRow.connectionColor
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                }
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.openRosterSession(
                        rosterRow.rosterData, "connections")
                }
            }
            GohuText {
                width: parent.width - 92
                text: rosterRow.linkedIndex >= 0
                    ? "PX ROOM // CLICK TO SELECT"
                    : "PX ROOM // OTHER FLOOR OR NO GIT MATCH"
                font.pixelSize: 8
                color: rosterRow.linkedIndex >= 0 ? Colors.green : Colors.blue
                elide: Text.ElideRight
            }
        }

        // These direct actions use the registered Room ID, not a branch.
        Row {
            z: 2
            anchors {
                left: parent.left
                bottom: parent.bottom
                leftMargin: 8
                bottomMargin: 7
            }
            height: 22
            spacing: 6

            HospitalActionButton {
                width: 64
                height: parent.height
                label: "ROOM"
                // One aligned outer glow. The inherited text shadow
                // doubled the halo and appeared offset in this narrow row.
                contentGlowEnabled: false
                compactIcon: "ROOM"
                accent: Colors.magenta
                actionDescription: "Open permanent Room briefing, handoff, decisions and recovery context"
                onTriggered: root.openRosterSession(
                    rosterRow.rosterData, "continuity")
            }
            HospitalActionButton {
                width: 64
                height: parent.height
                label: "CHAT"
                // One aligned outer glow. The inherited text shadow
                // doubled the halo and appeared offset in this narrow row.
                contentGlowEnabled: false
                compactIcon: "CHAT"
                accent: Colors.cyan
                actionDescription: "Read the saved Room transcript"
                onTriggered: root.openRosterSession(rosterRow.rosterData, "chat")
            }
            HospitalActionButton {
                width: 67
                height: parent.height
                label: "QUICK"
                // One aligned outer glow. The inherited text shadow
                // doubled the halo and appeared offset in this narrow row.
                contentGlowEnabled: false
                compactIcon: "QUICK"
                accent: Colors.orange
                actionDescription: "Inspect exact PX Session and Quick commands"
                onTriggered: root.openRosterSession(rosterRow.rosterData, "quick")
            }
            HospitalActionButton {
                width: 66
                height: parent.height
                label: "LINKS"
                // One aligned outer glow. The inherited text shadow
                // doubled the halo and appeared offset in this narrow row.
                contentGlowEnabled: false
                compactIcon: "LINK"
                accent: rosterRow.connectionColor
                actionDescription: "Inspect Room / Doctor / Provider / Assignment bindings"
                onTriggered: root.openRosterSession(
                    rosterRow.rosterData, "connections")
            }
        }

        Rectangle {
            id: rosterEditButton
            z: 2
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.rightMargin: 8
            anchors.bottomMargin: 7
            width: 78
            height: 22
            color: rosterEditMouse.pressed ? Colors.orange : Colors.black
            border.width: 1
            border.color: Colors.cyan
            opacity: roomNameService.saving || doctorNameService.saving || doctorService.saving ? 0.45 : 1

            GohuText {
                anchors.centerIn: parent
                text: "EDIT NAME"
                font.pixelSize: 8
                color: rosterEditMouse.pressed ? Colors.black : Colors.cyan
            }
            MouseArea {
                id: rosterEditMouse
                anchors.fill: parent
                enabled: !roomNameService.saving && !doctorNameService.saving && !doctorService.saving
                hoverEnabled: true
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: root.openRosterIdentityEditor(rosterRow.rosterData)
            }
        }
    }

    component RoomRow: Rectangle {
        id: roomRow

        property string team: ""
        property string responsibility: ""
        property string stateText: auditService.roomLabel(roomRow.team)
        readonly property string telemetryState:
            auditService.roomState(roomRow.team)
        readonly property color stateColor:
            telemetryState === "MISSING"
            ? Colors.red
            : telemetryState === "IN_MAIN"
              || telemetryState === "AT_MAIN"
            ? Colors.orange
            : telemetryState === "DIVERGED"
            ? Colors.magenta
            : Colors.cyan

        readonly property bool selected:
            root.selectedRoomTeam === roomRow.team

        width: roomsColumn.width
        height: 54

        color: Colors.dark
        border.width: selected ? 2 : 1
        border.color: selected ? Colors.orange : Colors.magenta

        RectangularShadow {
            anchors.fill: parent
            spread: selected ? 5 : 3
            z: -1
            opacity: selected ? 0.42 : 0.28
            color: selected ? Colors.orange : Colors.magenta
        }

        GohuText {
            anchors {
                left: parent.left
                right: roomStateText.left
                top: parent.top
                leftMargin: 12
                rightMargin: 10
                topMargin: 7
            }

            text: roomRow.team
            font.pixelSize: 13
            color: Colors.orange
            elide: Text.ElideRight

            layer.enabled: true
            layer.effect: DropShadow {
                radius: 5
                samples: 7
                opacity: 0.34
                color: Colors.orange
                transparentBorder: true
            }
        }

        GohuText {
            anchors {
                left: parent.left
                right: roomStateText.left
                bottom: parent.bottom
                leftMargin: 12
                rightMargin: 10
                bottomMargin: 7
            }

            text: roomRow.responsibility
            font.pixelSize: 9
            color: Colors.cyan
            elide: Text.ElideRight

            layer.enabled: true
            layer.effect: DropShadow {
                radius: 5
                samples: 7
                opacity: 0.10
                color: Colors.cyan
                transparentBorder: true
            }
        }

        GohuText {
            id: roomStateText

            anchors {
                right: parent.right
                verticalCenter: parent.verticalCenter
                rightMargin: 10
            }

            width: 105
            horizontalAlignment: Text.AlignRight
            text: roomRow.stateText
            font.pixelSize: 9
            color: roomRow.stateColor
            opacity: roomRow.telemetryState === "WAITING" ? 0.58 : 1.0

            layer.enabled: true
            layer.effect: DropShadow {
                radius: 5
                samples: 7
                opacity: roomRow.telemetryState === "WAITING" ? 0.14 : 0.38
                color: roomRow.stateColor
                transparentBorder: true
            }
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor

            onClicked: root.toggleRoomSelection(roomRow.team)
        }
    }

    readonly property rect audioPatchFace: Qt.rect(margins.left + frame.x,
        margins.top + frame.y, frame.width, frame.height)

    // Main chassis glow: same shared structural recipe as AppControl / CPU++.
    // The window keeps its existing transparent gutter so the bloom is not clipped.
    WindowPanelFrame {
        id: frame

        width: root.panelWidth
        height: root.panelHeight
        anchors.top: parent.top
        // Notifications uses frameInset at its visible top border as well.
        // Keep topGlowGutter=9 as the existing cross-widget reference, but
        // align this Hospital frame to Notifications' 8px visible inset.
        anchors.topMargin: root.frameInset
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.horizontalCenterOffset: -root.clippedLeftGutter

        fillColor: Colors.black
        borderWidth: 1
        borderColor: Colors.magenta
        surfaceOpacity: root.menuOpen ? 0.97 : 0.0

        glowVisible: root.menuOpen
        glowColor: Colors.magenta
        closeGlowSpread: 6
        closeGlowOpacity: relationshipFocusModeActive
                          ? (relationshipFocused ? 0.46 : 0.09) : 0.21
        wideGlowSpread: 12
        wideGlowOpacity: relationshipFocusModeActive
                         ? (relationshipFocused ? 0.14 : 0.02) : 0.05

        HoverHandler {
            enabled: root.menuOpen

            onHoveredChanged: {
                // Pointer entry is an intentional new focus request even if
                // the previous intent still names this menu. Compositor seat
                // focus may have moved to Kitty/Discord in the meantime.
                if (hovered)
                    root.keyboardOwnershipRequested();
            }
        }

        Rectangle {
            id: innerFrame

            anchors.fill: parent
            anchors.margins: root.frameInset

            color: "transparent"
            border.width: 1
            border.color: Colors.cyan
            opacity: 0.70
        }

        Rectangle {
            id: bottomStop

            height: 2
            anchors {
                left: parent.left
                right: parent.right
                bottom: parent.bottom
                leftMargin: root.frameInset
                rightMargin: root.frameInset
                bottomMargin: root.frameInset
            }

            color: Colors.cyan
            opacity: 1.0

            RectangularShadow {
                anchors.fill: parent
                spread: 3
                z: -1
                opacity: 0.34
                color: Colors.cyan
            }
        }

        // Persistent floor selector. This reuses the same tactile slider
        // component as the Git panel, but selects repositories instead of remotes.
        SelectorSlider {
            id: floorSlider

            visible: !root.operationsOpen
            z: 300
            anchors {
                left: parent.left
                leftMargin: 18
                top: parent.top
                // Align the floor rail with the top edge of the
                // FLOOR // REPOSITORY box and the bottom of the action bay.
                topMargin: 100
                bottom: parent.bottom
                bottomMargin: 18
            }

            count: floorService.floorCount
            currentIndex: floorService.selectedFloorIndex
            // Surgery FLOOR only; changes to current repository/bed/room
            // context still flow through the existing selectFloor guard.
            indexInteraction: root.floorIndexPilotEnabled
                ? "preview-release" : "legacy"
            accentColor: Colors.cyan
            handleGlowColor: Colors.magenta
            sideLabel: "FLOOR"
            enabledSlider: root.floorSwitchEnabled

            onIndexRequested: function(index) {
                root.selectFloor(index);
            }
        }

        // Managed chrome is an opt-in presentation layer; the existing
        // Hospital frame, floor rail and independent overlays stay in place.
        WindowPanelFrame {
            id: hospitalChromeFrame
            anchors.fill: parent
            z: 1100
            visible: root.menuOpen
            fillVisible: false
            borderVisible: false
            glowVisible: false
            managed: true
            widgetName: "HOSPITAL"
            widgetHeading:
                        root.operationsSurface === "reception"
                        ? "HOSPITAL // RECEPTION"
                        : root.operationsSurface === "archive"
                        ? "HOSPITAL // ARCHIVE"
                        : root.operationsSurface === "reports"
                        ? "HOSPITAL // REPORTS"
                        : root.operationsSurface === "rounds"
                        ? "HOSPITAL // ROUNDS"
                        : root.operationsSurface === "staff"
                        ? "HOSPITAL // STAFF"
                        : "HOSPITAL // SURGERY ROOM"
            managedHeadingColor: Colors.magenta
            managedDividerColor: Colors.cyan
            soulExplanation: "Hospital coordinates patients, rooms, staff, reports and reception. Header controls do not grant room or worker authority."
            prismExplanation: "Magenta identifies the Hospital frame; cyan separates navigation; status colors report the selected surface."
            currentSize: root.panelWidthStops.indexOf(root.panelWidthTick) >= 0
                ? String(root.panelWidthLevel) : "custom"
            tesseractResizeParent: true
            tesseractResizeProgress: root.panelWidthTick
            tesseractResizeStops: root.managedWidthOptions.map(option => ({
                tick: root.panelWidthStops[Number(option.id)], label: option.label
            }))
            onManagedResizeProgressRequested: tick => root.requestHospitalWidthTick(tick)
            sizeOptions: root.managedWidthOptions
            onManagedSizeRequested: level => root.requestHospitalWidth(level)
            geometryReady:placement.ready
            positionSupported:placement.movable
            geometryOutputName:root.screen?root.screen.name:""
            geometryOutput:placement.output;geometryArea:placement.usableArea;geometryFootprint:placement.footprint
            managedTitlePosition:placement.titleMargins;managedTitleDragObjectName:"hospitalPositionDrag"
            managedTitleDragSubmit:(operation,args)=>placement.submit(operation,args)
            positionCustom:placement.custom;positionReadout:placement.custom?"CUSTOM":"DOCK DEFAULT"
            lockSupported:true;positionLocked:placement.positionLocked;dimensionLocked:placement.dimensionLocked
            onManagedPositionRequested:(output,x,y)=>placement.request(output,x,y)
            onManagedPositionResetRequested:placement.reset()
            onManagedLocksRequested:(position,dimensions)=>placement.locks(position,dimensions)
            persistenceSupported:!!root.geometryStore;persistenceAvailable:placement.saveAvailable
            persistenceDeferred:placement.deferred;persistenceReadout:placement.readout
            onManagedGeometrySaveRequested:replace=>placement.save(replace)
            reloadSupported: true
            reloadAvailable: root.menuOpen && root.operationsSurface !== "archive"
            managedReloadAccessibleName: root.operationsSurface === "attention"
                ? "Resync Hospital GitHub attention" : "Refresh visible Hospital information"
            managedCloseAccessibleName: "Close Hospital window"
            onManagedReloadRequested: root.refreshHospitalView()
            onManagedCloseRequested: root.close()
            managedHeaderExtrasItem: hospitalHeaderExtras
        }

        // Preserve lexical IDs for the existing phone/intercom dropdowns.
        Item {
            id: hospitalHeaderExtras
            parent: hospitalChromeFrame.managedHeaderExtrasHost
            anchors.fill: parent
            implicitWidth: hospitalHeaderActions.implicitWidth
            Row {
                id: hospitalHeaderActions
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8
                Rectangle {
                    id: intercomButton

                    width: 40
                    height: 34
                    anchors.verticalCenter: parent.verticalCenter

                    color:
                        intercomMouse.pressed
                        ? Colors.black
                        : root.intercomMenuOpen
                        ? Colors.yellow
                        : Colors.dark
                    border.width: 1
                    border.color:
                        root.intercomMenuOpen
                        ? Colors.magenta
                        : intercomMouse.containsMouse
                        ? Colors.orange
                        : Colors.omnitrix

                    RectangularShadow {
                        anchors.fill: parent
                        spread: 4
                        z: -1
                        opacity:
                            root.intercomMenuOpen
                            ? 0.54
                            : intercomMouse.containsMouse
                            ? 0.46
                            : 0.28
                        color:
                            root.intercomMenuOpen
                            ? Colors.magenta
                            : intercomMouse.containsMouse
                            ? Colors.orange
                            : Colors.omnitrix
                    }

                    GohuText {
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: 1
                        width: parent.width
                        height: parent.height
                        text: "🎙︎"
                        font.pixelSize: 23
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        color:
                            intercomMouse.pressed
                            ? Colors.black
                            : root.intercomMenuOpen
                            ? Colors.magenta
                            : intercomMouse.containsMouse
                            ? Colors.orange
                            : Colors.omnitrix

                        layer.enabled: !intercomMouse.pressed
                        layer.effect: DropShadow {
                            radius: 7
                            samples: 9
                            opacity: 0.52
                            color:
                                root.intercomMenuOpen
                                ? Colors.magenta
                                : intercomMouse.containsMouse
                                ? Colors.orange
                                : Colors.omnitrix
                            transparentBorder: true
                        }
                    }

                    MouseArea {
                        id: intercomMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor

                        onClicked: root.toggleIntercomMenu()
                    }
                }

                Rectangle {
                    id: phoneButton

                    width: 40
                    height: 34
                    anchors.verticalCenter: parent.verticalCenter

                    color:
                        phoneMouse.pressed
                        ? Colors.black
                        : root.phoneMenuOpen
                        ? Colors.yellow
                        : Colors.dark
                    border.width: 1
                    border.color:
                        root.phoneMenuOpen
                        ? Colors.magenta
                        : phoneMouse.containsMouse
                        ? Colors.orange
                        : Colors.green

                    RectangularShadow {
                        anchors.fill: parent
                        spread: 4
                        z: -1
                        opacity:
                            root.phoneMenuOpen
                            ? 0.54
                            : phoneMouse.containsMouse
                            ? 0.46
                            : 0.28
                        color:
                            root.phoneMenuOpen
                            ? Colors.magenta
                            : phoneMouse.containsMouse
                            ? Colors.orange
                            : Colors.green
                    }

                    GohuText {
                        anchors.centerIn: parent
                        width: parent.width
                        height: parent.height
                        text: "☎︎"
                        font.pixelSize: 25
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        color:
                            phoneMouse.pressed
                            ? Colors.black
                            : root.phoneMenuOpen
                            ? Colors.magenta
                            : phoneMouse.containsMouse
                            ? Colors.orange
                            : Colors.green

                        layer.enabled: !phoneMouse.pressed
                        layer.effect: DropShadow {
                            radius: 7
                            samples: 9
                            opacity: 0.52
                            color:
                                root.phoneMenuOpen
                                ? Colors.magenta
                                : phoneMouse.containsMouse
                                ? Colors.orange
                                : Colors.green
                            transparentBorder: true
                        }
                    }

                    MouseArea {
                        id: phoneMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor

                        onClicked: root.togglePhoneMenu()
                    }
                }

                Rectangle {
                    width: 86
                    height: 26
                    anchors.verticalCenter: parent.verticalCenter

                    color: Colors.dark
                    border.width: 1
                    border.color: Colors.magenta

                    RectangularShadow {
                        anchors.fill: parent
                        spread: 3
                        z: -1
                        opacity: 0.38
                        color: Colors.magenta
                    }

                    GohuText {
                        id: hospitalLocalStatusText

                        anchors.centerIn: parent
                        text:
                            root.operationsSurface === "reception"
                            ? "DESK OPEN"
                            : root.operationsSurface === "archive"
                            ? (
                                "ARCHIVE "
                                + String(
                                    receptionistService.archiveCount
                                )
                              )
                            : root.operationsSurface === "reports"
                            ? (
                                "REPORTS "
                                + String(
                                    reportsView.filteredEvents.length
                                )
                              )
                            : root.operationsSurface === "rounds"
                            ? (
                                roundsService.running
                                ? "ROUNDING"
                                : roundsService.attentionCount > 0
                                ? "ATTN "
                                  + String(
                                      roundsService.attentionCount
                                  )
                                : "CLEAR"
                              )
                            : root.operationsSurface === "staff"
                            ? (
                                specialistRegistryService.probing
                                ? "CHECKING"
                                : "READY "
                                  + String(
                                      specialistRegistryService
                                          .readyCount
                                  )
                                  + "/"
                                  + String(
                                      specialistRegistryService
                                          .specialistCount
                                  )
                              )
                            : floorService.bedIsLive
                            ? "LOCAL LIVE"
                            : floorService.bedPath.length > 0
                            ? "LOCAL BED"
                            : "OFFLINE"
                        font.pixelSize: 9
                        color:
                            root.operationsSurface === "reception"
                            ? Colors.green
                            : root.operationsSurface === "archive"
                            ? Colors.cyan
                            : root.operationsSurface === "reports"
                            ? Colors.magenta
                            : root.operationsSurface === "rounds"
                            ? (
                                roundsService.attentionCount > 0
                                ? Colors.orange
                                : Colors.cyan
                              )
                            : root.operationsSurface === "staff"
                            ? (
                                specialistRegistryService.lastError
                                ? Colors.red
                                : specialistRegistryService.readyCount > 0
                                ? Colors.green
                                : Colors.orange
                              )
                            : floorService.bedIsLive
                            ? Colors.magenta
                            : floorService.bedPath.length > 0
                            ? Colors.cyan
                            : Colors.red

                        layer.enabled: true
                        layer.effect: DropShadow {
                            radius: 10
                            samples: 11
                            opacity:
                                root.operationsOpen
                                ? 0.82
                                : floorService.bedPath.length > 0
                                ? 0.82
                                : 0.44
                            color: hospitalLocalStatusText.color
                            transparentBorder: true
                        }
                    }
                }
            }
        }

        // Fixed diagnostic/header zone. Nothing above OPERATING ROOMS scrolls.
        Column {
            id: fixedTop

            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
                topMargin: hospitalChromeFrame.managedBodyHost ? hospitalChromeFrame.managedBodyHost.y : 63
                leftMargin:
                    root.operationsOpen ? 18 : 62
                rightMargin: 18
            }

            spacing: 12

            GohuText {
                width: parent.width
                text:
                        root.operationsSurface === "reception"
                        ? "FRONT DESK // COORDINATION"
                        : root.operationsSurface === "archive"
                        ? "RECEPTION HISTORY // BROWSE + EXPORT"
                        : root.operationsSurface === "reports"
                        ? "SURGICAL HISTORY // EVIDENCE"
                        : root.operationsSurface === "rounds"
                        ? "HOSPITAL-WIDE // ATTENTION"
                        : root.operationsSurface === "staff"
                        ? "SPECIALISTS // PRESENCE"
                        : "CONTROL SURFACE // LOCAL PATIENT"
                font.pixelSize: 10
                color: Colors.cyan
                elide: Text.ElideRight
            }

            Row {
                id: hospitalModeTabs

                width: parent.width
                height: 36
                spacing: 10

                HospitalModeTab {
                    width: (parent.width - 60) / 7
                    label: "RECEPTION"
                    selected: root.operationsSurface === "reception"
                    onTriggered: root.openReception()
                }

                HospitalModeTab {
                    width: (parent.width - 60) / 7
                    label: "SURGERY"
                    selected: !root.operationsOpen
                    onTriggered: root.showSurgery()
                }

                HospitalModeTab {
                    width: (parent.width - 60) / 7
                    label: "ATTENTION"
                    selected: root.operationsSurface === "attention"
                    onTriggered: root.openAttention()
                }

                HospitalModeTab {
                    width: (parent.width - 60) / 7
                    label: "ARCHIVE"
                    idleAccent: Colors.blue
                    selected: root.operationsSurface === "archive"
                    onTriggered: root.openArchive()
                }

                HospitalModeTab {
                    width: (parent.width - 60) / 7
                    label: "REPORTS"
                    selected: root.operationsSurface === "reports"
                    onTriggered: root.openReports()
                }

                HospitalModeTab {
                    width: (parent.width - 60) / 7
                    label: "ROUNDS"
                    selected: root.operationsSurface === "rounds"
                    onTriggered: root.openRounds()
                }

                HospitalModeTab {
                    width: (parent.width - 60) / 7
                    label: "STAFF"
                    selected: root.operationsSurface === "staff"
                    onTriggered: root.openStaff()
                }
            }

            Rectangle {
                id: departmentContextStrip

                width: parent.width
                height: 44
                visible: root.operationsOpen
                color: Colors.dark
                border.width: 1
                border.color:
                    root.operationsSurface === "reception"
                    ? Colors.green
                    : root.operationsSurface === "archive"
                    ? Colors.cyan
                    : root.operationsSurface === "reports"
                    ? Colors.magenta
                    : root.operationsSurface === "attention"
                    ? Colors.red
                    : root.operationsSurface === "staff"
                    ? Colors.orange
                    : Colors.cyan

                RectangularShadow {
                    anchors.fill: parent
                    spread: 3
                    z: -1
                    opacity: 0.22
                    color:
                        root.operationsSurface === "reception"
                        ? Colors.green
                        : root.operationsSurface === "archive"
                        ? Colors.cyan
                        : root.operationsSurface === "reports"
                        ? Colors.magenta
                        : root.operationsSurface === "attention"
                        ? Colors.red
                        : root.operationsSurface === "staff"
                        ? Colors.orange
                        : Colors.cyan
                }

                Row {
                    anchors {
                        fill: parent
                        margins: 8
                    }
                    spacing: 12

                    GohuText {
                        width: 138
                        anchors.verticalCenter: parent.verticalCenter
                        text:
                            root.operationsSurface === "reception"
                            ? "RECEPTION // DESK"
                            : root.operationsSurface === "archive"
                            ? "ARCHIVE // HISTORY"
                            : root.operationsSurface === "reports"
                            ? "REPORTS // CONTEXT"
                            : root.operationsSurface === "attention"
                            ? "ATTENTION // GITHUB"
                            : root.operationsSurface === "staff"
                            ? "STAFF // PRESENCE"
                            : "ROUNDS // HOSPITAL-WIDE"
                        font.pixelSize: 12
                        color:
                            root.operationsSurface === "reception"
                            ? Colors.green
                            : root.operationsSurface === "archive"
                            ? Colors.cyan
                            : root.operationsSurface === "reports"
                            ? Colors.magenta
                            : root.operationsSurface === "attention"
                            ? Colors.red
                            : root.operationsSurface === "staff"
                            ? Colors.orange
                            : Colors.cyan
                        elide: Text.ElideRight
                    }

                    GohuText {
                        width: parent.width - 150
                        anchors.verticalCenter: parent.verticalCenter
                        text:
                            root.operationsSurface === "reception"
                            ? (
                                "FLOOR "
                                + (floorService.floorLabel || "UNKNOWN")
                                + "  //  ROOM "
                                + (root.selectedRoomTeam || "NONE")
                                + "  //  STAFF READY "
                                + String(specialistRegistryService.readyCount)
                                + "/"
                                + String(specialistRegistryService.specialistCount)
                              )
                            : root.operationsSurface === "archive"
                            ? (
                                "VISIBLE "
                                + String(
                                    archiveView.filteredEvents.length
                                  )
                                + " / "
                                + String(
                                    receptionistService.archiveCount
                                  )
                                + "  //  FAVORITES "
                                + String(
                                    receptionistService.pinnedCount
                                  )
                                + "  //  "
                                + archiveView.sourceFilter
                                + "  //  "
                                + archiveView.attentionFilter
                              )
                            : root.operationsSurface === "reports"
                            ? (
                                "FLOOR "
                                + (
                                    floorService.floorLabel
                                    || "UNKNOWN"
                                  )
                                + "  //  ROOM "
                                + (
                                    reportsView.teamFilter
                                    || "ALL"
                                  )
                                + "  //  VISIBLE "
                                + String(
                                    reportsView.filteredEvents.length
                                  )
                                + " / "
                                + String(
                                    certificationCoordinator.historyService
                                    && Array.isArray(
                                        certificationCoordinator
                                            .historyService.events
                                    )
                                    ? certificationCoordinator
                                        .historyService.events.length
                                    : 0
                                  )
                              )
                            : root.operationsSurface === "attention"
                            ? (
                                "REPOSITORIES "
                                + String(
                                    githubAttentionProvider.repositoryCount
                                  )
                                + "  //  ITEMS "
                                + String(
                                    githubAttentionProvider.itemCount
                                  )
                                + "  //  NEEDS ME "
                                + String(
                                    githubAttentionProvider.requestedFromMeCount
                                  )
                                + "  //  FAILED "
                                + String(
                                    githubAttentionProvider.failedCount
                                  )
                                + "  //  READY "
                                + String(
                                    githubAttentionProvider.readyCount
                                  )
                              )
                            : root.operationsSurface === "staff"
                            ? (
                                "SPECIALISTS "
                                + String(
                                    specialistRegistryService
                                        .specialistCount
                                  )
                                + "  //  READY "
                                + String(
                                    specialistRegistryService.readyCount
                                  )
                                + "  //  OFFLINE "
                                + String(
                                    specialistRegistryService.offlineCount
                                  )
                                + "  //  CALLABLE "
                                + String(
                                    specialistRegistryService.callableCount
                                  )
                              )
                            : (
                                "FLOORS "
                                + String(roundsService.floorCount)
                                + "  //  ROOMS "
                                + String(roundsService.roomCount)
                                + "  //  ATTENTION "
                                + String(roundsService.attentionCount)
                                + "  //  DIVERGED "
                                + String(roundsService.divergedCount)
                                + "  //  MISSING "
                                + String(roundsService.missingCount)
                              )
                        font.pixelSize: 11
                        color:
                            root.operationsSurface === "reception"
                            ? Colors.white
                            : root.operationsSurface === "archive"
                            ? Colors.white
                            : root.operationsSurface === "reports"
                            ? Colors.white
                            : root.operationsSurface === "staff"
                            ? (
                                specialistRegistryService.lastError
                                ? Colors.red
                                : specialistRegistryService.probing
                                ? Colors.orange
                                : specialistRegistryService
                                    .callableCount > 0
                                ? Colors.green
                                : Colors.white
                              )
                            : roundsService.attentionCount > 0
                            ? Colors.orange
                            : Colors.white
                        elide: Text.ElideRight

                        layer.enabled:
                            root.operationsSurface === "reception"
                        layer.effect: DropShadow {
                            radius: 7
                            samples: 9
                            opacity: 0.52
                            color: Colors.cyan
                            transparentBorder: true
                        }
                    }
                }
            }

            // ===== FLOOR / REPOSITORY ==========================

            Rectangle {
                id: floorSelector

                visible: !root.operationsOpen
                width: parent.width
                height: 54

                color: Colors.dark
                border.width: 1
                border.color: Colors.cyan

                Row {
                    anchors {
                        fill: parent
                        margins: 8
                    }
                    spacing: 8

                    Column {
                        width: parent.width - 92
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 3

                        Row {
                            width: parent.width
                            height: 20
                            spacing: 12

                            SectionLabel {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "FLOOR // REPOSITORY"
                            }

                            // Visible only with FLOOR // REPOSITORY; it does
                            // not cover Hospital tabs or operating controls.
                            Rectangle {
                                id: floorIndexPilotToggle
                                width: 172
                                height: 20
                                radius: 2
                                anchors.verticalCenter: parent.verticalCenter
                                color: floorPilotMouse.containsMouse
                                    ? Colors.dark : Colors.black
                                border.width: 1
                                border.color: root.floorIndexPilotEnabled
                                    ? Colors.orange : Colors.cyan
                                opacity: root.floorSwitchEnabled
                                    || root.floorIndexPilotEnabled ? 1 : 0.42

                                GohuText {
                                    anchors.centerIn: parent
                                    text: root.floorIndexPilotEnabled
                                        ? "FLOOR INPUT // PREVIEW"
                                        : "FLOOR INPUT // STANDARD"
                                    font.pixelSize: 9
                                    color: root.floorIndexPilotEnabled
                                        ? Colors.orange : Colors.cyan
                                }

                                MouseArea {
                                    id: floorPilotMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    enabled: root.floorSwitchEnabled
                                        || root.floorIndexPilotEnabled
                                    cursorShape: enabled
                                        ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: root.floorIndexPilotEnabled =
                                        !root.floorIndexPilotEnabled
                                }
                            }
                        }

                        GohuText {
                            width: parent.width
                            text:
                                floorService.floorLabel
                                + (
                                    auditService.defaultBranch
                                    ? "  //  DEFAULT "
                                      + auditService.defaultBranch
                                    : ""
                                  )
                            font.pixelSize: 11
                            color: Colors.orange
                            elide: Text.ElideRight
                        }
                    }

                    Rectangle {
                        id: floorPrevButton

                        width: 38
                        height: 32
                        anchors.verticalCenter: parent.verticalCenter

                        color:
                            floorPrevMouse.pressed
                            ? Colors.orange
                            : Colors.black
                        border.width: 1
                        border.color:
                            floorPrevMouse.containsMouse
                            ? Colors.orange
                            : Colors.cyan
                        opacity: root.floorSwitchEnabled ? 1.0 : 0.42

                        RectangularShadow {
                            anchors.fill: parent
                            spread: 2
                            z: -1
                            opacity:
                                floorPrevMouse.containsMouse
                                ? 0.34
                                : 0.16
                            color:
                                floorPrevMouse.containsMouse
                                ? Colors.orange
                                : Colors.cyan
                        }

                        GohuText {
                            anchors.centerIn: parent
                            text: "<"
                            font.pixelSize: 13
                            color:
                                floorPrevMouse.pressed
                                ? Colors.black
                                : Colors.cyan
                        }

                        MouseArea {
                            id: floorPrevMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: root.floorSwitchEnabled
                            cursorShape:
                                enabled
                                ? Qt.PointingHandCursor
                                : Qt.ArrowCursor

                            onClicked: root.cycleFloor(-1)
                        }
                    }

                    Rectangle {
                        id: floorNextButton

                        width: 38
                        height: 32
                        anchors.verticalCenter: parent.verticalCenter

                        color:
                            floorNextMouse.pressed
                            ? Colors.orange
                            : Colors.black
                        border.width: 1
                        border.color:
                            floorNextMouse.containsMouse
                            ? Colors.orange
                            : Colors.cyan
                        opacity: root.floorSwitchEnabled ? 1.0 : 0.42

                        RectangularShadow {
                            anchors.fill: parent
                            spread: 2
                            z: -1
                            opacity:
                                floorNextMouse.containsMouse
                                ? 0.34
                                : 0.16
                            color:
                                floorNextMouse.containsMouse
                                ? Colors.orange
                                : Colors.cyan
                        }

                        GohuText {
                            anchors.centerIn: parent
                            text: ">"
                            font.pixelSize: 13
                            color:
                                floorNextMouse.pressed
                                ? Colors.black
                                : Colors.cyan
                        }

                        MouseArea {
                            id: floorNextMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: root.floorSwitchEnabled
                            cursorShape:
                                enabled
                                ? Qt.PointingHandCursor
                                : Qt.ArrowCursor

                            onClicked: root.cycleFloor(1)
                        }
                    }
                }
            }

            // ===== PATIENT TOPOLOGY =============================

            BranchMap {
                id: topologyFrame

                visible: !root.operationsOpen
                width: parent.width
                height: 190

                topologyService: patientService
                titleText:
                    "FLOOR TOPOLOGY // "
                    + patientService.repository
                selectedSha: root.selectedCommitSha

                onCommitSelected: function(sha) {
                    root.toggleCommitSelection(sha);
                }
            }

            // ===== ROOM / BED ===================================

            Row {
                id: patientRoomRow

                visible: !root.operationsOpen
                width: parent.width
                height: 328
                spacing: 10
                layoutDirection: Qt.RightToLeft

                Rectangle {
                    id: bedPane

                    readonly property string roomName:
                        String(patientService.branch || "")
                    readonly property bool roomIsMain:
                        roomName === "main"
                    readonly property bool roomIsFeature:
                        roomName.indexOf("feature/") === 0
                    readonly property bool roomIsDetached:
                        roomName.toUpperCase() === "DETACHED"
                    readonly property color roomAccent:
                        roomIsMain
                        ? Colors.orange
                        : roomIsFeature
                        ? Colors.blue
                        : roomIsDetached
                        ? Colors.white
                        : Colors.cyan
                    readonly property color roomGlow:
                        roomIsMain
                        ? Colors.orange
                        : Colors.cyan

                    width: (parent.width - parent.spacing) / 2
                    height: parent.height

                    color: Colors.dark
                    border.width: root.bedControlMode ? 2 : 1
                    border.color:
                        root.bedControlMode
                        ? Colors.orange
                        : roomAccent

                    RectangularShadow {
                        anchors.fill: parent
                        spread: 4
                        z: -1
                        opacity:
                            root.bedControlMode
                            ? 0.40
                            : bedPane.roomIsDetached
                            ? 0.24
                            : bedPane.roomIsFeature
                            ? 0.22
                            : bedPane.roomIsMain
                            ? 0.30
                            : 0.20
                        color:
                            root.bedControlMode
                            ? Colors.orange
                            : bedPane.roomGlow
                    }

                    Column {
                        anchors {
                            fill: parent
                            margins: 12
                        }

                        spacing: 8

                        Row {
                            width: parent.width
                            height: 32
                            spacing: 6

                            Column {
                                width: parent.width - 76
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 2

                                SectionLabel {
                                    width: parent.width
                                    text: "BED // LOCAL CHECKOUT"
                                    elide: Text.ElideRight
                                }

                                GohuText {
                                    width: parent.width
                                    text:
                                        floorService.bedLabel
                                        + (
                                            floorService.bedIsLive
                                            ? "  //  LIVE"
                                            : ""
                                          )
                                    font.pixelSize: 10
                                    color:
                                        floorService.bedIsLive
                                        ? Colors.orange
                                        : Colors.cyan
                                    elide: Text.ElideRight
                                }
                            }

                            Rectangle {
                                width: 32
                                height: 28
                                anchors.verticalCenter: parent.verticalCenter
                                color: bedPrevMouse.pressed ? Colors.orange : Colors.black
                                border.width: 1
                                border.color:
                                    bedPrevMouse.containsMouse
                                    ? Colors.orange
                                    : Colors.cyan
                                opacity: root.bedSwitchEnabled ? 1.0 : 0.42

                                GohuText {
                                    anchors.centerIn: parent
                                    text: "<"
                                    font.pixelSize: 12
                                    color:
                                        bedPrevMouse.pressed
                                        ? Colors.black
                                        : Colors.cyan
                                }

                                MouseArea {
                                    id: bedPrevMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    enabled: root.bedSwitchEnabled
                                    cursorShape:
                                        enabled
                                        ? Qt.PointingHandCursor
                                        : Qt.ArrowCursor
                                    onClicked: root.cycleBed(-1)
                                }
                            }

                            Rectangle {
                                width: 32
                                height: 28
                                anchors.verticalCenter: parent.verticalCenter
                                color: bedNextMouse.pressed ? Colors.orange : Colors.black
                                border.width: 1
                                border.color:
                                    bedNextMouse.containsMouse
                                    ? Colors.orange
                                    : Colors.cyan
                                opacity: root.bedSwitchEnabled ? 1.0 : 0.42

                                GohuText {
                                    anchors.centerIn: parent
                                    text: ">"
                                    font.pixelSize: 12
                                    color:
                                        bedNextMouse.pressed
                                        ? Colors.black
                                        : Colors.cyan
                                }

                                MouseArea {
                                    id: bedNextMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    enabled: root.bedSwitchEnabled
                                    cursorShape:
                                        enabled
                                        ? Qt.PointingHandCursor
                                        : Qt.ArrowCursor
                                    onClicked: root.cycleBed(1)
                                }
                            }
                        }

                        Row {
                            spacing: 8

                            MetaLabel {
                                width: 76
                                text: "PATH"
                            }

                            MetaValue {
                                width: bedPane.width - 108
                                text: floorService.bedPath || "NO LOCAL CHECKOUT"
                                elide: Text.ElideMiddle
                            }
                        }

                        Row {
                            spacing: 8

                            OrangeLabel {
                                width: 76
                                text: "ROOM"
                            }

                            GohuText {
                                width: bedPane.width - 108
                                text: patientService.branch
                                font.pixelSize: 11
                                color: bedPane.roomAccent
                                elide: Text.ElideRight

                                layer.enabled: true
                                layer.effect: DropShadow {
                                    radius: 7
                                    samples: 9
                                    opacity:
                                        bedPane.roomIsDetached
                                        ? 0.34
                                        : bedPane.roomIsFeature
                                        ? 0.20
                                        : bedPane.roomIsMain
                                        ? 0.44
                                        : 0.30
                                    color: bedPane.roomGlow
                                    transparentBorder: true
                                }
                            }
                        }

                        Row {
                            spacing: 8

                            MetaLabel {
                                width: 76
                                text: "PATIENT"
                            }

                            BlueValue {
                                width: bedPane.width - 108
                                text: patientService.head
                                elide: Text.ElideRight
                            }
                        }

                        Row {
                            spacing: 8

                            MetaLabel {
                                width: 76
                                text: "WORKTREE"
                            }

                            GohuText {
                                id: worktreeValue

                                readonly property bool cleanState:
                                    String(patientService.worktree || "")
                                        .trim()
                                        .toUpperCase() === "CLEAN"

                                width: bedPane.width - 108
                                text: patientService.worktree
                                font.pixelSize: 10
                                elide: Text.ElideRight
                                color: cleanState ? Colors.orange : Colors.white

                                layer.enabled: true
                                layer.effect: DropShadow {
                                    radius: worktreeValue.cleanState ? 9 : 7
                                    samples: worktreeValue.cleanState ? 13 : 9
                                    opacity: worktreeValue.cleanState ? 0.76 : 0.34
                                    color: worktreeValue.cleanState ? Colors.orange : Colors.cyan
                                    transparentBorder: true
                                }
                            }
                        }

                        Row {
                            spacing: 8

                            MetaLabel {
                                width: 76
                                text: "BEDS"
                            }

                            MetaValue {
                                width: bedPane.width - 108
                                text:
                                    floorService.bedCount > 0
                                    ? (
                                        String(floorService.selectedBedIndex + 1)
                                        + " / "
                                        + String(floorService.bedCount)
                                      )
                                    : "NONE"
                            }
                        }

                        Rectangle {
                            id: moveBedButton

                            readonly property bool enabledAction:
                                root.bedMoveEnabled
                            readonly property bool keyboardSelected:
                                root.bedControlMode
                            readonly property bool liveConfirm:
                                floorService.bedIsLive
                                && floorService.liveMoveArmed
                                && floorService.armedBedPath
                                   === floorService.bedPath
                                && floorService.armedRoomBranch
                                   === root.selectedRoomBranch

                            width: parent.width
                            height: 28

                            color:
                                moveBedMouse.pressed
                                ? Colors.orange
                                : liveConfirm
                                ? Colors.red
                                : Colors.black
                            border.width:
                                keyboardSelected || liveConfirm
                                ? 2 : 1
                            border.color:
                                keyboardSelected
                                ? Colors.orange
                                : liveConfirm
                                ? Colors.red
                                : root.bedAlreadyInSelectedRoom
                                ? Colors.orange
                                : moveBedMouse.containsMouse
                                ? Colors.orange
                                : Colors.cyan
                            opacity:
                                enabledAction
                                || root.bedAlreadyInSelectedRoom
                                || liveConfirm
                                ? 1.0
                                : 0.44

                            RectangularShadow {
                                anchors.fill: parent
                                spread: moveBedButton.liveConfirm ? 5 : 3
                                z: -1
                                opacity: moveBedButton.liveConfirm ? 0.46 : 0.20
                                color:
                                    moveBedButton.liveConfirm
                                    ? Colors.red
                                    : root.bedAlreadyInSelectedRoom
                                    ? Colors.orange
                                    : Colors.cyan
                            }

                            GohuText {
                                anchors.centerIn: parent
                                text:
                                    floorService.moveRunning
                                    ? "MOVING BED"
                                    : moveBedButton.liveConfirm
                                    ? "CONFIRM LIVE BED MOVE"
                                    : root.bedAlreadyInSelectedRoom
                                    ? "BED IS IN THIS ROOM"
                                    : root.selectedRoomBranch.length === 0
                                    ? "SELECT A ROOM"
                                    : !root.bedIsClean
                                    ? "BED DIRTY // COMMIT OR STASH"
                                    : "MOVE BED TO ROOM"
                                font.pixelSize: 9
                                color:
                                    moveBedMouse.pressed
                                    ? Colors.black
                                    : moveBedButton.liveConfirm
                                    ? Colors.white
                                    : root.bedAlreadyInSelectedRoom
                                    ? Colors.orange
                                    : Colors.cyan

                                layer.enabled: true
                                layer.effect: DropShadow {
                                    radius: moveBedButton.liveConfirm ? 9 : 5
                                    samples: moveBedButton.liveConfirm ? 13 : 7
                                    opacity: moveBedButton.liveConfirm ? 0.58 : 0.24
                                    color:
                                        moveBedButton.liveConfirm
                                        ? Colors.red
                                        : root.bedAlreadyInSelectedRoom
                                        ? Colors.orange
                                        : Colors.cyan
                                    transparentBorder: true
                                }
                            }

                            MouseArea {
                                id: moveBedMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: moveBedButton.enabledAction
                                cursorShape:
                                    enabled
                                    ? Qt.PointingHandCursor
                                    : Qt.ArrowCursor

                                onClicked: root.invokeMoveBed()
                            }
                        }

                        GohuText {
                            width: parent.width
                            text:
                                floorService.moveStatus.length > 0
                                ? floorService.moveStatus
                                : (
                                    root.selectedRoomBranch.length > 0
                                    && !root.bedAlreadyInSelectedRoom
                                    ? (
                                        floorService.bedBranch
                                        + "  →  "
                                        + root.selectedRoomBranch
                                      )
                                    : ""
                                  )
                            font.pixelSize: 8
                            color:
                                floorService.moveError.length > 0
                                ? Colors.red
                                : floorService.liveMoveArmed
                                ? Colors.red
                                : Colors.cyan
                            elide: Text.ElideRight
                            visible: text.length > 0
                        }
                    }
                }

                Rectangle {
                    id: roomPane

                    width: (parent.width - parent.spacing) / 2
                    height: parent.height

                    color: Colors.dark
                    border.width: 1
                    border.color:
                        root.selectedRoomTeam.length > 0
                        ? Colors.orange
                        : Colors.magenta

                    RectangularShadow {
                        anchors.fill: parent
                        spread: 4
                        z: -1
                        opacity:
                            root.selectedRoomTeam.length > 0
                            ? 0.30
                            : 0.18
                        color:
                            root.selectedRoomTeam.length > 0
                            ? Colors.orange
                            : Colors.magenta
                    }

                    Column {
                        anchors {
                            fill: parent
                            margins: 12
                        }

                        spacing: 8

                        Row {
                            width: parent.width
                            height: 28
                            spacing: 6

                            SectionLabel {
                                width: parent.width - 76
                                anchors.verticalCenter: parent.verticalCenter
                                text:
                                    root.selectedRoomTeam.length > 0
                                    ? "ROOM // " + root.selectedRoomTeam
                                    : "ROOM // NONE SELECTED"
                                elide: Text.ElideRight
                            }

                            Rectangle {
                                width: 32
                                height: 28
                                anchors.verticalCenter: parent.verticalCenter
                                color: roomUpMouse.pressed ? Colors.orange : Colors.black
                                border.width: 1
                                border.color:
                                    roomUpMouse.containsMouse
                                    ? Colors.orange
                                    : Colors.cyan
                                opacity:
                                    auditService.rooms.length > 0
                                    ? 1.0 : 0.42

                                GohuText {
                                    anchors.centerIn: parent
                                    text: "↑"
                                    font.pixelSize: 12
                                    color:
                                        roomUpMouse.pressed
                                        ? Colors.black
                                        : Colors.cyan
                                }

                                MouseArea {
                                    id: roomUpMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    enabled: auditService.rooms.length > 0
                                    cursorShape:
                                        enabled
                                        ? Qt.PointingHandCursor
                                        : Qt.ArrowCursor
                                    onClicked: root.cycleRoom(-1)
                                }
                            }

                            Rectangle {
                                width: 32
                                height: 28
                                anchors.verticalCenter: parent.verticalCenter
                                color: roomDownMouse.pressed ? Colors.orange : Colors.black
                                border.width: 1
                                border.color:
                                    roomDownMouse.containsMouse
                                    ? Colors.orange
                                    : Colors.cyan
                                opacity:
                                    auditService.rooms.length > 0
                                    ? 1.0 : 0.42

                                GohuText {
                                    anchors.centerIn: parent
                                    text: "↓"
                                    font.pixelSize: 12
                                    color:
                                        roomDownMouse.pressed
                                        ? Colors.black
                                        : Colors.cyan
                                }

                                MouseArea {
                                    id: roomDownMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    enabled: auditService.rooms.length > 0
                                    cursorShape:
                                        enabled
                                        ? Qt.PointingHandCursor
                                        : Qt.ArrowCursor
                                    onClicked: root.cycleRoom(1)
                                }
                            }
                        }

                        GohuText {
                            width: parent.width
                            text: {
                                const room = root.selectedRoomData || {};
                                return String(
                                    room.responsibility
                                    || "SELECT AN OPERATING ROOM"
                                );
                            }
                            font.pixelSize: 10
                            color: Colors.orange
                            elide: Text.ElideRight
                        }

                        Row {
                            spacing: 8

                            MetaLabel {
                                width: 66
                                text: "BRANCH"
                            }

                            CyanValue {
                                width: roomPane.width - 98
                                text: {
                                    const room = root.selectedRoomData || {};
                                    return String(room.branch || "NO DATA");
                                }
                                elide: Text.ElideRight
                            }
                        }

                        Row {
                            spacing: 8

                            MetaLabel {
                                width: 66
                                text: "LOCATION"
                            }

                            GohuText {
                                id: roomPresenceLabel
                                readonly property color presenceColor:
                                    roomPresenceService.running
                                    && !roomPresenceService.available
                                    ? Colors.orange
                                    : roomPresenceService.location === "MISSING"
                                    ? Colors.red
                                    : roomPresenceService.location === "LOCAL"
                                    ? Colors.blue
                                    : roomPresenceService.location === "REMOTE"
                                    ? Colors.magenta
                                    : roomPresenceService.syncState === "DIVERGED"
                                    ? Colors.magenta
                                    : roomPresenceService.syncState === "LOCAL_AHEAD"
                                    ? Colors.blue
                                    : roomPresenceService.syncState === "REMOTE_AHEAD"
                                    ? Colors.magenta
                                    : roomPresenceService.syncState === "SYNCED"
                                    ? Colors.orange
                                    : Colors.cyan

                                width: roomPane.width - 98
                                text: roomPresenceService.summary
                                font.pixelSize: 10
                                color: presenceColor
                                elide: Text.ElideRight

                                layer.enabled: true
                                layer.effect: DropShadow {
                                    radius: 6
                                    samples: 7
                                    opacity: 0.26
                                    color: roomPresenceLabel.presenceColor
                                    transparentBorder: true
                                }
                            }
                        }

                        Row {
                            spacing: 8

                            MetaLabel {
                                width: 66
                                text: "HEAD"
                            }

                            BlueValue {
                                width: roomPane.width - 98
                                text: {
                                    const room = root.selectedRoomData || {};
                                    const head = String(room.head || "");
                                    return head ? head.slice(0, 12) : "NO DATA";
                                }
                                elide: Text.ElideRight
                            }
                        }

                        Row {
                            spacing: 8

                            MetaLabel {
                                width: 66
                                text: "RELATION"
                            }

                            GohuText {
                                width: roomPane.width - 98
                                text: {
                                    const room = root.selectedRoomData || {};

                                    if (!root.selectedRoomTeam.length)
                                        return "WAITING";

                                    const state =
                                        String(room.state || "WAITING");
                                    const ahead = Number(room.ahead || 0);
                                    const behind = Number(room.behind || 0);

                                    return state
                                           + " // +" + ahead
                                           + " / -" + behind;
                                }
                                font.pixelSize: 10
                                color: Colors.magenta
                                elide: Text.ElideRight
                            }
                        }

                        Row {
                            spacing: 8

                            MetaLabel {
                                width: 66
                                text: "TOUCHED"
                            }

                            MetaValue {
                                width: roomPane.width - 98
                                text: {
                                    const room = root.selectedRoomData || {};
                                    return String(
                                        room.updated_at
                                        || "NO DATA"
                                    );
                                }
                                elide: Text.ElideRight
                            }
                        }


                        Row {
                            id: roomAiDock

                            readonly property bool stopVisible:
                                doctorRuntimeService.operating
                                || doctorRuntimeService.cancelling
                            readonly property int buttonCount:
                                stopVisible ? 4 : 3

                            width: parent.width
                            height: 26
                            spacing: 6

                            Repeater {
                                model: ["QUICK", "CHAT", "DOCTOR"]

                                Rectangle {
                                    id: roomAiButton

                                    required property string modelData
                                    readonly property bool selectedAction:
                                        (modelData === "QUICK"
                                            && root.operationsSurface === "quick")
                                        || (modelData === "CHAT"
                                            && root.operationsSurface === "chat")
                                        || (modelData === "DOCTOR"
                                            && root.operationsSurface === "doctor")
                                    readonly property bool enabledAction:
                                        root.selectedRoomTeam.length > 0
                                        && (
                                            modelData !== "QUICK"
                                            || roomChatView.activeSessionId.length > 0
                                        )
                                        && (
                                            modelData !== "CHAT"
                                            || floorService.bedPath.length > 0
                                        )
                                        && (
                                            modelData !== "STOP"
                                            || (
                                                doctorRuntimeService.operating
                                                && !doctorRuntimeService.cancelling
                                            )
                                        )

                                    width:
                                        (
                                            roomAiDock.width
                                            - roomAiDock.spacing
                                              * (roomAiDock.buttonCount - 1)
                                        ) / roomAiDock.buttonCount
                                    height: parent.height

                                    color:
                                        roomAiMouse.pressed
                                        ? Colors.orange
                                        : selectedAction
                                        ? Colors.magenta
                                        : Colors.black
                                    border.width: 1
                                    border.color:
                                        roomAiMouse.containsMouse
                                        ? Colors.orange
                                        : selectedAction
                                        ? Colors.magenta
                                        : modelData === "STOP"
                                        ? Colors.red
                                        : modelData === "DOCTOR"
                                        ? Colors.green
                                        : modelData === "CHAT"
                                        ? Colors.cyan
                                        : Colors.blue
                                    opacity:
                                        roomAiButton.enabledAction
                                        ? 1.0 : 0.42

                                    RectangularShadow {
                                        anchors.fill: parent
                                        z: -1
                                        spread: selectedAction ? 4 : 2
                                        opacity:
                                            roomAiButton.enabledAction
                                            ? selectedAction ? 0.40 : 0.18
                                            : 0.08
                                        color:
                                            modelData === "STOP"
                                            ? Colors.red
                                            : modelData === "DOCTOR"
                                            ? Colors.green
                                            : modelData === "CHAT"
                                            ? Colors.cyan
                                            : Colors.blue
                                    }

                                    GohuText {
                                        anchors.centerIn: parent
                                        text:
                                            roomAiButton.modelData === "DOCTOR"
                                            && root.selectedProviderId
                                            ? "DOCTOR // "
                                                + root.selectedProviderId
                                                    .toUpperCase()
                                            : roomAiButton.modelData === "QUICK"
                                            ? (
                                                "QUICK // "
                                                + doctorRuntimeService.displayStatus
                                              )
                                            : roomAiButton.modelData === "STOP"
                                            ? (
                                                doctorRuntimeService.cancelling
                                                ? "STOPPING"
                                                : "STOP"
                                              )
                                            : roomAiButton.modelData
                                        font.pixelSize: 8
                                        color:
                                            roomAiMouse.pressed
                                            ? Colors.black
                                            : roomAiButton.modelData === "STOP"
                                            ? Colors.red
                                            : roomAiButton.modelData === "DOCTOR"
                                            ? Colors.green
                                            : roomAiButton.modelData === "CHAT"
                                            ? Colors.cyan
                                            : Colors.blue
                                        elide: Text.ElideRight
                                    }

                                    MouseArea {
                                        id: roomAiMouse

                                        anchors.fill: parent
                                        hoverEnabled: true
                                        enabled: roomAiButton.enabledAction
                                        cursorShape:
                                            enabled
                                            ? Qt.PointingHandCursor
                                            : Qt.ArrowCursor

                                        onClicked: {
                                            if (roomAiButton.modelData === "QUICK") {
                                                root.openRoomQuick();
                                                return;
                                            }

                                            if (roomAiButton.modelData === "CHAT") {
                                                root.openRoomChat();
                                                return;
                                            }

                                            if (roomAiButton.modelData === "DOCTOR") {
                                                root.openRoomDoctor();
                                                return;
                                            }

                                            if (roomAiButton.modelData === "STOP")
                                                doctorRuntimeService.cancel("OPERATOR");
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                id: roomStopButton

                                visible: roomAiDock.stopVisible
                                width:
                                    (
                                        roomAiDock.width
                                        - roomAiDock.spacing
                                          * (roomAiDock.buttonCount - 1)
                                    ) / roomAiDock.buttonCount
                                height: parent.height
                                color:
                                    roomStopMouse.pressed
                                    ? Colors.red
                                    : Colors.black
                                border.width: 1
                                border.color: Colors.red
                                opacity:
                                    doctorRuntimeService.cancelling
                                    ? 0.55 : 1.0

                                RectangularShadow {
                                    anchors.fill: parent
                                    z: -1
                                    spread: 2
                                    opacity: 0.24
                                    color: Colors.red
                                }

                                GohuText {
                                    anchors.centerIn: parent
                                    text:
                                        doctorRuntimeService.cancelling
                                        ? "STOPPING"
                                        : "STOP"
                                    font.pixelSize: 8
                                    color: Colors.red
                                }

                                MouseArea {
                                    id: roomStopMouse

                                    anchors.fill: parent
                                    enabled:
                                        doctorRuntimeService.operating
                                        && !doctorRuntimeService.cancelling
                                    hoverEnabled: true
                                    cursorShape:
                                        enabled
                                        ? Qt.PointingHandCursor
                                        : Qt.ArrowCursor

                                    onClicked:
                                        doctorRuntimeService.cancel("OPERATOR")
                                }
                            }
                        }

                        Row {
                            id: roomInspectActions

                            width: parent.width
                            height: 24
                            spacing: 6

                            Repeater {
                                model: ["STATUS", "DIFF", "LOG"]

                                Rectangle {
                                    id: roomInspectButton

                                    required property string modelData
                                    readonly property bool selectedAction:
                                        roomService.action === modelData
                                    readonly property bool keyboardSelected:
                                        root.roomControlMode
                                        && root.roomControlAction === modelData
                                    readonly property bool enabledAction:
                                        root.selectedRoomTeam.length > 0
                                        && !roomService.running
                                        && !roomService.rehearsing
                                        && !roomService.integrating
                                        && !roomService.postOpRunning
                                        && !roomService.armed

                                    width:
                                        (
                                            roomInspectActions.width
                                            - roomInspectActions.spacing * 2
                                        ) / 3
                                    height: parent.height

                                    color:
                                        roomInspectMouse.pressed
                                        ? Colors.orange
                                        : selectedAction
                                        ? Colors.magenta
                                        : Colors.black
                                    border.width: keyboardSelected ? 2 : 1
                                    border.color:
                                        keyboardSelected
                                        ? Colors.orange
                                        : roomInspectMouse.containsMouse
                                        ? Colors.orange
                                        : selectedAction
                                        ? Colors.magenta
                                        : Colors.cyan
                                    opacity: enabledAction ? 1.0 : 0.48

                                    GohuText {
                                        anchors.centerIn: parent
                                        text:
                                            roomService.running
                                            && roomService.action
                                               === roomInspectButton.modelData
                                            ? "READING"
                                            : roomInspectButton.modelData
                                        font.pixelSize: 9
                                        color:
                                            roomInspectMouse.pressed
                                            ? Colors.black
                                            : roomInspectButton.keyboardSelected
                                            ? Colors.orange
                                            : Colors.cyan
                                    }

                                    MouseArea {
                                        id: roomInspectMouse

                                        anchors.fill: parent
                                        hoverEnabled: true
                                        enabled: roomInspectButton.enabledAction
                                        cursorShape:
                                            enabled
                                            ? Qt.PointingHandCursor
                                            : Qt.ArrowCursor

                                        onClicked:
                                            roomService.runInspection(
                                                roomInspectButton.modelData
                                                    .toLowerCase()
                                            )
                                    }
                                }
                            }
                        }

                        Row {
                            id: roomOperationActions

                            width: parent.width
                            height: 24
                            spacing: 6

                            Repeater {
                                model: ["REFRESH", "LAZYGIT", "PREPARE"]

                                Rectangle {
                                    id: roomOperationButton

                                    required property string modelData
                                    readonly property bool keyboardSelected:
                                        root.roomControlMode
                                        && root.roomControlAction === modelData
                                    readonly property bool enabledAction:
                                        root.selectedRoomTeam.length > 0
                                        && !roomService.running
                                        && !roomService.rehearsing
                                        && !roomService.integrating
                                        && !roomService.postOpRunning
                                        && !roomService.armed

                                    width:
                                        (
                                            roomOperationActions.width
                                            - roomOperationActions.spacing * 2
                                        ) / 3
                                    height: parent.height

                                    color:
                                        roomOperationMouse.pressed
                                        ? Colors.orange
                                        : roomService.action === modelData
                                        ? Colors.magenta
                                        : Colors.black
                                    border.width: keyboardSelected ? 2 : 1
                                    border.color:
                                        keyboardSelected
                                        ? Colors.orange
                                        : roomOperationMouse.containsMouse
                                        ? Colors.orange
                                        : modelData === "PREPARE"
                                          && roomService.action === "PREPARE"
                                        ? Colors.magenta
                                        : Colors.cyan
                                    opacity: enabledAction ? 1.0 : 0.48

                                    GohuText {
                                        anchors.centerIn: parent
                                        text:
                                            roomService.running
                                            && roomService.action
                                               === roomOperationButton.modelData
                                            ? "READING"
                                            : roomOperationButton.modelData
                                        font.pixelSize: 8
                                        color:
                                            roomOperationMouse.pressed
                                            ? Colors.black
                                            : roomOperationButton.keyboardSelected
                                            ? Colors.orange
                                            : Colors.cyan
                                    }

                                    MouseArea {
                                        id: roomOperationMouse

                                        anchors.fill: parent
                                        hoverEnabled: true
                                        enabled: roomOperationButton.enabledAction
                                        cursorShape:
                                            enabled
                                            ? Qt.PointingHandCursor
                                            : Qt.ArrowCursor

                                        onClicked: {
                                            if (roomOperationButton.modelData
                                                    === "REFRESH") {
                                                patientService.refresh();
                                                auditService.runAudit();
                                                roomService.runInspection(
                                                    "status"
                                                );
                                                return;
                                            }

                                            if (roomOperationButton.modelData
                                                    === "LAZYGIT") {
                                                roomService.launchLazygit();
                                                return;
                                            }

                                            certificationCoordinator.prepare();
                                        }
                                    }
                                }
                            }
                        }

                        Rectangle {
                            id: rehearseButton

                            readonly property bool keyboardSelected:
                                root.roomControlMode
                                && root.roomControlAction === "REHEARSE"
                            readonly property bool enabledAction:
                                roomService.canRehearse
                                && !roomService.running
                                && !roomService.rehearsing
                                && !roomService.integrating
                                && !roomService.postOpRunning
                                && !roomService.armed

                            width: parent.width
                            height: 24

                            color:
                                rehearseMouse.pressed
                                ? Colors.orange
                                : roomService.rehearsing
                                ? Colors.magenta
                                : Colors.black
                            border.width:
                                keyboardSelected
                                || roomService.rehearsalStatus.length > 0
                                ? 2 : 1
                            border.color:
                                keyboardSelected
                                ? Colors.orange
                                : roomService.rehearsalStatus === "CONFLICTS"
                                ? Colors.red
                                : roomService.rehearsalStatus === "CLEAN_MERGE"
                                ? Colors.orange
                                : rehearseMouse.containsMouse
                                ? Colors.orange
                                : Colors.cyan
                            opacity:
                                enabledAction
                                || roomService.rehearsing
                                || roomService.rehearsalStatus.length > 0
                                ? 1.0 : 0.42

                            RectangularShadow {
                                anchors.fill: parent
                                spread:
                                    roomService.rehearsalStatus.length > 0
                                    ? 4 : 2
                                z: -1
                                opacity:
                                    roomService.rehearsalStatus.length > 0
                                    ? 0.34 : 0.12
                                color:
                                    roomService.rehearsalStatus === "CONFLICTS"
                                    ? Colors.red
                                    : roomService.rehearsalStatus === "CLEAN_MERGE"
                                    ? Colors.orange
                                    : Colors.cyan
                            }

                            GohuText {
                                anchors.centerIn: parent
                                text:
                                    roomService.rehearsing
                                    ? "REHEARSING // ISOLATED"
                                    : roomService.rehearsalStatus === "CONFLICTS"
                                    ? "REHEARSE // CONFLICTS"
                                    : roomService.rehearsalStatus === "CLEAN_MERGE"
                                    ? "REHEARSE // CLEAN MERGE"
                                    : "REHEARSE MERGE"
                                font.pixelSize: 9
                                color:
                                    rehearseMouse.pressed
                                    ? Colors.black
                                    : roomService.rehearsalStatus === "CONFLICTS"
                                    ? Colors.red
                                    : roomService.rehearsalStatus === "CLEAN_MERGE"
                                    ? Colors.orange
                                    : Colors.cyan
                            }

                            MouseArea {
                                id: rehearseMouse

                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: rehearseButton.enabledAction
                                cursorShape:
                                    enabled
                                    ? Qt.PointingHandCursor
                                    : Qt.ArrowCursor

                                onClicked: certificationCoordinator.rehearse()
                            }
                        }

                        Row {
                            id: integrationGateActions

                            width: parent.width
                            height: 24
                            spacing: 6

                            Rectangle {
                                id: armButton

                                readonly property bool keyboardSelected:
                                    root.roomControlMode
                                    && root.roomControlAction === "ARM"
                                readonly property string gateState:
                                    certificationCoordinator.state
                                readonly property bool rehearsalReady:
                                    roomService.integrationMode !== "DIVERGED"
                                    || roomService.rehearsalStatus === "CLEAN_MERGE"
                                readonly property bool enabledAction:
                                    !roomService.running
                                    && !roomService.rehearsing
                                    && !roomService.integrating
                                    && !roomService.postOpRunning
                                    && (
                                        (
                                            gateState === "CANDIDATE"
                                            && rehearsalReady
                                            && certificationCoordinator.canRequestVerification
                                        )
                                        || (
                                            gateState === "VERIFIED"
                                            && certificationCoordinator.canCertify
                                        )
                                        || (
                                            gateState === "CERTIFIED"
                                            && certificationCoordinator.canArm
                                        )
                                    )

                                width:
                                    (
                                        integrationGateActions.width
                                        - integrationGateActions.spacing
                                    ) / 2
                                height: parent.height

                                color:
                                    armMouse.pressed
                                    ? Colors.orange
                                    : roomService.armed
                                    ? Colors.orange
                                    : gateState === "VERIFIED"
                                      || gateState === "CERTIFIED"
                                    ? Colors.magenta
                                    : Colors.black
                                border.width:
                                    keyboardSelected
                                    || roomService.armed
                                    || gateState === "VERIFIED"
                                    || gateState === "CERTIFIED"
                                    ? 2 : 1
                                border.color:
                                    keyboardSelected
                                    ? Colors.orange
                                    : roomService.armed
                                    ? Colors.orange
                                    : gateState === "VERIFIED"
                                      || gateState === "CERTIFIED"
                                    ? Colors.magenta
                                    : armMouse.containsMouse
                                    ? Colors.orange
                                    : Colors.cyan
                                opacity:
                                    enabledAction
                                    || roomService.armed
                                    || gateState === "VERIFIED"
                                    || gateState === "CERTIFIED"
                                    ? 1.0 : 0.42

                                RectangularShadow {
                                    anchors.fill: parent
                                    spread:
                                        roomService.armed
                                        || armButton.gateState === "VERIFIED"
                                        || armButton.gateState === "CERTIFIED"
                                        ? 4 : 2
                                    z: -1
                                    opacity:
                                        roomService.armed
                                        || armButton.gateState === "VERIFIED"
                                        || armButton.gateState === "CERTIFIED"
                                        ? 0.38 : 0.14
                                    color:
                                        roomService.armed
                                        ? Colors.orange
                                        : armButton.gateState === "VERIFIED"
                                          || armButton.gateState === "CERTIFIED"
                                        ? Colors.magenta
                                        : Colors.cyan
                                }

                                GohuText {
                                    anchors.centerIn: parent
                                    text:
                                        roomService.armed
                                        ? (
                                            roomService.armedMode === "MERGE"
                                            ? "MERGE ARMED"
                                            : "ARMED"
                                          )
                                        : armButton.gateState === "CANDIDATE"
                                        ? (
                                            gitEvidenceProvider.requestBusy
                                            ? "VERIFYING"
                                            : "VERIFY"
                                          )
                                        : armButton.gateState === "VERIFIED"
                                        ? "CERTIFY"
                                        : armButton.gateState === "CERTIFIED"
                                        ? (
                                            roomService.canArmMerge
                                            ? "ARM MERGE"
                                            : "ARM"
                                          )
                                        : "ARM"
                                    font.pixelSize: 9
                                    color:
                                        roomService.armed
                                        ? Colors.black
                                        : armButton.gateState === "VERIFIED"
                                          || armButton.gateState === "CERTIFIED"
                                        ? Colors.magenta
                                        : Colors.cyan
                                }

                                MouseArea {
                                    id: armMouse

                                    anchors.fill: parent
                                    hoverEnabled: true
                                    enabled:
                                        armButton.enabledAction
                                        && !roomService.armed
                                    cursorShape:
                                        enabled
                                        ? Qt.PointingHandCursor
                                        : Qt.ArrowCursor

                                    onClicked: {
                                        if (armButton.gateState === "CANDIDATE") {
                                            certificationCoordinator.requestVerification("");
                                            return;
                                        }

                                        if (armButton.gateState === "VERIFIED") {
                                            certificationCoordinator.certify();
                                            return;
                                        }

                                        if (armButton.gateState === "CERTIFIED")
                                            certificationCoordinator.arm();
                                    }
                                }
                            }

                            Rectangle {
                                id: integrateButton

                                readonly property bool keyboardSelected:
                                    root.roomControlMode
                                    && root.roomControlAction === "INTEGRATE"
                                readonly property bool enabledAction:
                                    roomService.armed
                                    && certificationCoordinator.canIntegrate
                                    && !roomService.running
                                    && !roomService.rehearsing
                                    && !roomService.integrating
                                    && !roomService.postOpRunning

                                width:
                                    (
                                        integrationGateActions.width
                                        - integrationGateActions.spacing
                                    ) / 2
                                height: parent.height

                                color:
                                    integrateMouse.pressed
                                    ? Colors.orange
                                    : roomService.integrating
                                    ? Colors.magenta
                                    : Colors.black
                                border.width:
                                    keyboardSelected
                                    || roomService.armed
                                    ? 2 : 1
                                border.color:
                                    keyboardSelected
                                    ? Colors.orange
                                    : roomService.armed
                                    ? Colors.red
                                    : Colors.cyan
                                opacity: enabledAction
                                         || roomService.integrating
                                         ? 1.0 : 0.42

                                RectangularShadow {
                                    anchors.fill: parent
                                    spread: roomService.armed ? 4 : 2
                                    z: -1
                                    opacity: roomService.armed ? 0.34 : 0.12
                                    color:
                                        roomService.armed
                                        ? Colors.red
                                        : Colors.cyan
                                }

                                GohuText {
                                    anchors.centerIn: parent
                                    text:
                                        roomService.postOpRunning
                                        ? "POST-OP"
                                        : roomService.integrating
                                        ? "VERIFYING"
                                        : roomService.armedMode === "MERGE"
                                        ? "MERGE"
                                        : "INTEGRATE"
                                    font.pixelSize: 9
                                    color:
                                        integrateMouse.pressed
                                        ? Colors.black
                                        : roomService.armed
                                        ? Colors.red
                                        : Colors.cyan
                                }

                                MouseArea {
                                    id: integrateMouse

                                    anchors.fill: parent
                                    hoverEnabled: true
                                    enabled: integrateButton.enabledAction
                                    cursorShape:
                                        enabled
                                        ? Qt.PointingHandCursor
                                        : Qt.ArrowCursor

                                    onClicked: certificationCoordinator.integrate()
                                }
                            }
                        }

                        GohuText {
                            width: parent.width
                            text:
                                certificationCoordinator.state !== "IDLE"
                                ? "CERT // "
                                  + certificationCoordinator.state
                                  + " // "
                                  + (
                                      certificationCoordinator.lastError
                                      ? certificationCoordinator.lastError
                                      : roomService.summary
                                    )
                                  + " // EVIDENCE "
                                  + certificationCoordinator
                                        .evidenceDiagnosticState
                                : roomService.summary
                            font.pixelSize: 9
                            color:
                                certificationCoordinator.lastError
                                || roomService.lastError
                                || certificationCoordinator
                                      .evidenceDiagnosticState === "MISMATCH"
                                || certificationCoordinator
                                      .evidenceDiagnosticState === "ERROR"
                                ? Colors.red
                                : certificationCoordinator
                                      .evidenceDiagnosticState === "ATTENTION"
                                ? Colors.orange
                                : roomService.postOpStatus === "POST_OP_CLEAN"
                                ? Colors.cyan
                                : roomService.postOpRunning
                                ? Colors.orange
                                : roomService.armed
                                ? Colors.orange
                                : roomService.integrationMode === "DIVERGED"
                                ? Colors.magenta
                                : roomService.integrationMode === "FAST_FORWARD"
                                ? Colors.orange
                                : roomService.available
                                ? Colors.cyan
                                : Colors.magenta
                            elide: Text.ElideRight
                        }

                        GohuText {
                            width: parent.width
                            visible: roomService.rehearsalDetail.length > 0
                            text: roomService.rehearsalDetail
                            font.pixelSize: 8
                            color:
                                roomService.rehearsalStatus === "CONFLICTS"
                                ? Colors.red
                                : Colors.orange
                            elide: Text.ElideRight
                        }

                        GohuText {
                            width: parent.width
                            visible: roomService.postOpDetail.length > 0
                            text: roomService.postOpDetail
                            font.pixelSize: 8
                            color: Colors.cyan
                            elide: Text.ElideRight
                        }
                    }
                }
            }

            // ===== OPERATING ROOMS ==============================

            Row {
                visible: !root.operationsOpen
                width: parent.width
                height: 22
                spacing: 8

                SectionLabel {
                    width: parent.width - (root.workforceRosterVisible ? 239 : 143)
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.workforceRosterVisible
                        ? "WORKERS // " + root.workforceShownRows.length
                            + "/" + root.workforceRosterRows.length
                            + "  ATTN ALL // " + root.workforceAttentionCount
                        : "OPERATING ROOMS // GIT"
                    elide: Text.ElideRight
                }
                Rectangle {
                    width: root.workforceRosterVisible ? 88 : 0
                    height: 22
                    visible: root.workforceRosterVisible
                    color: managerToggleMouse.pressed ? Colors.magenta : Colors.black
                    border.width: 1
                    border.color: root.workforceManagerExpanded ? Colors.magenta : Colors.cyan
                    GohuText {
                        anchors.centerIn: parent
                        text: root.workforceManagerExpanded ? "CLOSE MGR" : "MANAGE +"
                        font.pixelSize: 9
                        color: managerToggleMouse.pressed ? Colors.black : Colors.cyan
                    }
                    MouseArea {
                        id: managerToggleMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.workforceManagerExpanded = !root.workforceManagerExpanded;
                            if (root.workforceManagerExpanded) {
                                responsibilityService.refreshDurableGraph();
                                if (!doctorService.refreshing)
                                    doctorService.refresh();
                            }
                        }
                    }
                }
                Rectangle {
                    width: 135
                    height: 22
                    color: rosterToggleMouse.pressed ? Colors.orange : Colors.black
                    border.width: 1
                    border.color: root.workforceRosterVisible ? Colors.magenta : Colors.cyan

                    GohuText {
                        anchors.centerIn: parent
                        text: root.workforceRosterVisible ? "SHOW BRANCHES" : "SHOW WORKERS"
                        font.pixelSize: 9
                        color: rosterToggleMouse.pressed ? Colors.black : Colors.cyan
                    }
                    MouseArea {
                        id: rosterToggleMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.setWorkforceRosterVisible(
                            !root.workforceRosterVisible
                        )
                    }
                }
            }

            Rectangle {
                visible: !root.operationsOpen
                width: parent.width
                height: 2
                color: Colors.magenta

                RectangularShadow {
                    anchors.fill: parent
                    spread: 3
                    z: -1
                    opacity: 0.34
                    color: Colors.magenta
                }
            }


        }

        // Only the operating-room selector/detail surface scrolls.
        Flickable {
            id: hospitalScroll

            visible: !root.operationsOpen

            anchors {
                top: fixedTop.bottom
                bottom: actionBay.top
                left: parent.left
                right: parent.right
                topMargin: 8
                bottomMargin: 10
                leftMargin: 62
                rightMargin: 18
            }

            clip: true
            contentWidth: width
            contentHeight: scrollContent.height
            boundsBehavior: Flickable.StopAtBounds
            flickDeceleration: 1800

            Column {
                id: scrollContent

                width: hospitalScroll.width
                spacing: 12

            Column {
                id: roomsColumn

                width: parent.width
                spacing: 7

                // Operator-only filters: never modify PX, worker identity, or jobs.
                Row {
                    visible: root.workforceRosterVisible
                    width: parent.width
                    height: visible ? 29 : 0
                    spacing: 6

                    Repeater {
                        model: [
                            { key: "ACTIVE", label: "ACTIVE WORK" },
                            { key: "STAGED", label: "STAGED" },
                            { key: "HISTORY", label: "HISTORY / UNSTAFFED" },
                            { key: "ALL", label: "ALL ROOMS" }
                        ]
                        Rectangle {
                            required property var modelData
                            readonly property bool selectedView:
                                root.workforceRosterView === modelData.key
                            width: (roomsColumn.width - 18) / 4
                            height: 29
                            color: selectedView ? Colors.yellow : Colors.black
                            border.width: selectedView ? 2 : 1
                            border.color: selectedView ? Colors.magenta : Colors.cyan

                            GohuText {
                                anchors.fill: parent
                                anchors.leftMargin: 4
                                anchors.rightMargin: 4
                                text: modelData.label + " // "
                                    + String(root.workforceViewCounts[modelData.key] || 0)
                                font.pixelSize: 9
                                color: parent.selectedView ? Colors.magenta : Colors.cyan
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                elide: Text.ElideRight
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.workforceRosterView = modelData.key;
                                    hospitalScroll.contentY = 0;
                                }
                            }
                        }
                    }
                }

                GohuText {
                    width: parent.width
                    visible: root.workforceRosterVisible
                    height: visible ? implicitHeight : 0
                    text: "PX ASSIGNMENT STATUS ONLY // NOT VERIFIED LIVE AI"
                        + " // EMPTY/HISTORICAL ROOMS ARE PRESERVED"
                    font.pixelSize: 9
                    color: Colors.blue
                    elide: Text.ElideRight
                }

                GohuText {
                    width: parent.width
                    visible: root.workforceRosterVisible
                        && responsibilityService.graphError.length > 0
                    text: "PX REGISTRY REFRESH ERROR // "
                        + responsibilityService.graphError
                        + " // DISPLAY MAY BE STALE"
                    font.pixelSize: 9
                    color: Colors.red
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    height: visible ? implicitHeight : 0
                }

                GohuText {
                    width: parent.width
                    height: root.workforceRosterVisible ? 26 : 0
                    visible: root.workforceRosterVisible
                    text: "PX REGISTRY // LINK GAPS "
                        + root.workforceConnectionGaps
                        + " // NOT BROWSER CHATGPT TABS"
                    font.pixelSize: 9
                    color: Colors.cyan
                    elide: Text.ElideRight
                }

                HospitalWorkforceManagerView {
                    id: inlineWorkforceManager
                    registryReloadRoutes: root.hospitalRegistryReloadRoutes(false)
                    width: parent.width
                    active: root.menuOpen && root.workforceRosterVisible
                        && root.workforceManagerExpanded
                    doctorService: doctorService
                    providerService: providerService
                    speechInputService: workforceSpeechInputService
                    otherVoiceBusy: root.receptionistVoiceBusy
                        || intercomSpeechInputService.busy
                        || workforceSpeechInputService.cherryEpoch>0
                    rooms: responsibilityService.durableRooms
                    sessions: responsibilityService.durableSessions
                    knownBeds: floorService.allBeds
                    bedsDiscovering: floorService.discovering
                    bedDiscoveryError: floorService.lastError
                    roomsLoaded: responsibilityService.roomsLoaded
                    sessionsLoaded: responsibilityService.sessionsLoaded
                    registryError: responsibilityService.graphError
                    registryBusy: responsibilityService.graphLoading
                        || doctorService.refreshing
                    // Prefer the active Git Floor's origin, available before
                    // the asynchronous Patient refresh; preserve Patient fallback.
                    suggestedRepository: githubService.repoSlug
                        || patientService.repository
                    onDiscoverBedsRequested: {
                        // Only refresh the existing read-only Git floor scan.
                        // No branch switch, worktree creation or Room mutation.
                        if (!floorService.discovering)
                            floorService.discover();
                    }
                    onRosterRefreshRequested: {
                        if (!responsibilityService.graphLoading)
                            responsibilityService.refreshDurableGraph();
                        if (!doctorService.refreshing)
                            doctorService.refresh();
                    }
                    // Route only to the existing nested Room inspector; this
                    // is navigation, not a staffing or Session mutation.
                    onOpenRoomRequested: function(roomId, selection) {
                        const row = root.workforceRosterRows.filter(function(r) {
                            return String((r || {}).roomId || "") === String(roomId || "");
                        })[0] || null;
                        const proposed = selection || {};
                        const valid = !!row && String(proposed.roomId || "")
                            === String(roomId || "")
                            && !!String(proposed.assignmentId || "")
                            && !!String(proposed.doctorId || "")
                            && !!String(proposed.providerId || "");
                        root.rosterFocusedStaffingSelection = valid ? proposed : ({});
                        if (row) {
                            if (!root.openRosterSession(row,
                                    valid ? "attachPreview" : "connections"))
                                inlineWorkforceManager.outcome =
                                    "OPEN ROOM HOLD // NESTED ROOM ROUTE REFUSED";
                        } else {
                            inlineWorkforceManager.outcome =
                                "OPEN ROOM HOLD // ROOM IS NOT IN VERIFIED ROSTER";
                        }
                    }
                }

                Repeater {
                    model: root.workforceRosterVisible
                        ? root.workforceShownRows : []
                    WorkforceRosterRow {
                        rosterData: modelData
                    }
                }

                GohuText {
                    width: parent.width
                    height: 64
                    visible: root.workforceRosterVisible
                        && root.workforceShownRows.length === 0
                    text: responsibilityService.graphError
                        || (responsibilityService.graphLoading
                            ? "READING REGISTERED HOSPITAL ROOMS..."
                            : root.workforceRosterRows.length === 0
                              ? "NO REGISTERED PX ROOMS // SHOW BRANCHES FOR GIT DISCOVERY"
                              : root.workforceRosterView === "ACTIVE"
                                ? "NO RECORDED ACTIVE ASSIGNMENTS // VIEW STAGED OR HISTORY"
                                : root.workforceRosterView === "STAGED"
                                  ? "NO STAGED ASSIGNMENTS // VIEW HISTORY / UNSTAFFED"
                                  : "NO ROOMS IN THIS VIEW // ALL ROOMS REMAIN PRESERVED")
                    font.pixelSize: 10
                    color: responsibilityService.graphError ? Colors.red : Colors.orange
                    wrapMode: Text.Wrap
                }

                GohuText {
                    width: parent.width
                    visible: !root.workforceRosterVisible
                        && (auditService.rooms || []).length === 0
                    height: visible ? 64 : 0
                    text: floorService.discovering
                        ? "DISCOVERING LOCAL FLOORS // GIT ROOMS WILL LOAD AFTERWARD"
                        : !floorService.floorId
                        ? "NO LOCAL FLOOR DETECTED // USE LOCAL REFRESH"
                        : auditService.running
                        ? "READING GIT OPERATING ROOMS // PLEASE CHECK AUDIT STATUS"
                        : auditService.lastError
                        ? "ROOM AUDIT FAILED // " + auditService.lastError
                            + " // USE AUDIT TO RETRY"
                        : !auditService.repository
                        ? "GIT REPOSITORY NOT RESOLVED // CHECK FLOOR SELECTION"
                        : auditService.available
                        ? "NO GIT OPERATING ROOMS RETURNED // SHOW WORKERS"
                        : root.openAuditPending
                        ? "WAITING FOR FLOOR / GIT AUDIT // NO ROOMS LOADED YET"
                        : "GIT ROOM LIST NOT LOADED // PRESS AUDIT OR SHOW WORKERS"
                    font.pixelSize: 10
                    color: auditService.lastError ? Colors.red : Colors.orange
                    wrapMode: Text.Wrap
                    maximumLineCount: 4
                    elide: Text.ElideRight
                }

                Repeater {
                    model: root.workforceRosterVisible ? [] : auditService.rooms

                    RoomRow {
                        team: String(
                            modelData.team
                            || modelData.branch
                            || ""
                        )

                        responsibility: String(
                            modelData.responsibility
                            || "AUTO DISCOVERED"
                        )
                    }
                }
            }


            }
        }
        // Only the WORKERS list exposes this operator-facing editor.
        // No session turn or mutation of technical Room identity is possible.
        Rectangle {
            id: rosterNameEditor
            z: 850
            visible: !root.operationsOpen && root.workforceRosterVisible
                && root.rosterEditingRoomId.length > 0
            anchors.fill: hospitalScroll
            color: Colors.dark
            border.width: 2
            border.color: Colors.magenta
            clip: true

            Column {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 6

                Row {
                    width: parent.width
                    height: 26
                    spacing: 8
                    SectionLabel {
                        width: parent.width - 85
                        text: "WORKFORCE // EDIT DISPLAY NAMES"
                        elide: Text.ElideRight
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    HospitalActionButton {
                        height: 24
                        width: 74
                        label: "CLOSE"
                        compactIcon: "X"
                        accent: Colors.red
                        enabledAction: !roomNameService.saving && !doctorNameService.saving && !doctorService.saving
                        onTriggered: root.closeRosterIdentityEditor()
                    }
                }

                GohuText {
                    width: parent.width
                    height: 14
                    text: "ROOM ID // " + root.rosterEditingRoomId
                        + "  //  TECHNICAL ID UNCHANGED"
                    font.pixelSize: 9
                    color: Colors.cyan
                    elide: Text.ElideMiddle
                }

                Row {
                    width: parent.width
                    height: 28
                    spacing: 8
                    MetaLabel {
                        width: 88
                        text: "ROOM NAME"
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Rectangle {
                        width: parent.width - 96
                        height: parent.height
                        color: Colors.black
                        border.width: 1
                        border.color: Colors.magenta
                        TextInput {
                            id: rosterRoomNameField
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            font.family: "GohuFont 11 Nerd Font Mono"
                            font.pixelSize: 11
                            color: Colors.white
                            selectionColor: Colors.magenta
                            selectByMouse: true
                            maximumLength: 96
                            verticalAlignment: TextInput.AlignVCenter
                            clip: true
                        }
                    }
                }

                Row {
                    width: parent.width
                    height: 28
                    spacing: 8
                    MetaLabel {
                        width: 88
                        text: "DOCTOR NAME"
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Rectangle {
                        width: parent.width - 96
                        height: parent.height
                        color: Colors.black
                        border.width: 1
                        border.color: Colors.cyan
                        opacity: root.rosterEditingDoctorId ? 1 : 0.4
                        TextInput {
                            id: rosterDoctorNameField
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            font.family: "GohuFont 11 Nerd Font Mono"
                            font.pixelSize: 11
                            color: Colors.white
                            selectionColor: Colors.magenta
                            selectByMouse: true
                            maximumLength: 96
                            enabled: !!root.rosterEditingDoctorId
                            verticalAlignment: TextInput.AlignVCenter
                            clip: true
                        }
                    }
                }

                Row {
                    width: parent.width
                    height: 30
                    spacing: 8
                    HospitalActionButton {
                        width: (parent.width - 8) / 2
                        height: 28
                        compactIcon: "✓"
                        label: roomNameService.saving ? "SAVING ROOM" : "SAVE ROOM"
                        accent: Colors.green
                        enabledAction: !roomNameService.saving && !doctorNameService.saving && !doctorService.saving
                        onTriggered: root.saveRosterRoomName()
                    }
                    HospitalActionButton {
                        width: (parent.width - 8) / 2
                        height: 28
                        compactIcon: "✓"
                        label: doctorNameService.saving ? "SAVING DOCTOR" : "SAVE DOCTOR"
                        accent: Colors.cyan
                        enabledAction: !!root.rosterEditingDoctorId
                            && !roomNameService.saving && !doctorNameService.saving && !doctorService.saving
                        onTriggered: root.saveRosterDoctorName()
                    }
                }

                GohuText {
                    width: parent.width
                    height: 36
                    text: roomNameService.lastError
                        || doctorNameService.lastError
                        || doctorService.lastError
                        || root.rosterIdentityMessage
                        || "EMPTY NAME RESETS TO TECHNICAL LABEL // IDS AND STAFF ROLES UNCHANGED"
                    font.pixelSize: 9
                    color: roomNameService.lastError || doctorNameService.lastError
                        || doctorService.lastError
                        ? Colors.red : Colors.orange
                    wrapMode: Text.Wrap
                    maximumLineCount: 3
                    elide: Text.ElideRight
                }
            }
        }

        NeonScrollBar {
            flickable: hospitalScroll
            handleStyle: "star"
            visible: hospitalScroll.visible && scrollable
        }

        MouseArea {
            id: phoneMenuShield

            x: 0
            y:
                hospitalChromeFrame.managedBodyHost
                ? hospitalChromeFrame.managedBodyHost.y : 63
            width: parent.width
            height: Math.max(0, parent.height - y)
            visible:
                root.phoneMenuOpen
                || root.intercomMenuOpen
            z: 1180
            acceptedButtons: Qt.AllButtons
            hoverEnabled: true

            onClicked: {
                root.phoneMenuOpen = false;
                root.intercomMenuOpen = false;
                root.intercomTyping = false;
                keyboardFocusAnchor.forceActiveFocus();
            }

            onWheel: function(wheel) {
                wheel.accepted = true;
            }
        }

        HospitalIntercomMenu {
            id: intercomDropdown

            visible: root.intercomMenuOpen
            z: 1200

            registryService: specialistRegistryService
            intercomService: intercomService
            speechInputService: intercomSpeechInputService
            workingDirectory: floorService.bedPath
            floorLabel: floorService.floorLabel
            roomLabel:
                root.selectedRoomTeam
                ? root.selectedRoomTeam
                : "NO ROOM"

            x:
                Math.max(0, Math.min(frame.width - width,
                    intercomButton.mapToItem(parent, intercomButton.width, 0).x - width))
            y:
                intercomButton.mapToItem(parent, 0, intercomButton.height).y + 6

            onTypingChanged: function(active) {
                root.intercomTyping = active;

                if (!active
                        && root.menuOpen
                        && root.keyboardActive)
                    keyboardFocusAnchor.forceActiveFocus();
            }
        }

        HospitalPhoneMenu {
            id: phoneDropdown

            visible: root.phoneMenuOpen
            z: 1200

            registryService: specialistRegistryService
            phoneService: phoneService
            workingDirectory: floorService.bedPath

            x:
                Math.max(0, Math.min(frame.width - width,
                    phoneButton.mapToItem(parent, phoneButton.width, 0).x - width))
            y:
                phoneButton.mapToItem(parent, 0, phoneButton.height).y + 6

            onCallLaunched:
                root.phoneMenuOpen = false
        }

        Rectangle {
            id: roomQuickView

            z: 700
            visible: root.operationsSurface === "quick"

            anchors {
                left: parent.left
                right: parent.right
                top: fixedTop.bottom
                bottom: actionBay.top
                leftMargin: 18
                rightMargin: 18
                topMargin: 8
                bottomMargin: 10
            }

            color: Colors.dark
            border.width: 1
            border.color:
                doctorRuntimeService.status === "FAILED"
                ? Colors.red
                : doctorRuntimeService.operating
                ? Colors.orange
                : Colors.blue

            RectangularShadow {
                anchors.fill: parent
                z: -1
                spread: 4
                opacity: 0.28
                color:
                    doctorRuntimeService.status === "FAILED"
                    ? Colors.red
                    : doctorRuntimeService.operating
                    ? Colors.orange
                    : Colors.blue
            }

            Column {
                anchors {
                    fill: parent
                    margins: 14
                }
                spacing: 10

                SectionLabel {
                    width: parent.width
                    text:
                        "QUICK // "
                        + (
                            root.selectedRoomTeam
                            ? root.selectedRoomTeam
                            : "NO ROOM"
                        )
                }

                GohuText {
                    width: parent.width
                    text:
                        (
                            root.selectedProviderId
                            ? root.selectedProviderId.toUpperCase()
                            : "NO PROVIDER"
                        )
                        + " // "
                        + (
                            doctorRuntimeService.quickRunning
                            ? (
                                "QUICK "
                                + doctorRuntimeService.quickCommand
                                + " // "
                              )
                            : ""
                          )
                        + doctorRuntimeService.displayStatus
                        + (
                            doctorRuntimeService.operating
                            || doctorRuntimeService.cancelling
                            ? " // " + doctorRuntimeService.elapsedLabel
                            : ""
                        )
                    font.pixelSize: 14
                    color:
                        doctorRuntimeService.status === "FAILED"
                        ? Colors.red
                        : doctorRuntimeService.status === "PAUSED"
                        ? Colors.blue
                        : doctorRuntimeService.operating
                        ? Colors.orange
                        : doctorRuntimeService.status === "WAITING"
                        ? Colors.cyan
                        : Colors.white
                    elide: Text.ElideRight
                }

                MetaValue {
                    width: parent.width
                    text:
                        roomChatView.activeSessionId
                        ? "SESSION // " + roomChatView.activeSessionId
                        : "SESSION // NONE"
                    elide: Text.ElideMiddle
                }

                MetaValue {
                    width: parent.width
                    text:
                        root.selectedDoctorId
                        ? "DOCTOR // " + root.selectedDoctorId
                        : "DOCTOR // UNASSIGNED"
                    elide: Text.ElideRight
                }

                MetaValue {
                    width: parent.width
                    text:
                        doctorRuntimeService.lastActivityText
                        ? (
                            "LATEST // "
                            + doctorRuntimeService.lastActivityText
                          )
                        : "LATEST // NO PROVIDER ACTIVITY YET"
                    elide: Text.ElideRight
                }

                Row {
                    width: parent.width
                    height: 34
                    spacing: 8

                    Repeater {
                        model: ["STATUS", "CHAT", "STOP"]

                        Rectangle {
                            id: quickAction

                            required property string modelData
                            readonly property bool enabledAction:
                                modelData !== "STOP"
                                || (
                                    doctorRuntimeService.operating
                                    && !doctorRuntimeService.cancelling
                                )

                            width:
                                (
                                    parent.width
                                    - parent.spacing * 2
                                ) / 3
                            height: parent.height
                            color:
                                quickMouse.pressed
                                ? (
                                    modelData === "STOP"
                                    ? Colors.red
                                    : Colors.orange
                                  )
                                : Colors.black
                            border.width: 1
                            border.color:
                                modelData === "STOP"
                                ? Colors.red
                                : modelData === "CHAT"
                                ? Colors.cyan
                                : Colors.blue
                            opacity: enabledAction ? 1.0 : 0.38

                            GohuText {
                                anchors.centerIn: parent
                                text:
                                    quickAction.modelData === "STOP"
                                    && doctorRuntimeService.cancelling
                                    ? "STOPPING"
                                    : quickAction.modelData
                                font.pixelSize: 10
                                color:
                                    quickAction.modelData === "STOP"
                                    ? Colors.red
                                    : quickAction.modelData === "CHAT"
                                    ? Colors.cyan
                                    : Colors.blue
                            }

                            MouseArea {
                                id: quickMouse

                                anchors.fill: parent
                                enabled: quickAction.enabledAction
                                hoverEnabled: true
                                cursorShape:
                                    enabled
                                    ? Qt.PointingHandCursor
                                    : Qt.ArrowCursor

                                onClicked: {
                                    if (quickAction.modelData === "STATUS") {
                                        doctorRuntimeService.refresh();
                                        return;
                                    }

                                    if (quickAction.modelData === "CHAT") {
                                        root.openRoomChat();
                                        return;
                                    }

                                    if (quickAction.modelData === "STOP")
                                        doctorRuntimeService.cancel("OPERATOR");
                                }
                            }
                        }
                    }
                }

                Row {
                    id: semanticQuickActions

                    width: parent.width
                    height: 34
                    spacing: 6

                    Repeater {
                        model: [
                            "CONTINUE",
                            "REPORT",
                            "CHECKLIST",
                            "NEXT",
                            "SUGGEST",
                            "PAUSE"
                        ]

                        Rectangle {
                            id: semanticQuickAction

                            required property string modelData

                            readonly property bool isPause:
                                modelData === "PAUSE"
                            readonly property bool enabledAction:
                                roomChatView.activeSessionId.length > 0
                                && !doctorRuntimeService.cancelling
                                && (
                                    isPause
                                    ? (
                                        !doctorRuntimeService.quickRunning
                                        || doctorRuntimeService.operating
                                      )
                                    : (
                                        !doctorRuntimeService.quickRunning
                                        && !doctorRuntimeService.operating
                                      )
                                )

                            width:
                                (
                                    semanticQuickActions.width
                                    - semanticQuickActions.spacing * 5
                                ) / 6
                            height: parent.height

                            color:
                                semanticQuickMouse.pressed
                                ? (
                                    semanticQuickAction.isPause
                                    ? Colors.orange
                                    : Colors.blue
                                  )
                                : Colors.black
                            border.width: 1
                            border.color:
                                semanticQuickAction.isPause
                                ? Colors.orange
                                : Colors.blue
                            opacity:
                                semanticQuickAction.enabledAction
                                ? 1.0 : 0.38

                            GohuText {
                                anchors.centerIn: parent
                                width: parent.width - 6
                                text:
                                    doctorRuntimeService.quickRunning
                                    && doctorRuntimeService.quickCommand
                                       === semanticQuickAction.modelData
                                    ? semanticQuickAction.modelData + "…"
                                    : semanticQuickAction.modelData
                                font.pixelSize: 8
                                color:
                                    semanticQuickAction.isPause
                                    ? Colors.orange
                                    : Colors.blue
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideRight
                            }

                            MouseArea {
                                id: semanticQuickMouse

                                anchors.fill: parent
                                enabled:
                                    semanticQuickAction.enabledAction
                                hoverEnabled: true
                                cursorShape:
                                    enabled
                                    ? Qt.PointingHandCursor
                                    : Qt.ArrowCursor

                                onClicked: {
                                    if (semanticQuickAction.isPause
                                            && doctorRuntimeService.operating) {
                                        doctorRuntimeService.cancel("PAUSE");
                                        return;
                                    }

                                    doctorRuntimeService.quick(
                                        semanticQuickAction.modelData
                                    );
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    id: latestCheckpointCard

                    readonly property var checkpoint:
                        roomCheckpointService.latestCheckpoint

                    width: parent.width
                    height: checkpoint ? 126 : 54
                    color: Colors.black
                    border.width: 1
                    border.color:
                        checkpoint
                        ? Colors.magenta
                        : Colors.blue

                    Column {
                        anchors {
                            fill: parent
                            margins: 8
                        }
                        spacing: 4

                        Row {
                            width: parent.width
                            height: 24
                            spacing: 7

                            GohuText {
                                width: parent.width - 402
                                anchors.verticalCenter: parent.verticalCenter
                                text:
                                    latestCheckpointCard.checkpoint
                                    ? (
                                        "LATEST CHECKPOINT // "
                                        + String(
                                            latestCheckpointCard
                                                .checkpoint.kind
                                            || "PROGRESS"
                                          )
                                        + " // "
                                        + String(
                                            latestCheckpointCard
                                                .checkpoint.createdAt
                                            || ""
                                          )
                                      )
                                    : "NO CHECKPOINT // USE REPORT"
                                font.pixelSize: 9
                                color:
                                    latestCheckpointCard.checkpoint
                                    ? Colors.magenta
                                    : Colors.blue
                                elide: Text.ElideRight
                            }

                            Rectangle {
                                id: roomReportsButton

                                width: 115
                                height: 22
                                anchors.verticalCenter: parent.verticalCenter
                                color:
                                    roomReportsMouse.pressed
                                    ? Colors.magenta
                                    : Colors.black
                                border.width: 1
                                border.color: Colors.magenta

                                GohuText {
                                    anchors.centerIn: parent
                                    text:
                                        "ROOM REPORTS // "
                                        + String(
                                            roomReportService.reportCount
                                        )
                                    font.pixelSize: 7
                                    color:
                                        roomReportsMouse.pressed
                                        ? Colors.black
                                        : Colors.magenta
                                }

                                MouseArea {
                                    id: roomReportsMouse

                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.openRoomReports()
                                }
                            }

                            Rectangle {
                                id: roomChartButton

                                width: 85
                                height: 22
                                anchors.verticalCenter: parent.verticalCenter
                                color:
                                    roomChartMouse.pressed
                                    ? Colors.green
                                    : Colors.black
                                border.width: 1
                                border.color: Colors.green

                                GohuText {
                                    anchors.centerIn: parent
                                    text:
                                        "CHART // "
                                        + String(
                                            chartService.roomActiveCount
                                            + chartService.patientActiveCount
                                        )
                                    font.pixelSize: 7
                                    color:
                                        roomChartMouse.pressed
                                        ? Colors.black
                                        : Colors.green
                                }

                                MouseArea {
                                    id: roomChartMouse

                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.openRoomCharts()
                                }
                            }

                            Rectangle {
                                id: chartSuggestionsButton

                                width: 89
                                height: 22
                                anchors.verticalCenter: parent.verticalCenter
                                color:
                                    chartSuggestionsMouse.pressed
                                    ? Colors.orange
                                    : Colors.black
                                border.width: 1
                                border.color: Colors.orange

                                GohuText {
                                    anchors.centerIn: parent
                                    text:
                                        "SUGGEST // "
                                        + String(
                                            chartService.pendingSuggestionCount
                                        )
                                    font.pixelSize: 7
                                    color:
                                        chartSuggestionsMouse.pressed
                                        ? Colors.black
                                        : Colors.orange
                                }

                                MouseArea {
                                    id: chartSuggestionsMouse

                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked:
                                        root.openRoomChartSuggestions()
                                }
                            }

                            Rectangle {
                                id: roomOrdersButton

                                width: 85
                                height: 22
                                anchors.verticalCenter: parent.verticalCenter
                                color:
                                    roomOrdersMouse.pressed
                                    ? Colors.cyan
                                    : Colors.black
                                border.width: 1
                                border.color:
                                    assignmentService.activeAssignment
                                    ? Colors.green
                                    : Colors.cyan

                                GohuText {
                                    anchors.centerIn: parent
                                    text:
                                        "ORDERS // "
                                        + String(
                                            assignmentService.assignmentCount
                                        )
                                    font.pixelSize: 7
                                    color:
                                        roomOrdersMouse.pressed
                                        ? Colors.black
                                        : assignmentService.activeAssignment
                                        ? Colors.green
                                        : Colors.cyan
                                }

                                MouseArea {
                                    id: roomOrdersMouse

                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked:
                                        root.openRoomAssignments()
                                }
                            }
                        }

                        GohuText {
                            width: parent.width
                            height:
                                latestCheckpointCard.checkpoint
                                ? 82 : 18
                            visible:
                                latestCheckpointCard.checkpoint !== null
                            text:
                                latestCheckpointCard.checkpoint
                                ? String(
                                    latestCheckpointCard.checkpoint.body
                                    || ""
                                  )
                                : ""
                            font.pixelSize: 9
                            color: Colors.white
                            wrapMode: Text.Wrap
                            maximumLineCount: 6
                            elide: Text.ElideRight
                            clip: true
                        }
                    }
                }

                GohuText {
                    width: parent.width
                    height: Math.min(implicitHeight, 58)
                    visible:
                        doctorRuntimeService.lastError.length > 0
                        || roomCheckpointService.lastError.length > 0
                        || roomReportService.lastError.length > 0
                        || chartService.lastError.length > 0
                        || assignmentService.lastError.length > 0
                    text:
                        doctorRuntimeService.lastError
                        || roomCheckpointService.lastError
                        || roomReportService.lastError
                        || chartService.lastError
                        || assignmentService.lastError
                    font.pixelSize: 9
                    color: Colors.red
                    wrapMode: Text.Wrap
                    maximumLineCount: 4
                    elide: Text.ElideRight
                    clip: true
                }

                MetaLabel {
                    width: parent.width
                    text:
                        "SUPERVISED CONTROL // QUICK + STATUS + STOP"
                }
            }
        }

        HospitalChartsView {
            id: chartsView

            z: 700
            visible: root.operationsSurface === "charts"

            chartService: chartService

            anchors {
                left: parent.left
                right: parent.right
                top: fixedTop.bottom
                bottom: actionBay.top
                leftMargin: 18
                rightMargin: 18
                topMargin: 8
                bottomMargin: 10
            }

            onCloseRequested: root.showSurgery()
        }

        HospitalChartSuggestionsView {
            id: chartSuggestionsView

            z: 700
            visible:
                root.operationsSurface === "chartSuggestions"

            chartService: chartService

            anchors {
                left: parent.left
                right: parent.right
                top: fixedTop.bottom
                bottom: actionBay.top
                leftMargin: 18
                rightMargin: 18
                topMargin: 8
                bottomMargin: 10
            }

            onCloseRequested: root.openRoomQuick()
        }

        HospitalAssignmentsView {
            id: assignmentsView

            z: 700
            visible:
                root.operationsSurface === "assignments"

            assignmentService: assignmentService

            anchors {
                left: parent.left
                right: parent.right
                top: fixedTop.bottom
                bottom: actionBay.top
                leftMargin: 18
                rightMargin: 18
                topMargin: 8
                bottomMargin: 10
            }

            onCloseRequested: root.openRoomQuick()
        }

        HospitalRoomReportsView {
            id: roomReportsView

            z: 700
            visible: root.operationsSurface === "roomReports"

            reportService: roomReportService
            runtimeService: doctorRuntimeService

            anchors {
                left: parent.left
                right: parent.right
                top: fixedTop.bottom
                bottom: actionBay.top
                leftMargin: 18
                rightMargin: 18
                topMargin: 8
                bottomMargin: 10
            }

            onCloseRequested: root.showSurgery()
            onChatRequested: root.openRoomChat()
        }

        HospitalRegisteredWorkerView {
            id: registeredWorkerView
            registryReloadRoutes: root.hospitalRegistryReloadRoutes(true)
            z: 700
            visible: root.operationsSurface === "registeredWorker"
            active: visible
            pinnedRoomId: root.rosterFocusedRoomId
            pinnedSessionId: root.rosterFocusedSessionId
            initialMode: root.rosterFocusedMode
            initialAttachmentSelection: root.rosterFocusedStaffingSelection
            roomData: root.rosterFocusedRoomData
            // Reuse existing read-only Hospital directories and PX registry.
            // This is a preview, not an additional staffing owner.
            availableDoctors: doctorService.doctors
            availableProviders: providerService.providers
            allRooms: responsibilityService.durableRooms
            allSessions: responsibilityService.durableSessions
            roomsSnapshotLoaded: responsibilityService.roomsLoaded
                && !responsibilityService.graphLoading
            sessionsSnapshotLoaded: responsibilityService.sessionsLoaded
                && !responsibilityService.graphLoading
            doctorDirectoryLoaded: doctorService.loaded
                && !doctorService.refreshing
            providerDirectoryLoaded: providerService.loaded
                && !providerService.refreshing
            attachmentSourceError: responsibilityService.graphError
                || doctorService.lastError || providerService.lastError

            anchors {
                left: parent.left
                right: parent.right
                top: fixedTop.bottom
                bottom: actionBay.top
                leftMargin: 18
                rightMargin: 18
                topMargin: 8
                bottomMargin: 10
            }

            onCloseRequested: root.showSurgery()
            onAttachmentRegistered: function(roomId, sessionId) {
                // Follow only the exact Room for which PX confirmed the
                // durable registration; never follow a guessed Git Team.
                if (root.operationsSurface === "registeredWorker"
                        && String(roomId || "") === root.rosterFocusedRoomId
                        && String(sessionId || "").length > 0)
                    root.rosterFocusedSessionId = String(sessionId);
            }
            onRefreshRequested: {
                responsibilityService.refreshDurableGraph();
                if (!doctorService.refreshing)
                    doctorService.refresh();
                if (!providerService.refreshing)
                    providerService.refresh();
            }
        }

        HospitalRoomChatView {
            id: roomChatView

            z: 700
            visible: root.operationsSurface === "chat"

            roomId: root.selectedRoomTeam
            repository: githubService.repoSlug
            patientId: floorService.floorId
            patientLabel: floorService.floorLabel
            team: root.selectedRoomTeam
            branch: root.selectedRoomBranch
            bedPath: floorService.bedPath
            doctorId: root.selectedDoctorId
            providerId: root.selectedProviderId
            explicitProviderIdToPersist:
                root.explicitRoomProviderTeam === root.selectedRoomTeam
                ? root.explicitRoomProviderId : ""
            onStoredProviderIdChanged: root.syncRoomAISelection()
            assignmentId:
                assignmentService.activeAssignment
                ? String(assignmentService.activeAssignment.id || "")
                : ""

            anchors {
                left: parent.left
                right: parent.right
                top: fixedTop.bottom
                bottom: actionBay.top
                leftMargin: 18
                rightMargin: 18
                topMargin: 8
                bottomMargin: 10
            }

            onCloseRequested: root.showSurgery()

            onRichActionRequested: function(action, value, message) {
                const route = String(action || "").toUpperCase();
                const target = String(value || "").trim();

                if (route === "OPEN_DIFF") {
                    root.showSurgery();
                    roomService.runInspection("diff");
                    return;
                }

                if (route === "OPEN_REPORT") {
                    root.openRoomReports();
                    return;
                }

                if (route === "OPEN_ROOM") {
                    const roomIndex = root.roomIndexOfTeam(target);
                    if (roomIndex < 0)
                        return;

                    root.selectRoomIndex(roomIndex);
                    Qt.callLater(root.openRoomChat);
                }
            }
        }

        Rectangle {
            id: roomChatRuntimeHud

            z: 730
            visible:
                root.operationsSurface === "chat"
                && roomChatView.activeSessionId.length > 0

            anchors {
                top: fixedTop.bottom
                right: parent.right
                topMargin: 14
                rightMargin: 30
            }

            width: 286
            height: 28
            color: Colors.black
            border.width: 1
            border.color:
                doctorRuntimeService.status === "FAILED"
                ? Colors.red
                : doctorRuntimeService.operating
                ? Colors.orange
                : doctorRuntimeService.status === "PAUSED"
                ? Colors.blue
                : Colors.cyan

            Row {
                anchors {
                    fill: parent
                    leftMargin: 8
                    rightMargin: 4
                }
                spacing: 6

                GohuText {
                    width:
                        parent.width
                        - (
                            chatStopButton.visible
                            ? chatStopButton.width + parent.spacing
                            : 0
                          )
                    anchors.verticalCenter: parent.verticalCenter
                    text:
                        (
                            root.selectedProviderId
                            ? root.selectedProviderId.toUpperCase()
                            : "DOCTOR"
                        )
                        + " // "
                        + doctorRuntimeService.displayStatus
                        + (
                            doctorRuntimeService.operating
                            || doctorRuntimeService.cancelling
                            ? " // " + doctorRuntimeService.elapsedLabel
                            : ""
                        )
                        + (
                            doctorRuntimeService.operating
                            && doctorRuntimeService.lastActivityText
                            ? (
                                " // "
                                + doctorRuntimeService.lastActivityText
                              )
                            : ""
                        )
                    font.pixelSize: 9
                    color:
                        doctorRuntimeService.status === "FAILED"
                        ? Colors.red
                        : doctorRuntimeService.operating
                        ? Colors.orange
                        : doctorRuntimeService.status === "PAUSED"
                        ? Colors.blue
                        : Colors.cyan
                    elide: Text.ElideRight
                }

                Rectangle {
                    id: chatStopButton

                    visible:
                        doctorRuntimeService.operating
                        || doctorRuntimeService.cancelling
                    width: 58
                    height: 20
                    anchors.verticalCenter: parent.verticalCenter
                    color:
                        chatStopMouse.pressed
                        ? Colors.red
                        : Colors.black
                    border.width: 1
                    border.color: Colors.red
                    opacity:
                        doctorRuntimeService.cancelling
                        ? 0.55 : 1.0

                    GohuText {
                        anchors.centerIn: parent
                        text:
                            doctorRuntimeService.cancelling
                            ? "STOPPING"
                            : "STOP"
                        font.pixelSize: 8
                        color: Colors.red
                    }

                    MouseArea {
                        id: chatStopMouse

                        anchors.fill: parent
                        enabled:
                            doctorRuntimeService.operating
                            && !doctorRuntimeService.cancelling
                        hoverEnabled: true
                        cursorShape:
                            enabled
                            ? Qt.PointingHandCursor
                            : Qt.ArrowCursor

                        onClicked:
                            doctorRuntimeService.cancel("OPERATOR")
                    }
                }
            }
        }

        Rectangle {
            id: roomDoctorView

            z: 700
            visible: root.operationsSurface === "doctor"

            anchors {
                left: parent.left
                right: parent.right
                top: fixedTop.bottom
                bottom: actionBay.top
                leftMargin: 18
                rightMargin: 18
                topMargin: 8
                bottomMargin: 10
            }

            color: Colors.dark
            border.width: 1
            border.color: Colors.green

            RectangularShadow {
                anchors.fill: parent
                z: -1
                spread: 4
                opacity: 0.28
                color: Colors.green
            }

            Column {
                anchors {
                    fill: parent
                    margins: 14
                }
                spacing: 10

                SectionLabel {
                    width: parent.width
                    text:
                        "DOCTOR // "
                        + (
                            root.selectedRoomTeam
                            ? root.selectedRoomTeam
                            : "NO ROOM"
                        )
                }

                GohuText {
                    width: parent.width
                    text:
                        root.selectedDoctorId
                        ? "WORKER // " + root.selectedDoctorId
                        : "WORKER // UNASSIGNED"
                    font.pixelSize: 10
                    color: Colors.orange
                    elide: Text.ElideRight
                }

                MetaLabel {
                    width: parent.width
                    text: "PROVIDER"
                }

                Repeater {
                    model:
                        Array.isArray(providerService.providers)
                        ? providerService.providers
                        : []

                    Rectangle {
                        required property var modelData

                        width: parent.width
                        height: 34
                        color:
                            providerMouse.pressed
                            ? Colors.green
                            : String(modelData.id || "")
                                === root.selectedProviderId
                            ? Colors.magenta
                            : Colors.black
                        border.width:
                            String(modelData.id || "")
                                === root.selectedProviderId
                            ? 2 : 1
                        border.color:
                            modelData.available
                            ? Colors.green
                            : Colors.red
                        opacity: modelData.available ? 1.0 : 0.44

                        Row {
                            anchors {
                                fill: parent
                                leftMargin: 10
                                rightMargin: 10
                            }
                            spacing: 8

                            GohuText {
                                width: parent.width - 118
                                anchors.verticalCenter: parent.verticalCenter
                                text:
                                    String(
                                        modelData.name
                                        || modelData.id
                                        || "PROVIDER"
                                    )
                                font.pixelSize: 10
                                color:
                                    modelData.available
                                    ? Colors.green
                                    : Colors.red
                                elide: Text.ElideRight
                            }

                            MetaValue {
                                width: 110
                                anchors.verticalCenter: parent.verticalCenter
                                text:
                                    modelData.available
                                    ? "READY"
                                    : "UNAVAILABLE"
                                horizontalAlignment: Text.AlignRight
                            }
                        }

                        MouseArea {
                            id: providerMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: !!modelData.available
                            cursorShape:
                                enabled
                                ? Qt.PointingHandCursor
                                : Qt.ArrowCursor

                            onClicked: {
                                const provider = String(modelData.id || "").trim();
                                if (!root.selectedRoomTeam || !provider)
                                    return;
                                root.explicitRoomProviderTeam = root.selectedRoomTeam;
                                root.explicitRoomProviderId = provider;
                                root.selectedProviderId = provider;
                            }
                        }
                    }
                }

                Rectangle {
                    width: parent.width
                    height: 34
                    color: Colors.black
                    border.width: 1
                    border.color: Colors.cyan

                    GohuText {
                        anchors.centerIn: parent
                        text:
                            root.selectedProviderId
                            ? "USE "
                                + root.selectedProviderId.toUpperCase()
                                + " // OPEN CHAT"
                            : "SELECT A READY PROVIDER"
                        font.pixelSize: 9
                        color: Colors.cyan
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: !!root.selectedProviderId
                        cursorShape:
                            enabled
                            ? Qt.PointingHandCursor
                            : Qt.ArrowCursor
                        onClicked: root.openRoomChat()
                    }
                }

                GohuText {
                    width: parent.width
                    height: Math.min(implicitHeight, 58)
                    text:
                        providerService.lastError
                        || doctorService.lastError
                        || (
                            providerService.readyCount > 0
                            ? String(providerService.readyCount)
                                + " PROVIDER(S) READY"
                            : "NO AI PROVIDER READY"
                        )
                    font.pixelSize: 9
                    color:
                        providerService.lastError
                        || doctorService.lastError
                        ? Colors.red
                        : Colors.cyan
                    wrapMode: Text.Wrap
                    maximumLineCount: 4
                    elide: Text.ElideRight
                    clip: true
                }
            }
        }

        HospitalReceptionistView {
            id: receptionistView

            z: 700
            visible: root.operationsSurface === "reception"
            receptionistService: receptionistService
            speechInputService: speechInputService
            interpretationService: interpretationService
            floorLabel: floorService.floorLabel
            roomLabel:
                root.selectedRoomTeam
                ? root.selectedRoomTeam
                : "NO ROOM"
            readyCount: specialistRegistryService.readyCount
            specialistCount: specialistRegistryService.specialistCount
            attentionCount: roundsService.attentionCount
            newCount: receptionistService.unreadCount
            recentCount: receptionistService.recentCount
            inbox: receptionistService.inbox
            sharedContextActive: hospitalContextService.active
            sharedContextLabel: hospitalContextService.label

            anchors {
                left: parent.left
                right: parent.right
                top: fixedTop.bottom
                bottom: actionBay.top
                leftMargin: 18
                rightMargin: 18
                topMargin: 8
                bottomMargin: 10
            }

            onRouteRequested: function(route) {
                root.handleReceptionRoute(route);
            }

            onAttentionActivated: function(item) {
                root.activateReceptionActivity(item);
            }

            onTypingChanged: function(active) {
                root.receptionistTyping = active;

                if (!active
                        && root.menuOpen
                        && root.keyboardActive)
                    keyboardFocusAnchor.forceActiveFocus();
            }
        }

        HospitalArchiveView {
            id: archiveView

            z: 700
            visible: root.operationsSurface === "archive"
            receptionistService: receptionistService

            anchors {
                left: parent.left
                right: parent.right
                top: fixedTop.bottom
                bottom: actionBay.top
                leftMargin: 18
                rightMargin: 18
                topMargin: 8
                bottomMargin: 10
            }

            onEventActivated: function(event) {
                hospitalContextService.captureActivity(
                    event,
                    ""
                );
                root.activateReceptionActivity(event);
            }
        }

        HospitalGitHubAttentionView {
            id: githubAttentionView

            z: 700
            visible:
                root.operationsSurface === "attention"
                && root.attentionSubview === "triage"
            attentionProvider: githubAttentionProvider
            responsibilityService: responsibilityService

            anchors {
                left: parent.left
                right: parent.right
                top: fixedTop.bottom
                bottom: actionBay.top
                leftMargin: 18
                rightMargin: 18
                topMargin: 8
                bottomMargin: 10
            }

            onCloseRequested: root.showSurgery()

            onPullRequestRequested: function(repository, number) {
                root.githubPullRequestRequested(
                    repository,
                    number
                );
            }

            onQueueRequested: function(repository, branch) {
                root.openAttentionQueue(
                    repository,
                    branch
                );
            }
        }

        HospitalGitHubMergeQueueView {
            id: githubMergeQueueView

            z: 700
            visible:
                root.operationsSurface === "attention"
                && root.attentionSubview === "queue"
            queueProvider: hospitalMergeQueueProvider
            responsibilityService: responsibilityService
            repositorySlug: root.attentionQueueRepository
            branchName: root.attentionQueueBranch

            anchors {
                left: parent.left
                right: parent.right
                top: fixedTop.bottom
                bottom: actionBay.top
                leftMargin: 18
                rightMargin: 18
                topMargin: 8
                bottomMargin: 10
            }

            onCloseRequested: root.closeAttentionQueue()

            onPullRequestRequested: function(repository, number) {
                root.githubPullRequestRequested(
                    repository,
                    number
                );
            }
        }

        HospitalReportsView {
            id: reportsView

            z: 700
            visible: root.operationsSurface === "reports"
            historyService: certificationCoordinator.historyService
            catalogService: roomReportCatalogService
            roomTeams: {
                const seen = {};
                const teams = [];
                const liveRounds =
                    Array.isArray(roundsService.rooms)
                    ? roundsService.rooms
                    : [];
                const currentRooms =
                    Array.isArray(auditService.rooms)
                    ? auditService.rooms
                    : [];

                function addRows(rows) {
                    for (let i = 0; i < rows.length; ++i) {
                        const row = rows[i] || {};
                        const team =
                            String(
                                row.team
                                || row.branch
                                || ""
                            ).trim();

                        if (team && !seen[team]) {
                            seen[team] = true;
                            teams.push(team);
                        }
                    }
                }

                addRows(liveRounds);
                addRows(currentRooms);
                return teams;
            }

            anchors {
                left: parent.left
                right: parent.right
                top: fixedTop.bottom
                bottom: actionBay.top
                leftMargin: 18
                rightMargin: 18
                topMargin: 8
                bottomMargin: 10
            }

            onEventActivated: function(event) {
                hospitalContextService.captureReport(
                    event
                );
            }
        }

        HospitalRoundsView {
            id: roundsView

            z: 700
            visible: root.operationsSurface === "rounds"
            roundsService: roundsService

            anchors {
                left: parent.left
                right: parent.right
                top: fixedTop.bottom
                bottom: actionBay.top
                leftMargin: 18
                rightMargin: 18
                topMargin: 8
                bottomMargin: 10
            }

            onRoomActivated: function(room) {
                root.openRoomFromRounds(room);
            }
        }

        HospitalSpecialistsView {
            id: specialistsView

            z: 700
            visible: root.operationsSurface === "staff"
            registryService: specialistRegistryService

            anchors {
                left: parent.left
                right: parent.right
                top: fixedTop.bottom
                bottom: actionBay.top
                leftMargin: 18
                rightMargin: 18
                topMargin: 8
                bottomMargin: 10
            }

            onSpecialistSelected: function(specialist) {
                hospitalContextService.captureSpecialist(
                    specialist
                );
            }
        }

        Rectangle {
            id: actionBay

            height: 54
            anchors {
                left: parent.left
                right: parent.right
                bottom: bottomStop.top
                leftMargin:
                    root.operationsOpen ? 18 : 62
                rightMargin: 18
                bottomMargin: 8
            }

                color: Colors.dark
                border.width: 1
                border.color: Colors.cyan

                RectangularShadow {
                    anchors.fill: parent
                    spread: 3
                    z: -1
                    opacity: 0.28
                    color: Colors.cyan
                }

                Row {
                    anchors.centerIn: parent
                    spacing: 22

                    GohuText {
                        id: refreshAction

                        text: patientService.refreshing ? "READING" : "LOCAL REFRESH"
                        font.pixelSize: 10
                        color: refreshMouse.containsMouse ? Colors.orange : Colors.cyan
                        opacity: patientService.refreshing ? 0.55 : 1.0

                        layer.enabled: true
                        layer.effect: DropShadow {
                            radius: 5
                            samples: 7
                            opacity: refreshMouse.containsMouse ? 0.52 : 0.28
                            color: refreshAction.color
                            transparentBorder: true
                        }

                        MouseArea {
                            id: refreshMouse
                            anchors.fill: parent
                            anchors.margins: -8
                            hoverEnabled: true
                            enabled: !patientService.refreshing
                            cursorShape: Qt.PointingHandCursor

                            onClicked: floorService.discover()
                        }
                    }

                    GohuText {
                        id: auditAction

                        text: auditService.visibleRunning
                              ? "AUDIT // RUNNING"
                              : root.selectedRoomTeam.length > 0
                                && root.auditedRoomTeam !== root.selectedRoomTeam
                              ? "AUDIT"
                              : auditService.available
                              ? "AUDIT // " + auditService.status
                              : "AUDIT"
                        font.pixelSize: 10
                        color: auditMouse.containsMouse
                               ? Colors.orange
                               : auditService.available
                               ? Colors.magenta
                               : auditService.lastError
                               ? Colors.red
                               : Colors.cyan
                        opacity: auditService.visibleRunning ? 0.60 : 1.0

                        layer.enabled: true
                        layer.effect: DropShadow {
                            radius: 5
                            samples: 7
                            opacity: auditMouse.containsMouse
                                     ? 0.52
                                     : auditService.available
                                     ? 0.42
                                     : auditService.lastError
                                     ? 0.44
                                     : 0.28
                            color: auditAction.color
                            transparentBorder: true
                        }

                        MouseArea {
                            id: auditMouse
                            anchors.fill: parent
                            anchors.margins: -8
                            hoverEnabled: true
                            enabled: !auditService.running && auditService.repository.length > 0
                            cursorShape: Qt.PointingHandCursor

                            onClicked: root.runAuditForCurrentRoom()
                        }
                    }

                    GohuText {
                        id: githubAction

                        text: githubService.refreshing
                              ? "GITHUB // READING"
                              : githubService.available
                              ? "GITHUB // SYNCED"
                              : "GITHUB"
                        font.pixelSize: 10
                        color: githubMouse.containsMouse
                               ? Colors.orange
                               : githubService.available
                               ? Colors.magenta
                               : Colors.cyan
                        opacity: githubService.refreshing ? 0.60 : 1.0

                        layer.enabled: true
                        layer.effect: DropShadow {
                            radius: 5
                            samples: 7
                            opacity: githubMouse.containsMouse
                                     ? 0.52
                                     : githubService.available
                                     ? 0.42
                                     : 0.28
                            color: githubAction.color
                            transparentBorder: true
                        }

                        MouseArea {
                            id: githubMouse
                            anchors.fill: parent
                            anchors.margins: -8
                            hoverEnabled: true
                            enabled: !githubService.refreshing && githubService.repoSlug.length > 0
                            cursorShape: Qt.PointingHandCursor

                            onClicked: githubService.refresh()
                        }
                    }


                }

                GohuText {
                    anchors {
                        right: parent.right
                        bottom: parent.bottom
                        rightMargin: 8
                        bottomMargin: 5
                    }

                    text: auditService.visibleRunning
                          ? "PX AUDIT RUNNING // " + auditService.repository
                          : auditService.available
                          ? "AUDIT " + auditService.status
                            + " // " + String(auditService.workflowCount) + " WORKFLOWS"
                            + " // " + String(auditService.runCount) + " RECENT RUNS"
                            + " // " + String(auditService.rooms.length) + " ROOMS"
                          : auditService.lastError
                          ? "AUDIT ERROR // " + auditService.lastError
                          : floorService.bedPath.length === 0
                          ? "LOCAL BED OFFLINE"
                          : githubService.refreshing
                          ? (
                              floorService.bedIsLive
                              ? "LOCAL LIVE // PX → GITHUB READING"
                              : "LOCAL BED // PX → GITHUB READING"
                            )
                          : githubService.available
                          ? (
                              floorService.bedIsLive
                              ? "LOCAL LIVE // GITHUB AVAILABLE"
                              : "LOCAL BED // GITHUB AVAILABLE"
                            )
                          : githubService.lastError
                          ? (
                              floorService.bedIsLive
                              ? "LOCAL LIVE // PX/GITHUB OFFLINE"
                              : "LOCAL BED // PX/GITHUB OFFLINE"
                            )
                          : (
                              floorService.bedIsLive
                              ? "LOCAL LIVE // PX/GITHUB NOT REQUESTED"
                              : "LOCAL BED // PX/GITHUB NOT REQUESTED"
                            )
                    font.pixelSize: 8
                    color: Colors.magenta

                    layer.enabled: true
                    layer.effect: DropShadow {
                        radius: 8
                        samples: 7
                        opacity: 0.56
                        color: Colors.magenta
                        transparentBorder: true
                    }
                }
            }

        // AppControl / CPU++ selector scrollbar geometry.
        Rectangle {
            id: scrollRail

            width: 10

            anchors {
                top: hospitalScroll.top
                bottom: hospitalScroll.bottom
                right: parent.right
                topMargin: 0
                bottomMargin: 0
                rightMargin: 3
            }

            color: Colors.cyan

            readonly property bool scrollable:
                hospitalScroll.contentHeight
                > hospitalScroll.height

            opacity: 0.0
            visible: false
            z: 300

            property real maxContentY:
                Math.max(
                    0,
                    hospitalScroll.contentHeight
                    - hospitalScroll.height
                )

            property real handleTravel:
                Math.max(
                    0,
                    height - scrollThumb.height
                )

            function setScrollFromHandleY(handleY) {
                if (maxContentY <= 0 || handleTravel <= 0)
                    return;

                const clampedY =
                    Math.max(
                        0,
                        Math.min(handleTravel, handleY)
                    );

                hospitalScroll.contentY =
                    (clampedY / handleTravel) * maxContentY;
            }

            RectangularShadow {
                anchors.fill: parent
                spread: 2
                z: -1
                opacity: 0.24
                color: parent.color
            }

            Rectangle {
                id: scrollThumb

                width: 6
                anchors.horizontalCenter: parent.horizontalCenter

                height:
                    scrollRail.scrollable
                    ? Math.max(
                        30,
                        parent.height
                        * Math.min(
                            1.0,
                            hospitalScroll.visibleArea.heightRatio
                        )
                    )
                    : 42

                y: {
                    if (!scrollRail.scrollable)
                        return 0;

                    const ratio =
                        Math.max(
                            0.0,
                            Math.min(
                                1.0,
                                Number(
                                    hospitalScroll.visibleArea.heightRatio
                                    || 0
                                )
                            )
                        );

                    const maxPosition =
                        Math.max(0.0, 1.0 - ratio);

                    const position =
                        Math.max(
                            0.0,
                            Math.min(
                                maxPosition,
                                Number(
                                    hospitalScroll.visibleArea.yPosition
                                    || 0
                                )
                            )
                        );

                    if (maxPosition <= 0
                            || scrollRail.handleTravel <= 0)
                        return 0;

                    return (
                        position / maxPosition
                    ) * scrollRail.handleTravel;
                }

                color: Colors.magenta
                opacity: 1.0

                RectangularShadow {
                    anchors.fill: parent
                    spread: 2
                    z: -1
                    opacity: 0.28
                    color: Colors.magenta
                }
            }

            MouseArea {
                id: scrollMouse

                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton
                enabled: scrollRail.scrollable
                cursorShape: scrollRail.scrollable
                             ? Qt.SizeVerCursor
                             : Qt.ArrowCursor

                property real dragOffset: 0

                onPressed: function(mouse) {
                    const handleTop = scrollThumb.y;
                    const handleBottom =
                        scrollThumb.y
                        + scrollThumb.height;

                    dragOffset =
                        mouse.y >= handleTop
                        && mouse.y <= handleBottom
                        ? mouse.y - handleTop
                        : scrollThumb.height / 2;

                    scrollRail.setScrollFromHandleY(
                        mouse.y - dragOffset
                    );
                }

                onPositionChanged: function(mouse) {
                    if (pressed)
                        scrollRail.setScrollFromHandleY(
                            mouse.y - dragOffset
                        );
                }

                onWheel: function(wheel) {
                    const step =
                        wheel.angleDelta.y > 0
                        ? -90
                        : 90;

                    hospitalScroll.contentY =
                        Math.max(
                            0,
                            Math.min(
                                scrollRail.maxContentY,
                                hospitalScroll.contentY
                                + step
                            )
                        );

                    wheel.accepted = true;
                }
            }
        }
    }
}
