import QtQuick
import Quickshell
import Quickshell.Wayland
import "TasksChassisPolicy.js" as TasksChassisPolicy
import "../components"
import "hub"
import "tasks"
import qs.services.hub

// TASKS M3: reuses Hub's local checklist editor and single guarded store.
// Other modes remain placeholders. Keep the window mapped with an empty
// input mask while closed to avoid layer-shell remapping crashes.
PanelWindow {
    id: root

    property bool menuOpen: false
    property real dockCenterX: 0
    property real chassisTopY: 0
    signal openGithubProjectsRequested()

    // FinanceW-style arrows, but three portrait TASKS sizes. This property
    // changes only mapped-panel geometry, never store/editor lifecycle.
    property string chassisLevel: "compact"
    readonly property int glowGutter: 12
    readonly property int frameTopInset: 9 // shared visible top line
    readonly property int bottomScreenGap: 12 // retain TASKS compact gutter
    readonly property var chassisFrame: TasksChassisPolicy.frame(
        chassisLevel,
        root.screen ? root.screen.width : 456,
        root.screen ? root.screen.height : 768,
        glowGutter, frameTopInset, bottomScreenGap
    )
    readonly property int frameWidth: chassisFrame.width
    readonly property int frameHeight: chassisFrame.height

    // M2: six main modes share one window and one truthful empty-state view.
    // Text-only labels are provisional until the user approves mode artwork.
    readonly property var mainModes: [
        { id: "tasks", label: "TASKS",
          emptyTitle: "NO TASKS LOADED",
          emptyDetail: "LOCAL CHECKLIST" },
        { id: "today", label: "TODAY",
          emptyTitle: "TODAY // NO FEED",
          emptyDetail: "DAILY TASKS // NOT CONNECTED" },
        { id: "projects", label: "PROJECTS",
          emptyTitle: "PROJECTS // NO FEED",
          emptyDetail: "GITHUB PROJECTS // NOT CONNECTED" },
        { id: "planner", label: "PLANNER",
          emptyTitle: "PLANNER // NO FEED",
          emptyDetail: "SCHEDULE // NOT CONNECTED" },
        { id: "sync", label: "SYNC",
          emptyTitle: "SYNC // NO FEED",
          emptyDetail: "SYNC CONTROLS // NOT CONNECTED" },
        { id: "notes", label: "NOTES",
          emptyTitle: "NOTES // NO FEED",
          emptyDetail: "LOCAL NOTES" }
    ]
    property int selectedMainModeIndex: 0
    readonly property var activeMode: mainModes[selectedMainModeIndex]

    // Unified internal widget keys. Only the actual TASKS frame may own
    // shortcuts; active text inputs and child task editors keep their keys.
    property int keyboardModeCursor: 0
    readonly property bool standardModeKeysAvailable:
        root.menuOpen && root.activeFocusItem === tasksFrame
    readonly property alias contentKeyboardSelectorItem: tasksContentKeys
    onSelectedMainModeIndexChanged: {
        keyboardModeCursor = selectedMainModeIndex;
        tasksContentKeys.reset();
        Qt.callLater(function() {
            if(tasksContentKeys.navigationActive)
                tasksContentKeys.selectInitial();
        });
    }

    // Keep task storage shared with ApolloHub. This menu does not create a
    // FileView, storage service, or parallel task document.
    readonly property string taskStoreState:
        ApolloHubTodoStore.snapshot
        ? ApolloHubTodoStore.snapshot.state : "loading"
    readonly property string notesStoreState: ApolloHubNotesStore.snapshot.state
    readonly property string feedStatus:
        activeMode.id === "notes" ? (notesStoreState === "ready" || notesStoreState === "empty" ? "LOCAL"
            : notesStoreState === "saving" ? "SAVING"
            : notesStoreState === "loading" ? "READING"
            : notesStoreState === "unsupported" ? "UNSUP" : "LOCKED")
        : activeMode.id === "sync" ? "PREVIEW"
        : activeMode.id !== "tasks" && activeMode.id !== "today"
        && activeMode.id !== "projects"
        && activeMode.id !== "planner" ? "NO FEED"
        : taskStoreState === "ready" || taskStoreState === "empty" ? "LOCAL"
        : taskStoreState === "saving" ? "SAVING"
        : taskStoreState === "loading" ? "READING"
        : taskStoreState === "unsupported" ? "UNSUP"
        : "LOCKED"
    readonly property color feedColor:
        feedStatus === "LOCAL" || feedStatus === "PREVIEW" ? Colors.cyan
        : feedStatus === "SAVING" ? Colors.magenta
        : Colors.orange

    function selectMainMode(index) {
        if (index >= 0 && index < mainModes.length) {
            selectedMainModeIndex = index;
            keyboardModeCursor = index;
        }
    }

    function cycleMainMode(direction) {
        if (!standardModeKeysAvailable) return;
        const count = mainModes.length;
        if (count < 1) return;
        const step = Number(direction) < 0 ? -1 : 1;
        selectMainMode((selectedMainModeIndex + step + count) % count);
    }

    // Arrow/HJKL navigation belongs to the selected TASKS content, not
    // to the six main-mode buttons. Text editors keep their own keys.
    function moveContentKey(key,modifiers) {
        if(!standardModeKeysAvailable) return false;
        return tasksContentKeys.handleDirectionKey(key,modifiers);
    }
    function moveNavigationCursor(direction) {
        if(!standardModeKeysAvailable) return false;
        return tasksContentKeys.move(0,Number(direction)<0?-1:1);
    }
    function activateNavigationCursor() {
        if(!standardModeKeysAvailable) return false;
        return tasksContentKeys.activate();
    }

    function expandChassis() {
        chassisLevel = TasksChassisPolicy.step(chassisLevel, 1);
    }

    function collapseChassis() {
        chassisLevel = TasksChassisPolicy.step(chassisLevel, -1);
    }

    function toggle() {
        menuOpen = !menuOpen;
    }

    // Tasks owns only its local Qt focus. Keep the existing mapped-window
    // close behavior; never register an application-wide Escape shortcut.
    onMenuOpenChanged: {
        if (menuOpen) {
            keyboardModeCursor = selectedMainModeIndex;
            Qt.callLater(function() {
                if (root.menuOpen) {
                    tasksFrame.forceActiveFocus();
                    Qt.callLater(function() {
                        if(tasksContentKeys.navigationActive)
                            tasksContentKeys.selectInitial();
                    });
                }
            });
        }
    }

    implicitWidth: frameWidth + glowGutter * 2
    implicitHeight: frameHeight + frameTopInset + bottomScreenGap

    anchors {
        top: true
        bottom: false
        left: true
        right: false
    }

    // Dock-centered, viewport-clamped at every size, including short screens.
    margins {
        top: TasksChassisPolicy.topMargin(
            root.chassisTopY,
            root.screen ? root.screen.height : root.implicitHeight,
            root.implicitHeight, root.glowGutter)
        left: TasksChassisPolicy.leftMargin(
            root.dockCenterX,
            root.screen ? root.screen.width : root.implicitWidth,
            root.implicitWidth)
    }

    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Overlay
    // Escape must reach the same Tasks surface in all six modes, including
    // TODAY and SYNC. OnDemand does not request exclusive keyboard ownership.
    WlrLayershell.keyboardFocus:
        root.menuOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    focusable: root.menuOpen

    color: "transparent"
    surfaceFormat.opaque: false
    visible: true
    mask: Region {
        x: root.glowGutter
        y: root.frameTopInset
        width: root.menuOpen ? root.frameWidth : 0
        height: root.menuOpen ? root.frameHeight : 0
    }

    // The focused frame alone handles keys. Do not use WindowShortcut:
    // TASKS editors retain Qt's native Tab/Enter/arrow ownership.

    WindowPanelFrame {
        id: tasksFrame
        anchors.fill: parent
        anchors.margins: root.glowGutter
        anchors.topMargin: root.frameTopInset
        visible: root.menuOpen
        focus: root.menuOpen
        Keys.priority: Keys.BeforeItem
        Keys.onShortcutOverride: function(event) {
            if (!root.standardModeKeysAvailable) return;
            if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab
                    || (event.modifiers === Qt.NoModifier
                        && (event.key === Qt.Key_Left
                            || event.key === Qt.Key_Right
                            || event.key === Qt.Key_Up
                            || event.key === Qt.Key_Down
                            || event.key === Qt.Key_H
                            || event.key === Qt.Key_J
                            || event.key === Qt.Key_K
                            || event.key === Qt.Key_L)))
                event.accepted = true;
        }
        Keys.onPressed: function(event) {
            if (!root.standardModeKeysAvailable) return;
            if (event.key === Qt.Key_Tab
                    || event.key === Qt.Key_Backtab) {
                const reverse = event.key === Qt.Key_Backtab
                    || (event.modifiers & Qt.ShiftModifier) !== 0;
                root.cycleMainMode(reverse ? -1 : 1);
            } else if (event.modifiers === Qt.NoModifier
                    && (event.key === Qt.Key_Left
                        || event.key === Qt.Key_Right
                        || event.key === Qt.Key_Up
                        || event.key === Qt.Key_Down
                        || event.key === Qt.Key_H
                        || event.key === Qt.Key_J
                        || event.key === Qt.Key_K
                        || event.key === Qt.Key_L)) {
                if(!root.moveContentKey(event.key,event.modifiers)) return;
            } else if (event.modifiers === Qt.NoModifier
                    && (event.key === Qt.Key_Enter
                        || event.key === Qt.Key_Return)) {
                if(!root.activateNavigationCursor()) return;
            } else {
                return;
            }
            event.accepted = true;
        }

        // Child text editors may consume Escape first (for example, BACK
        // from renaming a task). Otherwise close only this Tasks window.
        Keys.onEscapePressed: function(event) {
            if (!root.menuOpen)
                return;
            root.menuOpen = false;
            event.accepted = true;
        }

        fillColor: Colors.black
        fillOpacity: 0.95
        borderColor: Colors.cyan
        borderWidth: 1
        radius: 0

        glowVisible: root.menuOpen
        glowColor: Colors.cyan

        Rectangle {
            id: tasksHeader
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 56
            color: "transparent"

            GohuText {
                anchors.left: parent.left
                anchors.leftMargin: 14
                anchors.right: tasksResizeCube.left
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                text: "TASKS // " + root.activeMode.label
                font.pixelSize: 17
                font.bold: true
                color: Colors.magenta
                elide: Text.ElideRight
            }

            // FinanceW's up/down ActionButtons, scoped to this one TASKS window.
            // Tesseract replaces the former down/up (or narrow/widen) pair:
            // left click / wheel up = grow (+1), right click / wheel down =
            // shrink (-1), each gated by that direction's former limit.
            ResizeCubeButton {
                id: tasksResizeCube
                anchors.right: feedBadge.left
                anchors.rightMargin: 7
                anchors.verticalCenter: parent.verticalCenter
                managementEnabled: true
                readonly property bool canShrink: root.chassisLevel !== "compact"
                readonly property bool canGrow: root.chassisLevel !== "large"
                available: canShrink || canGrow
                onResizeStepRequested: (delta) => {
                    if (delta > 0 && canGrow) {
                        root.expandChassis();
                    } else if (delta < 0 && canShrink) {
                        root.collapseChassis();
                    }
                }
            }

            // Local store health for TASKS; reserved pages have no feed.
            Rectangle {
                id: feedBadge
                width: 68
                height: 26
                anchors.right: closeButton.left
                anchors.rightMargin: 7
                anchors.verticalCenter: parent.verticalCenter
                color: Colors.dark
                border.width: 1
                border.color: root.feedColor

                GohuText {
                    anchors.centerIn: parent
                    text: root.feedStatus
                    visible: !notesSaveProgress.active
                    font.pixelSize: 9
                    color: root.feedColor
                }
                Loader {
                    id: notesSaveProgress
                    anchors.fill: parent
                    active: root.menuOpen && root.activeMode.id === "notes"
                            && root.notesStoreState === "saving"
                    sourceComponent: Component {
                        EnergyProgressFace {
                            variant: "tron"
                            phase: "running"
                            progressMode: "indeterminate"
                            caption: "SAVING"
                        }
                    }
                }
            }

            CrossCloseButton {
                id: closeButton
                anchors.right: parent.right
                anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                Accessible.name: "Close Tasks menu"
                onCloseRequested: root.menuOpen = false
            }
        }

        Rectangle {
            id: tasksDivider
            anchors.top: tasksHeader.bottom
            anchors.left: parent.left
            anchors.leftMargin: 12
            anchors.right: parent.right
            anchors.rightMargin: 12
            height: 2
            color: Colors.cyan
        }

        // Shared main-mode rail, following FinanceW's vertical arrangement.
        // ModeButton owns its hover/selected/click effects; borders are off.
        Column {
            id: mainModeRail
            anchors.top: tasksDivider.bottom
            anchors.topMargin: 12
            anchors.left: parent.left
            anchors.leftMargin: 8
            width: 104
            spacing: 6

            Repeater {
                model: root.mainModes

                ModeButton {
                    required property var modelData
                    required property int index
                    width: mainModeRail.width
                    height: 56
                    textOnly: true
                    labelText: modelData.label
                    labelFontSize: 12
                    bordered: false
                    selected: root.selectedMainModeIndex === index
                    keyboardActive: root.standardModeKeysAvailable
                    keyboardSelected: root.keyboardModeCursor === index
                    // Preserve the original pointer path and editor focus.
                    // Only a keyboard activation explicitly selects the
                    // highlighted item; clicking does not steal input focus.
                    onTriggered: root.selectMainMode(index)
                }
            }
        }

        // Navigation/content separator, aligned to the existing mode rail.
        // Independent flat glow under a crisp cyan rule, no extra focus target.
        Rectangle {
            id: mainModeRailGlow
            anchors.top: mainModeRail.top
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 14
            anchors.left: mainModeRail.right
            anchors.leftMargin: 5
            width: 6
            color: Colors.cyan
            opacity: 0.12
        }
        Rectangle {
            id: mainModeVerticalDivider
            anchors.top: mainModeRail.top
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 14
            anchors.horizontalCenter: mainModeRailGlow.horizontalCenter
            width: 1
            color: Colors.cyan
        }

        // Shared content frame, with a live local editor only in TASKS mode.
        Item {
            id: mainModeContent
            anchors.top: tasksDivider.bottom
            anchors.topMargin: 12
            anchors.left: mainModeRail.right
            anchors.leftMargin: 16
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 14

            WidgetContentKeyboardNavigator {
                id: tasksContentKeys
                anchors.fill: parent
                contentRoot: mainModeContent
                navigationActive: root.standardModeKeysAvailable
            }

            Column {
                visible: root.activeMode.id !== "tasks" && root.activeMode.id !== "today"
                         && root.activeMode.id !== "projects"
                         && root.activeMode.id !== "planner"
                         && root.activeMode.id !== "sync"
                         && root.activeMode.id !== "notes"
                anchors.centerIn: parent
                width: parent.width
                spacing: 12

                GohuText {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    text: root.activeMode.emptyTitle
                    font.pixelSize: 16
                    font.bold: true
                    color: Colors.white
                }

                GohuText {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    text: root.activeMode.emptyDetail
                    font.pixelSize: 11
                    color: Colors.cyan
                }
            }

            // The same presentation already used by ApolloHub's To-do tile.
            // Explicit clicks initiate the single store's guarded, atomic
            // asynchronous writes. A pending write is never called "saved".
            ApolloHubTodoMini {
                id: taskEditor
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: Math.min(
                    root.chassisLevel === "compact" ? 350
                    : root.chassisLevel === "expanded" ? 480 : 640,
                    mainModeContent.height * 0.55)
                visible: root.menuOpen && root.activeMode.id === "tasks"
                taskScrollbarEnabled: true
                // First Escape exits the prompt; the next reaches tasksFrame
                // and closes this window. Never discard the unsaved add draft.
                onEntryEscapeReleased: {
                    if (root.menuOpen)
                        tasksFrame.forceActiveFocus();
                }
                todoStore: ApolloHubTodoStore
                todoSnapshot: ApolloHubTodoStore.snapshot
                onTaskSelected: function(taskId) {
                    taskDetails.chooseTask(taskId);
                }
            }

            TaskDetailsPane {
                id: taskDetails
                anchors.top: taskEditor.bottom
                anchors.topMargin: 10
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                visible: root.menuOpen && root.activeMode.id === "tasks"
                todoStore: ApolloHubTodoStore
                todoSnapshot: ApolloHubTodoStore.snapshot
            }

            // NOTES is a second presentation of the existing local notebook.
            // Keep its draft mounted across mode, size and window changes.
            ApolloHubNotesMini {
                id: taskNotes
                todoStore: ApolloHubTodoStore
                onOpenImportedTasks: root.selectMainMode(0)
                fullNotebookMode: true
                anchors.fill: parent
                visible: root.menuOpen && root.activeMode.id === "notes"
                notesStore: ApolloHubNotesStore
                notesSnapshot: ApolloHubNotesStore.snapshot
            }

            // TODAY is a view of existing due dates, not another task store.
            TaskTodayPane {
                id: taskToday
                anchors.fill: parent
                visible: root.menuOpen && root.activeMode.id === "today"
                todoSnapshot: ApolloHubTodoStore.snapshot
                onOpenTaskRequested: function(taskId) {
                    root.selectMainMode(0);
                    taskDetails.chooseTask(taskId);
                }
            }

            // Local project groups and task assignment share the one Hub
            // task store. These are not remote GitHub Projects records.
            TaskProjectsPane {
                id: taskProjects
                anchors.fill: parent
                visible: root.menuOpen && root.activeMode.id === "projects"
                todoStore: ApolloHubTodoStore
                todoSnapshot: ApolloHubTodoStore.snapshot
                onOpenTaskRequested: function(taskId) {
                    root.selectMainMode(0);
                    taskDetails.chooseTask(taskId);
                }
            }

            // PLANNER M3 is a read-only local calendar over the existing Hub
            // task snapshot. OPEN reuses TASKS details, without new persistence.
            TaskPlannerPane {
                id: taskPlanner
                anchors.fill: parent
                visible: root.menuOpen && root.activeMode.id === "planner"
                todoSnapshot: ApolloHubTodoStore.snapshot
                todoStore: ApolloHubTodoStore
                onOpenTaskRequested: function(taskId) {
                    root.selectMainMode(0);
                    taskDetails.chooseTask(taskId);
                }
            }

            // M9a SYNC Overview exposes local mapping and a navigation route
            // to GitW's EXISTING GitHub Projects surface. No remote service
            // or write capability is attached to this window.
            TaskSyncConnectionsPane {
                id: taskSyncConnections
                anchors.fill: parent
                visible: root.menuOpen && root.activeMode.id === "sync"
                todoSnapshot: ApolloHubTodoStore.snapshot
                // M13s: live booleans only. No draft plaintext, task ID, key
                // or editor text leaves either editor component.
                editorSignals: ({
                    entryDirty: taskEditor.unsavedLocalEntryDraft,
                    detailsDirty: taskDetails.dirty,
                    entrySavePending: taskEditor.pendingWriteKind !== "",
                    detailsSavePending: taskDetails.pendingWrite,
                    sourceState: ApolloHubTodoStore.storageState
                })
                onOpenGithubProjectsRequested: root.openGithubProjectsRequested()
            }
        }
    }
}
