import QtQuick
import Quickshell
import Quickshell.Wayland
import "TasksChassisPolicy.js" as TasksChassisPolicy
import "ApolloMixerSizePolicy.js" as CustomSize
import "../components"
import "hub"
import "tasks"
import qs.services.hub

// TASKS M3: reuses Hub's local checklist editor and single guarded store.
// Other modes remain placeholders. Keep the window mapped with an empty
// input mask while closed to avoid layer-shell remapping crashes.
PanelWindow {
    id: root

    // Presentation only: a USB-C target is never an audio plug or a file action.
    readonly property var usbCPatchPort: {
        const pose = notesUsbC.poseIn(root.contentItem,Qt.point(root.margins.left,root.margins.top));
        return {
            id: "notes:usb-c",
            connector: "usb-c",
            point: pose?.point ?? Qt.point(-1,-1),
            outward: pose?.outward ?? Qt.point(0,-1),
            visible: !!pose && !!root.screen && notesUsbC.visible,
            screen: root.screen
        };
    }

    property var knowledgeReferenceOpener: null
    property bool menuOpen: false
    property var geometryStore:null
    readonly property alias placementOwner:placement
    property real dockCenterX: 0
    property real chassisTopY: 0
    signal openGithubProjectsRequested()

    // One mapped window and one store. A sizing tick changes presentation only.
    property int resizeTick: 0
    readonly property int glowGutter: 12
    readonly property int frameTopInset: 9 // shared visible top line
    readonly property int bottomScreenGap: 12 // retain TASKS compact gutter
    readonly property int displayWidth: screen ? screen.width : 456
    readonly property int displayHeight: screen ? screen.height : 768
    readonly property var managedSizeIds: ["compact", "expanded", "tall", "large"]
    readonly property var resizeKnots: managedSizeIds.map(level => {
        const tall = level === "tall";
        const frame = TasksChassisPolicy.frame(
            tall ? "large" : level,
            tall ? Math.min(displayWidth, 660 + 2 * glowGutter) : displayWidth,
            tall ? Math.min(displayHeight, 1180 + frameTopInset + bottomScreenGap) : displayHeight,
            glowGutter, frameTopInset, bottomScreenGap
        );
        return {width: frame.width, height: frame.height, right: 0};
    })
    readonly property var chassisFrame: CustomSize.frameAt(resizeTick, resizeKnots)
    readonly property var editorHeightKnots: [350, 480, 560, 640].map(height => ({
        width: 0, height: height, right: 0
    }))
    readonly property int editorHeightLimit: CustomSize.frameAt(resizeTick, editorHeightKnots).height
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
        root.menuOpen && tasksFrame.activeFocus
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
    readonly property var productionProvider: ApolloHubTodoStore.sqliteProviderR3p4b
    readonly property bool storageReviewNeeded: !ApolloHubTodoStore.legacyAllowedR3p7
        && (!productionProvider || !productionProvider.started || productionProvider.failed
            || productionProvider.awaiting === 0)
    readonly property string notesStoreState: ApolloHubNotesStore.snapshot.state
    readonly property string feedStatus:
        activeMode.id === "notes" ? (notesStoreState === "ready" || notesStoreState === "empty" ? "LOCAL"
            : notesStoreState === "saving" ? "SAVING"
            : (notesStoreState === "loading" || notesStoreState === "unchecked") ? "READING"
            : notesStoreState === "unsupported" ? "UNSUP" : "LOCKED")
        : activeMode.id === "sync" ? "PREVIEW"
        : activeMode.id !== "tasks" && activeMode.id !== "today"
        && activeMode.id !== "projects"
        && activeMode.id !== "planner" ? "NO FEED"
        : storageReviewNeeded ? (ApolloHubTodoStore.startupRouteR3p7 === "CHECKING" ? "READING"
            : ApolloHubTodoStore.sqliteSelectedR3p4b ? "REVIEW" : "LOCKED")
        : taskStoreState === "ready" || taskStoreState === "empty" ? "LOCAL"
        : taskStoreState === "saving" ? "SAVING"
        : taskStoreState === "loading" ? "READING"
        : taskStoreState === "unsupported" ? "UNSUP"
        : "LOCKED"
    readonly property color feedColor:
        feedStatus === "LOCAL" || feedStatus === "PREVIEW" ? Colors.cyan
        : feedStatus === "SAVING" ? Colors.magenta
        : Colors.orange

    // Explicit menu handoff. The existing notebook is the sole draft owner.
    function openSelectedTextDraft(text) {
        if (typeof text !== "string" || !text.length) return false;
        selectMainMode(mainModes.findIndex(mode => mode.id === "notes"));
        menuOpen = true;
        return taskNotes.requestSelectedTextDraft(text);
    }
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

    function requestChassisTick(tick) {
        if (!menuOpen || !placement.ready || placement.dimensionLocked || !CustomSize.validTick(tick) || tick === resizeTick)
            return false;
        resizeTick = tick;
        return true;
    }

    function requestChassisLevel(level) {
        const index = managedSizeIds.indexOf(level);
        return index >= 0 && requestChassisTick(CustomSize.stops[index]);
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
    ManagedTopLeftPlacement {
        id:placement
        widgetId:"tasks";geometryStore:root.geometryStore;outputScreen:root.screen;open:root.menuOpen
        movable:true
        footprint:({width:root.implicitWidth,height:root.implicitHeight})
        usableArea:root.screen?({x:0,y:0,width:root.screen.width,height:root.screen.height}):null
        defaultOrigin:Qt.point(TasksChassisPolicy.leftMargin(root.dockCenterX,root.screen?root.screen.width:root.implicitWidth,root.implicitWidth),
            TasksChassisPolicy.topMargin(root.chassisTopY,root.screen?root.screen.height:root.implicitHeight,root.implicitHeight, root.glowGutter))
        allowedLevels:root.managedSizeIds
        storedLevel:root.managedSizeIds[CustomSize.stops.indexOf(root.resizeTick)]||""
        restoreLevel:level=>{const i=root.managedSizeIds.indexOf(level);if(i<0)return false;root.resizeTick=CustomSize.stops[i];return true;}
    }
    margins {
        top: placement.top
        left: placement.left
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

    MediaDeckUsbCSocket {
        id: notesUsbC

        objectName: "notesUsbCSocket"
        parent: tasksFrame
        width: 28
        height: width * 8 / 34
        x: (tasksFrame.width - width) / 2
        y: -height + 0.15
        z: 12
        visible: root.menuOpen && root.activeMode.id === "notes"
        enabled: false
        source: "../assets/icons/hifi-usbc-receptacle.svg"
        sourceSize: Qt.size(56, 14)
        Accessible.role: Accessible.Graphic
        Accessible.name: "Notes USB-C receptacle (visual only)"
    }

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
            if (taskUndo.activeScope && taskUndo.matches(event)) { event.accepted=true; return; }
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
            if (taskUndo.trigger(event)) { event.accepted=true; return; }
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
            if (!tasksFrame.dismissMenus()) root.menuOpen = false;
            event.accepted = true;
        }

        fillColor: Colors.black
        fillOpacity: 0.95
        borderColor: Colors.cyan
        borderWidth: 1
        radius: 0

        glowVisible: root.menuOpen
        glowColor: Colors.cyan

        managed: true
        widgetName: "TASKS"
        widgetHeading: "TASKS // " + root.activeMode.label
        managedHeadingColor: Colors.magenta
        managedDividerColor: Colors.cyan
        soulExplanation: "Tasks and Notes share the existing local Hub stores. Each editor retains its own draft and write confirmation."
        prismExplanation: "Cyan identifies the local Tasks workspace. Magenta identifies its active mode and saving state. The feed badge reports actual storage status."
        currentSize: root.managedSizeIds[CustomSize.stops.indexOf(root.resizeTick)] || "custom"
        tesseractResizeParent: true
        tesseractResizeProgress: root.resizeTick
        tesseractResizeStops: root.managedSizeIds.map((level, index) => ({
            tick: CustomSize.stops[index], label: level.toUpperCase()
        }))
        onManagedResizeProgressRequested: tick => root.requestChassisTick(tick)
        sizeOptions: root.managedSizeIds.map(level => ({
            id: level, label: level.toUpperCase()
        }))
        onManagedSizeRequested: level => root.requestChassisLevel(level)
        geometryReady:placement.ready
        positionSupported:placement.movable
        geometryOutputName:root.screen?root.screen.name:""
        geometryOutput:placement.output;geometryArea:placement.usableArea;geometryFootprint:placement.footprint
        managedTitlePosition:placement.titleMargins;managedTitleDragObjectName:"tasksPositionDrag"
        managedTitleDragSubmit:(operation,args)=>placement.submit(operation,args)
        positionCustom:placement.custom;positionReadout:placement.custom?"CUSTOM":"DOCK DEFAULT"
        lockSupported:true;positionLocked:placement.positionLocked;dimensionLocked:placement.dimensionLocked
        onManagedPositionRequested:(output,x,y)=>placement.request(output,x,y)
        onManagedPositionResetRequested:placement.reset()
        onManagedLocksRequested:(position,dimensions)=>placement.locks(position,dimensions)
        persistenceSupported:!!root.geometryStore;persistenceAvailable:placement.saveAvailable
        persistenceDeferred:placement.deferred;persistenceReadout:placement.readout
        onManagedGeometrySaveRequested:replace=>placement.save(replace)
        onManagedCloseRequested: root.menuOpen = false
        managedHeaderExtras: Component {
            Item {
                implicitWidth: 68
                Rectangle {
                    id: feedBadge
                    implicitWidth: 68
                    width: implicitWidth
                    height: 26
                    anchors.verticalCenter: parent.verticalCenter
                    color: Colors.dark
                    border.width: 1
                    border.color: root.feedColor
    
                    TaskGlowText {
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
            }
        }

        managedBodyItem: tasksBody
        Item {
            id: tasksBody
            parent: tasksFrame.managedBodyHost
            anchors.fill: parent
        // Shared main-mode rail, following FinanceW's vertical arrangement.
        // ModeButton owns its hover/selected/click effects; borders are off.
        Column {
            id: mainModeRail
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.leftMargin: 0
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
            anchors.bottomMargin: 2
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
            anchors.bottomMargin: 2
            anchors.horizontalCenter: mainModeRailGlow.horizontalCenter
            width: 1
            color: Colors.cyan
        }

        // Shared content frame, with a live local editor only in TASKS mode.
        Item {
            id: mainModeContent
            anchors.top: parent.top
            anchors.left: mainModeRail.right
            anchors.leftMargin: 16
            anchors.right: parent.right
            anchors.rightMargin: 0
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 2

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

                TaskGlowText {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    text: root.activeMode.emptyTitle
                    font.pixelSize: 16
                    font.bold: true
                    color: Colors.white
                }

                TaskGlowText {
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
                selectedTextDraftHandoff: function(destination, text) {
                    return SelectedTextDraftRouter.request(destination, text);
                }
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: Math.min(
                    root.editorHeightLimit,
                    mainModeContent.height * 0.55)
                visible: root.menuOpen && !root.storageReviewNeeded && root.activeMode.id === "tasks"
                taskScrollbarEnabled: true
                fullSelectedTaskFace:true
                // First Escape exits the prompt; the next reaches tasksFrame
                // and closes this window. Never discard the unsaved add draft.
                onEntryEscapeReleased: {
                    if (root.menuOpen)
                        tasksFrame.forceActiveFocus();
                }
                todoStore: ApolloHubTodoStore.consumerStore
                todoSnapshot: ApolloHubTodoStore.snapshot
                selectedTaskId: taskDetails.selectedTaskId
                onTaskSelected: function(taskId) {
                    taskDetails.chooseTask(taskId);
                    if (taskDetails.selectedTaskId === taskId)
                        tasksFrame.forceActiveFocus();
                }
            }

            TaskUndoShortcut {
                id: taskUndo
                provider: ApolloHubTodoStore.consumerStore
                activeScope: root.menuOpen && !root.storageReviewNeeded && root.activeMode.id === "tasks"
                cleanEditors: !taskEditor.unsavedLocalEntryDraft && !taskDetails.dirty
                    && taskEditor.pendingWriteKind === "" && !taskDetails.pendingWrite
                onFeedback: message=>taskEditor.feedback=message
            }

            TaskDetailsPane {
                id: taskDetails
                selectedTextDraftHandoff: function(destination, text) {
                    return SelectedTextDraftRouter.request(destination, text);
                }
                anchors.top: taskEditor.bottom
                anchors.topMargin: 10
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                visible: root.menuOpen && !root.storageReviewNeeded && root.activeMode.id === "tasks"
                todoStore: ApolloHubTodoStore.consumerStore
                todoSnapshot: ApolloHubTodoStore.snapshot
            }

            // NOTES is a second presentation of the existing local notebook.
            // Keep its draft mounted across mode, size and window changes.
            ApolloHubNotesMini {
                id: taskNotes
                knowledgeReferenceOpener: root.knowledgeReferenceOpener
                loadNotebookWhenVisible: true
                todoStore: ApolloHubTodoStore.consumerStore
                onOpenImportedTasks: root.selectMainMode(0)
                fullNotebookMode: true
                anchors.fill: parent
                visible: root.menuOpen && root.activeMode.id === "notes"
                notesStore: ApolloHubNotesStore
                notesSnapshot: ApolloHubNotesStore.snapshot
                // Optional ordinary-source admission from Red's selectable
                // text package. No requirement on lean/older menu builds.
                Binding {
                    target: taskNotes
                    property: "selectedTextDraftHandoff"
                    when: "selectedTextDraftHandoff" in taskNotes
                    value: function(destination, text) {
                        return SelectedTextDraftRouter.request(destination, text);
                    }
                }
            }

            // TODAY is a view of existing due dates, not another task store.
            TaskTodayPane {
                id: taskToday
                selectedTextDraftHandoff: function(destination, text) {
                    return SelectedTextDraftRouter.request(destination, text);
                }
                anchors.fill: parent
                visible: root.menuOpen && !root.storageReviewNeeded && root.activeMode.id === "today"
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
                selectedTextDraftHandoff: function(destination, text) {
                    return SelectedTextDraftRouter.request(destination, text);
                }
                anchors.fill: parent
                visible: root.menuOpen && !root.storageReviewNeeded && root.activeMode.id === "projects"
                todoStore: ApolloHubTodoStore.consumerStore
                todoSnapshot: ApolloHubTodoStore.snapshot
                folderPersistentHost: !ApolloHubTodoStore.legacyAllowedR3p7
                    ? ApolloHubTodoStore.consumerStore.folderStoreFor(selectedProjectId) : null
                onOpenTaskRequested: function(taskId) {
                    root.selectMainMode(0);
                    taskDetails.chooseTask(taskId);
                }
            }

            // PLANNER M3 is a read-only local calendar over the existing Hub
            // task snapshot. OPEN reuses TASKS details, without new persistence.
            TaskPlannerPane {
                id: taskPlanner
                selectedTextDraftHandoff: function(destination, text) {
                    return SelectedTextDraftRouter.request(destination, text);
                }
                anchors.fill: parent
                visible: root.menuOpen && !root.storageReviewNeeded && root.activeMode.id === "planner"
                todoSnapshot: ApolloHubTodoStore.snapshot
                todoStore: ApolloHubTodoStore.consumerStore
                onOpenTaskRequested: function(taskId) {
                    root.selectMainMode(0);
                    taskDetails.chooseTask(taskId);
                }
            }

            TaskProductionReviewPane {
                anchors.fill: parent
                visible: root.menuOpen && root.storageReviewNeeded
                    && ["tasks","today","projects","planner"].includes(root.activeMode.id)
                startupRoute: ApolloHubTodoStore.startupRouteR3p7
                widgetOpen: root.menuOpen
                provider: root.productionProvider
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
                    sourceState: ApolloHubTodoStore.consumerStore.storageState
                })
                onOpenGithubProjectsRequested: root.openGithubProjectsRequested()
            }
        }
        }
    }
}
