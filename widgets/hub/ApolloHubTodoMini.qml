import QtQuick
import "../../components"
import "../tasks"
import "../../services/hub/TaskSaveTicketContractM12o.js" as TicketContract
import "TaskHubTicketPresenterM12p.js" as TicketPresenter

// B7 personal checklist UI. One injected ApolloHubTodoStore owns ALL data
// and atomic writes. This component never creates files, timers, or services.
// Store methods only start asynchronous writes; SAVING is not SAVED.
Item {
    id: todoMini

    property var todoStore: null
    // Standalone host admits draft handoff; compact Hub is unchanged.
    property var selectedTextDraftHandoff: null
    property var todoSnapshot: null
    // Enabled only by the standalone TASKS page; ApolloHub's mini tile
    // keeps its existing wheel-scrolling layout and no additional rail.
    property bool taskScrollbarEnabled: false
    // The standalone TASKS surface owns the full selected-row treatment.
    // Hub remains a compact ordinary checklist, without this selection face.
    property bool fullSelectedTaskFace:false
    readonly property int taskGlowGutter: taskScrollbarEnabled ? 12 : 0
    readonly property Item entryInput: entryPrompt.editor
    property string editingTaskId: ""
    property string savedAddDraft: ""
    property string confirmDeleteId: ""
    property var pendingBurn: null
    function finishPendingBurn(ok,reason){
        const receipt=pendingBurn;pendingBurn=null;
        if(receipt&&receipt.button)receipt.button.finishBurn(receipt.key,receipt.token,ok,reason);
        if(receipt&&ok)burnReceiptLayer.showReceipt(receipt.presentation);
        if(receipt&&!ok)feedback=reason;
    }
    property string pendingWriteKind: ""
    // Selection is owned by the standalone details pane; the compact tile
    // does not independently select or overwrite a dirty detail draft.
    property string selectedTaskId: ""
    property string pendingDoneId: ""
    property bool pendingDoneValue: false
    property string feedback: ""

    // M12p: disabled integration seam only. A production ticket producer has
    // NOT been authorized. Nothing in the running UI can enable this switch.
    readonly property bool ticketUiEnabled: false
    property var ticketProducer: null
    property var activeSaveTicket: null

    signal textFocusChanged(bool focused)
    // Only emitted on an explicit Escape from the NEW TASK / rename input.
    // A standalone host may reclaim panel focus for a second Escape.
    signal entryEscapeReleased()
    // Optional host navigation into richer task details. Hub remains unchanged.
    signal taskSelected(string taskId)

    readonly property string storeState:
        todoSnapshot && todoSnapshot.state ? String(todoSnapshot.state) : "loading"
    readonly property bool writable:
        todoStore !== null && todoSnapshot !== null
        && todoSnapshot.writable === true
        && (storeState === "ready" || storeState === "empty")
        && pendingWriteKind === ""
    readonly property var entries:
        todoSnapshot && Array.isArray(todoSnapshot.items) ? todoSnapshot.items : []
    readonly property int remaining:
        todoSnapshot && Number.isInteger(todoSnapshot.remaining)
        ? Math.max(0, todoSnapshot.remaining) : 0
    readonly property int total:
        todoSnapshot && Number.isInteger(todoSnapshot.total)
        ? Math.max(0, todoSnapshot.total) : 0
    readonly property bool editingTitle: editingTaskId.length > 0
    // M13s: status-only signal for TASKS recovery readiness. Never exposes
    // title or editor contents. The Hub tile keeps all existing editing
    // and saving behavior. Pending asynchronous writes are tracked separately.
    readonly property bool unsavedLocalEntryDraft: {
        if (pendingWriteKind !== "")
            return false;
        if (!editingTitle)
            return entryInput.text.length > 0;
        for (var i = 0; i < entries.length; ++i) {
            if (String(entries[i].id) === editingTaskId)
                return entryInput.text !== String(entries[i].title || "");
        }
        // Missing target is not evidence that the edit is safely saved.
        return entryInput.text.length > 0;
    }
    readonly property bool titleValid: entryInput.text.trim().length > 0
        && entryInput.text.trim().length <= 160
        && !/[\x00-\x1f\x7f]/.test(entryInput.text)
    readonly property string statusLine: {
        if (storeState === "saving")
            return "TO-DO // SAVING // NOT YET CONFIRMED";
        if (storeState === "error" || storeState === "unsupported")
            return "TO-DO // " + storeState.toUpperCase() + " // WRITES LOCKED";
        if (storeState === "loading")
            return "TO-DO // LOADING";
        if (feedback.length)
            return "TO-DO // " + feedback;
        return "TO-DO // " + remaining + " OPEN / " + total + " TOTAL";
    }

    onTodoSnapshotChanged: {
        if (ticketUiEnabled) {
            processTicketEvent(null);
            return;
        }
        if (pendingWriteKind === "")
            return;
        // Inspect this notification's actual snapshot, not a derived
        // property that may still hold the previous state during delivery.
        const observedState = todoSnapshot && todoSnapshot.state
                              ? String(todoSnapshot.state) : "loading";
        // Only the store's completed onSaved transition confirms a write.
        if (observedState === "ready" || observedState === "empty") {
            if (pendingWriteKind === "add")
                entryInput.text = "";
            if (pendingWriteKind === "rename") {
                editingTaskId = "";
                entryInput.text = savedAddDraft;
                savedAddDraft = "";
            }
            if (pendingWriteKind === "remove") {
                const absent=pendingBurn && !(todoSnapshot.items||[]).some(row=>String(row.id)===pendingBurn.id);
                finishPendingBurn(!!absent,absent?"":"REMOVAL NOT VERIFIED");
                confirmDeleteId = "";
            }
            const doneConfirmed = pendingWriteKind !== "done"
                || (todoSnapshot.items || []).some(row =>
                    String(row.id) === pendingDoneId && row.done === pendingDoneValue);
            pendingDoneId = "";
            pendingWriteKind = "";
            if(!feedback.length||!doneConfirmed)feedback = doneConfirmed ? "" : "COMPLETION NOT VERIFIED";
        } else if (observedState === "error" || observedState === "unsupported") {
            // Keep unsaved input and any confirmation on disk failure.
            // The retained authoritative row replaces speculative feedback.
            if(pendingWriteKind==="remove")finishPendingBurn(false,"SAVE NOT VERIFIED // RECHECK TASK");
            pendingDoneId = "";
            pendingWriteKind = "";
        }
    }

    // This is a future QML-consumer adapter, not the persistence authority.
    // M12o's current disabled facade always refuses admission. An eventual
    // approved producer must return the ticket ID and expected FULL view,
    // and may not synchronously emit completion during submit().
    function requestSaveTicket(kind, method, args, draft) {
        if (!ticketUiEnabled || !ticketProducer || !writable)
            return false;
        var admission;
        try {
            admission = ticketProducer.submit("HUB", method,
                                              {args:args, draft:draft});
        } catch(e) { return false; }
        var intent = TicketPresenter.begin(TicketContract, kind, method,
                                           admission, todoSnapshot, draft);
        if (!intent) return false;
        activeSaveTicket = intent;
        pendingWriteKind = kind;
        feedback = "SAVING // TICKET PENDING";
        return true;
    }

    function processTicketEvent(event) {
        if (!ticketUiEnabled || !activeSaveTicket || pendingWriteKind === "")
            return;
        var result = TicketPresenter.advance(TicketContract, activeSaveTicket,
                                              event, todoSnapshot);
        activeSaveTicket = result.pending;
        if (result.effect === "CLEAR_DRAFT") {
            var kind = pendingWriteKind;
            if (kind === "add") entryInput.text = "";
            if (kind === "rename") {
                editingTaskId = "";
                entryInput.text = savedAddDraft;
                savedAddDraft = "";
            }
            if (kind === "remove") {finishPendingBurn(!!pendingBurn&&!(todoSnapshot.items||[]).some(row=>String(row.id)===pendingBurn.id),"REMOVAL NOT VERIFIED");confirmDeleteId = "";}
            pendingWriteKind = "";
            feedback = "";
        } else if (result.effect === "KEEP_DRAFT_FINAL") {
            // Failed/uncertain result must never erase text or delete choice.
            pendingWriteKind = "";
            feedback = "SAVE NOT VERIFIED // DRAFT KEPT";
            if(pendingBurn)finishPendingBurn(false,feedback);
        }
    }

    Connections {
        target: todoMini.ticketUiEnabled ? todoMini.ticketProducer : null
        function onTicketEvent(event) {todoMini.processTicketEvent(event);}
    }

    onVisibleChanged: {
        if (!visible) {
            entryInput.focus = false;
            textFocusChanged(false);
        }
    }

    function cancelRename() {
        if (pendingWriteKind !== "")
            return;
        editingTaskId = "";
        entryInput.text = savedAddDraft;
        savedAddDraft = "";
        entryInput.focus = false;
    }

    function startRename(task) {
        if (!writable || !task || !task.id)
            return;
        confirmDeleteId = "";
        if (!editingTitle)
            savedAddDraft = entryInput.text;
        editingTaskId = String(task.id);
        entryInput.text = String(task.title || "");
        feedback = "";
        entryInput.forceActiveFocus();
        entryInput.selectAll();
    }

    function commitText() {
        if (!writable || !titleValid)
            return;
        const value = entryInput.text;
        const kind = editingTitle ? "rename" : "add";
        const target = editingTaskId;
        if (ticketUiEnabled) {
            const method = kind === "rename" ? "renameTask" : "addTask";
            if (!requestSaveTicket(kind, method,
                    kind === "rename" ? {id:target,title:value} : {title:value},
                    {input:value,target:target,previousAddText:savedAddDraft}))
                feedback = "TICKET NOT ADMITTED // DRAFT KEPT";
            return;
        }
        pendingWriteKind = kind;
        const started = kind === "rename"
            ? todoStore.renameTask(target, value)
            : todoStore.addTask(value);
        if (!started) {
            pendingWriteKind = "";
            feedback = "ACTION REJECTED";
        }
        // Do not clear the typed text here: stage() is NOT a saved file.
    }

    function toggleDone(task) {
        if (!writable || !task)
            return;
        if (ticketUiEnabled) {
            if (!requestSaveTicket("done","setTaskDone",
                    {id:task.id,done:task.done !== true},
                    {taskId:task.id,wasDone:task.done}))
                feedback = "TICKET NOT ADMITTED // DRAFT KEPT";
            return;
        }
        pendingDoneId = String(task.id);
        pendingDoneValue = task.done !== true;
        pendingWriteKind = "done";
        if (!todoStore.setTaskDone(task.id, pendingDoneValue)) {
            pendingDoneId = "";
            pendingWriteKind = "";
            feedback = "ACTION REJECTED";
        }
    }

    function requestDelete(task) {
        if (!writable || !task)
            return;
        // First click only arms confirmation. Never delete on selection.
        confirmDeleteId = String(task.id);
        feedback = "";
    }

    function taskBurnKey(task){return task?JSON.stringify([String(task.id),String(task.title||""),task.done===true,String(task.projectId||""),String(task.updatedAt||""),String(task.revision||"")]):"";}
    function confirmDelete(task,button,key,token) {
        if (!writable || !task || confirmDeleteId !== String(task.id) || !button || key!==button.burnTargetKey)
            return false;
        const current=entries.find(row=>String(row.id)===String(task.id));
        if(!current||taskBurnKey(current)!==key)return false;
        pendingBurn={button:button,key:key,token:token,id:String(task.id),presentation:burnReceiptLayer.capture(button)};
        if (ticketUiEnabled) {
            if (!requestSaveTicket("remove","removeTask",
                    {id:task.id,confirmed:true},
                    {taskId:task.id,deleteConfirmed:true}))
                {feedback = "TICKET NOT ADMITTED // DRAFT KEPT";finishPendingBurn(false,feedback);return false;}
            return true;
        }
        pendingWriteKind = "remove";
        // Backend refuses deletion without this explicit confirmed=true.
        if (!todoStore.removeTask(task.id, true)) {
            pendingWriteKind = "";
            feedback = "ACTION REJECTED";finishPendingBurn(false,feedback);return false;
        }
        return true;
    }

    // One right-hand control rail: RELOAD directly over ADD/SAVE, equal
    // widths and one aligned right edge. The count stays left and the
    // entry field stays opposite ADD; no extra vertical row is added.
    Item {
        id: editorArea
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: 44

        Column {
            id: controlStack
            anchors.top: parent.top
            anchors.right: parent.right
            width: 47
            spacing: 3

            ActionButton {
                id: reloadButton
                objectName:"todoReload"
                width: parent.width
                height: 20
                trackLabelGlowLocally: true
                softGlowEnabled: false
                labelPixelSize: 9
                repeatArtwork: true
                repeatLifecycle: todoMini.todoStore?.reloadLifecycle ?? null
                label: "RELOAD"; accentColor: Colors.yellow
                // Explicit recovery; never discard an in-flight save.
                available: todoMini.todoStore !== null
                           && todoMini.todoStore.reloadAvailable !== false
                           && todoMini.storeState !== "saving"
                           && todoMini.pendingWriteKind === ""
                onLeftClicked: {
                    if (todoMini.todoStore && todoMini.todoStore.reloadFromDisk()) {
                        todoMini.confirmDeleteId = "";
                        todoMini.feedback = "";
                    }
                }
            }

            ActionButton {
                id: submitButton
                width: parent.width
                height: 21
                trackLabelGlowLocally: true
                softGlowEnabled: false
                labelPixelSize: 10
                label: todoMini.editingTitle ? "SAVE" : "ADD"
                accentColor: Colors.green
                available: todoMini.writable && todoMini.titleValid
                onLeftClicked: todoMini.commitText()
            }
        }

        TaskSelectableGlowText {
            surfaceSelectable: todoMini.taskScrollbarEnabled
            // Raw owner diagnostic may contain provider-specific text.
            // It is local-copy only, not routed into another draft.
            selectedTextDraftHandoff: todoMini.storeState === "error" || todoMini.storeState === "unsupported"
                ? null : todoMini.selectedTextDraftHandoff
            id: countRow
            anchors.left: parent.left
            anchors.right: controlStack.left
            anchors.rightMargin: 5
            anchors.top: parent.top
            height: 17
            verticalAlignment: Text.AlignVCenter
            font.pixelSize: 10
            color: todoMini.storeState === "error"
                   || todoMini.storeState === "unsupported" ? Colors.orange : Colors.cyan
            elide: Text.ElideRight
            text: todoMini.storeState === "error"
                  || todoMini.storeState === "unsupported"
                  ? "STORAGE // " + String(todoMini.todoSnapshot.error || "ERROR")
                  : todoMini.storeState === "loading" ? "READING CHECKLIST..."
                  : todoMini.storeState === "saving" ? "SAVING // AWAITING DISK"
                  : todoMini.remaining + " OPEN // " + todoMini.total + " TOTAL"
        }

        Row {
            id: entryRow
            anchors.left: parent.left
            anchors.right: controlStack.left
            anchors.rightMargin: 5
            anchors.bottom: parent.bottom
            height: 23
            spacing: 5

            Rectangle {
                width: Math.max(30, entryRow.width
                                - (cancelButton.visible
                                   ? cancelButton.width + entryRow.spacing : 0))
                height: parent.height
                color: Colors.black
                border.width: 1
                border.color: entryInput.activeFocus ? Colors.magenta : Colors.cyan

                PromptTextEditor {
                    id: entryPrompt
                    anchors.fill: parent
                    anchors.leftMargin: 5
                    anchors.rightMargin: 5
                    singleLine: true
                    // Keep the existing cursor's glow beyond its text field.
                    clip: false
                    fontPixelSize: 12
                    textColor: Colors.magenta
                    selectionColor: Colors.yellow
                    selectedTextColor: Colors.black
                    maximumLength: 160
                    enabled: todoMini.writable
                    editorObjectName: "tasksEntryInput"
                    accessibleName: todoMini.editingTitle ? "Rename task" : "New task"
                    // Standalone TASKS admits the text menu; compact Hub
                    // keeps its existing affordances.
                    localTextMenu: todoMini.taskScrollbarEnabled
                    onAccepted: todoMini.commitText()
                    onEditingEscape: {
                        // The shared editor consumes Escape and releases
                        // focus before this existing caller-owned action.
                        if (todoMini.editingTitle)
                            todoMini.cancelRename();
                        else
                            entryInput.focus = false;
                        todoMini.entryEscapeReleased();
                    }
                }
                Connections {
                    target: todoMini.entryInput
                    function onActiveFocusChanged() {
                        todoMini.textFocusChanged(todoMini.entryInput.activeFocus);
                    }
                }
                TextHashGlow {
                    safeSource: entryInput.visible && entryInput.text.length > 0 ? entryInput : null
                    foregroundColor: entryInput.color
                    x: entryPrompt.x
                    y: entryPrompt.y
                }
                TaskGlowText {
                    anchors {
                        left: parent.left
                        leftMargin: 6
                        verticalCenter: parent.verticalCenter
                    }
                    visible: entryInput.text.length === 0 && !entryInput.activeFocus
                    font.pixelSize: 11
                    color: Colors.cyan
                    opacity: 0.6
                    text: todoMini.editingTitle ? "RENAME TASK" : "NEW TASK"
                }
            }

            ActionButton {
                id: cancelButton
                visible: todoMini.editingTitle
                width: 43
                height: parent.height
                trackLabelGlowLocally: true
                softGlowEnabled: false
                labelPixelSize: 10
                label: "BACK"
                available: todoMini.writable
                onLeftClicked: todoMini.cancelRename()
            }
        }
    }

    ListView {
        id: todoList
        anchors {
            top: editorArea.bottom
            topMargin: 4
            bottom: parent.bottom
            left: parent.left
            right: parent.right
            leftMargin: -todoMini.taskGlowGutter
            rightMargin: -todoMini.taskGlowGutter
        }
        clip: true
        spacing: 2
        boundsBehavior: Flickable.StopAtBounds
        model: todoMini.entries
        delegate: Item {
            id: todoEntry
            required property var modelData
            width: todoList.width
            height: 22
            readonly property bool awaitingDelete:
                todoMini.confirmDeleteId === modelData.id
            readonly property bool completionPending:
                todoMini.pendingWriteKind === "done" && todoMini.pendingDoneId === modelData.id
            readonly property bool displayedDone:
                completionPending ? todoMini.pendingDoneValue : modelData.done === true
            readonly property bool selected: todoMini.selectedTaskId === modelData.id
            readonly property bool fullRowSelected:todoMini.fullSelectedTaskFace&&selected

            Rectangle {
                objectName:"taskSelectedFace_"+todoEntry.modelData.id
                anchors.fill:actions
                visible:todoEntry.fullRowSelected
                color:Colors.yellow
                radius:0
            }
            Row {
                id: actions
                anchors.fill: parent
                anchors.leftMargin: todoMini.taskGlowGutter
                // Protect task action buttons from the list's right-hand star rail.
                // No empty gutter is reserved until scrolling is needed.
                anchors.rightMargin: todoMini.taskGlowGutter + (todoMini.taskScrollbarEnabled
                                     && taskListRail.scrollable
                                     ? taskListRail.reservedExtent : 0)
                spacing: 5

                ActionButton {
                    objectName: "taskCompletion_" + todoEntry.modelData.id
                    width: 23
                    height: parent.height
                    trackLabelGlowLocally: true
                    softGlowEnabled: false
                    labelPixelSize: 12
                    label: ""
                    Accessible.role: Accessible.CheckBox
                    Accessible.checkable: true
                    Accessible.checked: todoEntry.displayedDone
                    StarCheckIndicator {
                        objectName: "taskCompletionStar_" + todoEntry.modelData.id
                        anchors.centerIn: parent
                        width: 17; height: width
                        checked: todoEntry.displayedDone
                        // Pending feedback remains an explicitly authored exception.
                        uncheckedColor: todoEntry.completionPending ? Colors.yellow : Colors.white
                        checkedColor: todoEntry.completionPending ? Colors.yellow : Colors.magenta
                    }
                    accentColor: todoEntry.completionPending ? Colors.yellow
                        : (todoEntry.displayedDone ? Colors.magenta : Colors.cyan)
                    Accessible.name: todoEntry.completionPending ? "Completion pending confirmation"
                        : (todoEntry.displayedDone ? "Mark task incomplete" : "Complete task")
                    available: todoMini.writable
                    onLeftClicked: todoMini.toggleDone(todoEntry.modelData)
                }
                Item {
                    id: titleTarget
                    objectName: "taskSelect_" + todoEntry.modelData.id
                    width: Math.max(24, actions.width - 23 - 32 - 26
                                    - 3 * actions.spacing)
                    height: parent.height
                    activeFocusOnTab: !todoEntry.awaitingDelete
                    Accessible.role: Accessible.Button
                    Accessible.name: String(todoEntry.modelData.title || "")
                    Accessible.description: todoEntry.selected ? "Selected task" : "Select task"
                    function selectTask() {
                        if (!todoEntry.awaitingDelete)
                            todoMini.taskSelected(String(todoEntry.modelData.id));
                    }
                    Accessible.onPressAction: selectTask()
                    Keys.onReturnPressed: event => { selectTask(); event.accepted = true; }
                    Keys.onSpacePressed: event => { selectTask(); event.accepted = true; }
                    Rectangle {
                        anchors.fill: parent
                        visible: !todoEntry.fullRowSelected&&(todoEntry.selected || titleTarget.activeFocus)
                        color: Qt.rgba(Colors.magenta.r,Colors.magenta.g,Colors.magenta.b,0.10)
                        border.width: 1
                        border.color: Colors.magenta
                        radius: 3
                    }
                    TaskGlowText {
                        objectName:"taskSelectionTitle_"+todoEntry.modelData.id
                        anchors.fill: parent
                        anchors.leftMargin: 3
                        anchors.rightMargin: 3
                        verticalAlignment: Text.AlignVCenter
                        font.pixelSize: 11
                        color: todoEntry.selected ? Colors.magenta : Colors.white
                        opacity: todoEntry.displayedDone && !todoEntry.selected ? 0.6 : 1.0
                        elide: Text.ElideRight
                        text: todoEntry.modelData.title
                    }
                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton
                        enabled: !todoEntry.awaitingDelete
                        onClicked: titleTarget.selectTask()
                    }
                }
                ActionButton {
                    width: 32
                    height: parent.height
                    trackLabelGlowLocally: true
                    softGlowEnabled: false
                    labelPixelSize: todoEntry.awaitingDelete ? 10 : 12
                    id: pencilAction
                    // Shape the original uninterrupted string at its original
                    // size. Recolor only the pencil's advance region with a
                    // second copy of the very same shaped line.
                    contentPadding: todoEntry.awaitingDelete ? 8 : 4
                    labelElide: todoEntry.awaitingDelete ? Text.ElideRight : Text.ElideNone
                    labelFontSizeMode: Text.FixedSize
                    label: todoEntry.awaitingDelete ? "NO" : "⊹\u200A࣪✎˖"
                    labelItem.color: todoEntry.awaitingDelete ? pencilAction.foregroundColor : Colors.white
                    TextMetrics {
                        id: pencilFullMetrics
                        font: pencilAction.labelItem.font
                        text: "⊹\u200A࣪✎˖"
                    }
                    TextMetrics {
                        id: pencilPrefixMetrics
                        font: pencilAction.labelItem.font
                        text: "⊹\u200A࣪"
                    }
                    TextMetrics {
                        id: pencilEndMetrics
                        font: pencilAction.labelItem.font
                        text: "⊹\u200A࣪✎"
                    }
                    Item {
                        id: pencilColorMask
                        parent: pencilAction.labelItem
                        visible: !todoEntry.awaitingDelete
                        readonly property real lineStart: (parent.width - pencilFullMetrics.advanceWidth) / 2
                        x: lineStart + pencilPrefixMetrics.advanceWidth
                        y: 0
                        width: Math.max(0, pencilEndMetrics.advanceWidth - pencilPrefixMetrics.advanceWidth)
                        height: parent.height
                        clip: true
                        GohuText {
                            x: -pencilColorMask.x
                            y: 0
                            width: pencilAction.labelItem.width
                            height: pencilAction.labelItem.height
                            font: pencilAction.labelItem.font
                            text: pencilFullMetrics.text
                            horizontalAlignment: pencilAction.labelItem.horizontalAlignment
                            verticalAlignment: pencilAction.labelItem.verticalAlignment
                            elide: Text.ElideNone
                            color: pencilAction.foregroundColor
                        }
                    }
                    accentColor: Colors.yellow
                    available: todoMini.writable
                    onLeftClicked: {
                        if (todoEntry.awaitingDelete)
                            todoMini.confirmDeleteId = "";
                        else
                            todoMini.startRename(todoEntry.modelData);
                    }
                }
                BurnButton {
                                    id:taskBurn
                    objectName: "taskBurnButton_" + todoEntry.modelData.id
                    width: 26
                    height: parent.height
                    trackLabelGlowLocally: true
                    receiptVisualLayer:burnReceiptLayer
                    burnTargetKey:todoMini.taskBurnKey(todoEntry.modelData)
                    Accessible.name:"Delete task"
                    available:todoMini.writable
                    onBurnArmed:key=>todoMini.requestDelete(todoEntry.modelData)
                    onBurnCommitRequested:(key,token)=>{if(!todoMini.confirmDelete(todoEntry.modelData,taskBurn,key,token))taskBurn.finishBurn(key,token,false,"TASK CHANGED // RECHECK")}
                    onBurnStateChanged:if(burnState==="idle"&&todoEntry.awaitingDelete)todoMini.confirmDeleteId=""
                    Connections{target:todoMini;function onConfirmDeleteIdChanged(){if(!todoEntry.awaitingDelete&&taskBurn.burnArmedState)taskBurn.cancelBurn()}}
                }
            }
            // A passive square outline survives the child's independent
            // completion, rename and destructive Burn faces. It contributes
            // no input target, so selection cannot mutate any task.
            Rectangle {
                objectName:"taskSelectedOutline_"+todoEntry.modelData.id
                anchors.fill:actions;z:1
                visible:todoEntry.fullRowSelected
                color:"transparent";radius:0;border.width:1;border.color:Colors.magenta
            }
        }
    }

    BurnReceiptLayer{id:burnReceiptLayer;objectName:"hubBurnReceiptLayer";anchors.fill:parent;z:100}

    // Shared neon scrollbar belongs to the task-list viewport, not the
    // editor/header. It is mounted next to the ListView so row clipping and
    // pointer hit testing remain independent of the star drag target.
    NeonScrollBar {
        id: taskListRail
        parent: todoMini
        flickable: todoMini.taskScrollbarEnabled ? todoList : null
        geometryMode: "viewport"
        rightInset: edgeInset + todoMini.taskGlowGutter
        accountForContentOrigin: true
        handleStyle: "star"
        // Screenshot: track is visible but Canvas star does not paint here.
        // Keep standard NeonScrollBar mechanics; draw the same star as a Shape.
        starSceneGraphRenderer: todoMini.taskScrollbarEnabled
        handleColor: Colors.magenta
        railColor: Colors.cyan
    }

    TaskSelectableGlowText {
        surfaceSelectable: todoMini.taskScrollbarEnabled
        selectedTextDraftHandoff: todoMini.selectedTextDraftHandoff
        anchors.centerIn: todoList
        visible: todoMini.entries.length === 0
        width: parent.width
        height: 20
        font.pixelSize: 11
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        color: todoMini.storeState === "empty" ? Colors.cyan : Colors.orange
        text: todoMini.storeState === "empty" ? "NO TASKS"
              : todoMini.storeState === "error" ? "STORAGE LOCKED"
              : todoMini.storeState === "unsupported" ? "UNSUPPORTED FILE"
              : todoMini.storeState === "loading" ? "LOADING..."
              : "NO TASKS VISIBLE"
    }
}
