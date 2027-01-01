import QtQuick
import "../../components"
import "../../services/hub/ApolloHubTodoPolicy.js" as TodoPolicy
import "TaskDateSegments.js" as DateSegments

// TASKS M4: edits only the user's local task fields. No new writer.
// Choosing a different task cannot silently discard an unsaved detail draft.
SectionFrame {
    id: details

    property var todoStore: null
    property var selectedTextDraftHandoff: null
    property var todoSnapshot: null
    property string selectedTaskId: ""
    property string priorityDraft: "none"
    property string dueDateDraft: ""
    property bool pendingWrite: false
    property string feedback: ""
    property string pendingPriority: ""
    property string pendingDescription: ""
    property var pendingDueDate: null

    readonly property var priorities: ["none", "low", "medium", "high", "urgent"]
    readonly property var selectedTask: {
        const rows = todoSnapshot && Array.isArray(todoSnapshot.items)
                     ? todoSnapshot.items : [];
        for (let i = 0; i < rows.length; ++i)
            if (rows[i].id === selectedTaskId)
                return rows[i];
        return null;
    }
    readonly property string storeState:
        todoSnapshot && todoSnapshot.state ? String(todoSnapshot.state) : "loading"
    readonly property bool writable:
        todoStore !== null && todoSnapshot && todoSnapshot.writable === true
        && (storeState === "ready" || storeState === "empty")
        && !pendingWrite
    readonly property bool dirty: !!selectedTask && (
        priorityDraft !== selectedTask.priority
        || descriptionInput.text !== selectedTask.description
        || dueDateDraft.trim() !== (selectedTask.dueDate || "")
    )
    // Use the same Gregorian date validator as the persistence policy.
    readonly property bool dateValid:
        TodoPolicy.validDueDate(dueDateDraft.trim() === ""
                                ? null : dueDateDraft.trim())
    readonly property bool fieldsValid: descriptionInput.text.length <= 2000
        && !/[\x00-\x08\x0b\x0c\x0e-\x1f\x7f]/.test(descriptionInput.text)
        && dateValid

    fillColor: Colors.black
    fillOpacity: 0.25
    borderColor: Colors.cyan
    borderOpacity: 0.7
    borderWidth: 1
    inset: 7

    function resetDraft() {
        if (selectedTask) {
            priorityDraft = selectedTask.priority;
            dueDateDraft = selectedTask.dueDate || "";
            descriptionInput.text = selectedTask.description;
        } else {
            priorityDraft = "none";
            dueDateDraft = "";
            descriptionInput.text = "";
        }
    }
    function datePart(kind) {
        return DateSegments.part(dueDateDraft, kind);
    }
    function stepDatePart(kind, direction) {
        if (!selectedTask || !writable) return;
        dueDateDraft = DateSegments.step(dueDateDraft, kind, direction);
        feedback = "";
    }
    function commitDatePart(kind, typedValue) {
        if (!selectedTask || !writable) return;
        const result = DateSegments.setPart(dueDateDraft, kind, typedValue);
        if (result.accepted) {
            dueDateDraft = result.date;
            feedback = "";
        } else {
            feedback = "INVALID DATE PART";
        }
    }
    function clearDueDate() {
        if (!selectedTask || !writable) return;
        dueDateDraft = "";
        feedback = "";
    }
    function chooseTask(taskId) {
        if (pendingWrite) {
            feedback = "SAVE PENDING";
            return;
        }
        if (selectedTaskId !== taskId && dirty) {
            feedback = "SAVE OR DISCARD FIRST";
            return;
        }
        if (selectedTaskId !== taskId) {
            selectedTaskId = taskId;
            resetDraft();
        }
        feedback = "";
    }
    function saveDetails() {
        if (!selectedTask || !writable || !dirty || !fieldsValid)
            return;
        pendingPriority = priorityDraft;
        pendingDescription = descriptionInput.text;
        pendingDueDate = dueDateDraft.trim() === "" ? null : dueDateDraft.trim();
        pendingWrite = true;
        feedback = "SAVING";
        if (!todoStore.updateTaskDetails(selectedTaskId, pendingPriority,
                                         pendingDescription, pendingDueDate)) {
            pendingWrite = false;
            feedback = "SAVE REJECTED";
        }
    }
    onTodoSnapshotChanged: {
        if (pendingWrite) {
            if (storeState === "error" || storeState === "unsupported") {
                pendingWrite = false;
                feedback = "SAVE FAILED // DRAFT KEPT";
            } else if ((storeState === "ready" || storeState === "empty")
                       && selectedTask
                       && selectedTask.priority === pendingPriority
                       && selectedTask.description === pendingDescription
                       && selectedTask.dueDate === pendingDueDate) {
                pendingWrite = false;
                feedback = "SAVED";
            }
        } else if (!dirty && selectedTask) {
            // External Hub edits are reflected unless there is an unsaved draft.
            resetDraft();
        }
    }
    onSelectedTaskChanged: {
        if (selectedTaskId.length > 0 && selectedTask === null && !pendingWrite) {
            selectedTaskId = "";
            resetDraft();
            feedback = "TASK REMOVED";
        }
    }
    onVisibleChanged: {
        if (!visible) {
            monthDateInput.releaseFocus();
            dayDateInput.releaseFocus();
            yearDateInput.releaseFocus();
            descriptionInput.focus = false;
        }
    }

    Column {
        anchors.fill: parent
        spacing: 6

        TaskSelectableGlowText {
            selectedTextDraftHandoff: details.selectedTextDraftHandoff
            width: parent.width
            text: details.selectedTask ? "DETAILS // " + details.selectedTask.title
                 : "DETAILS // SELECT A TASK TITLE"
            font.pixelSize: 11
            font.bold: true
            color: Colors.magenta
            elide: Text.ElideRight
        }

        Row {
            width: parent.width
            spacing: 5

            ActionButton {
                width: 84
                height: 26
                labelPixelSize: 9
                label: "P: " + details.priorityDraft.toUpperCase()
                available: details.selectedTask !== null && details.writable
                onLeftClicked: {
                    const at = details.priorities.indexOf(details.priorityDraft);
                    details.priorityDraft = details.priorities[
                        (at + 1) % details.priorities.length
                    ];
                    details.feedback = "";
                }
            }

            // Three independent inputs, but still one YYYY-MM-DD draft and
            // one deliberate SAVE. Up/down keys and arrow buttons step a part.
            Row {
                id: segmentedDueDate
                width: parent.width - 84 - 5
                height: 26
                spacing: 3
                readonly property real segmentSpace: Math.max(0, width - 18 - 9)

                TaskDateSegment {
                    id: monthDateInput
                    width: segmentedDueDate.segmentSpace * 0.29
                    part: "month"
                    placeholder: "MM"
                    digitCount: 2
                    displayValue: details.datePart("month")
                    canEdit: details.selectedTask !== null && details.writable
                    onEditCommitted: function(part, value) {
                        details.commitDatePart(part, value);
                    }
                    onStepRequested: function(part, direction) {
                        details.stepDatePart(part, direction);
                    }
                }
                TaskDateSegment {
                    id: dayDateInput
                    width: segmentedDueDate.segmentSpace * 0.29
                    part: "day"
                    placeholder: "DD"
                    digitCount: 2
                    displayValue: details.datePart("day")
                    canEdit: details.selectedTask !== null && details.writable
                    onEditCommitted: function(part, value) {
                        details.commitDatePart(part, value);
                    }
                    onStepRequested: function(part, direction) {
                        details.stepDatePart(part, direction);
                    }
                }
                TaskDateSegment {
                    id: yearDateInput
                    width: segmentedDueDate.segmentSpace * 0.42
                    part: "year"
                    placeholder: "YYYY"
                    digitCount: 4
                    displayValue: details.datePart("year")
                    canEdit: details.selectedTask !== null && details.writable
                    onEditCommitted: function(part, value) {
                        details.commitDatePart(part, value);
                    }
                    onStepRequested: function(part, direction) {
                        details.stepDatePart(part, direction);
                    }
                }

                Rectangle {
                    width: 18
                    height: 26
                    color: clearDateArea.containsMouse
                           && clearDateArea.enabled ? Colors.yellow : Colors.black
                    border.width: 1
                    border.color: Colors.cyan
                    opacity: clearDateArea.enabled ? 1 : 0.5
                    TaskGlowText {
                        anchors.centerIn: parent
                        text: "×"
                        color: clearDateArea.containsMouse ? Colors.orange : Colors.cyan
                        font.pixelSize: 13
                    }
                    MouseArea {
                        id: clearDateArea
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: details.selectedTask !== null && details.writable
                                 && details.dueDateDraft.length > 0
                        onClicked: details.clearDueDate()
                    }
                }
            }
        }

        TaskSelectableGlowText {
            selectedTextDraftHandoff: details.selectedTextDraftHandoff
            width: parent.width
            text: "DESCRIPTION // PLAIN TEXT"
            font.pixelSize: 10
            color: Colors.cyan
        }

        Rectangle {
            width: parent.width
            height: Math.max(55, details.height - 129)
            color: Colors.black
            border.width: 1
            border.color: descriptionInput.activeFocus ? Colors.magenta : Colors.cyan
            Flickable {
                id: descriptionViewport
                objectName: "taskDetailsDescriptionViewport"
                anchors.fill: parent
                anchors.margins: 5
                anchors.leftMargin: -7
                anchors.rightMargin: -7
                clip: true
                contentWidth: width
                contentHeight: Math.max(height, descriptionInput.paintedHeight + 4)
                boundsBehavior: Flickable.StopAtBounds

                TextEdit {
                    id: descriptionInput
                    x: 12
                    width: Math.max(0, descriptionViewport.width - 24 - descriptionRail.reservedExtent)
                    height: Math.max(parent.height, paintedHeight + 4)
                    wrapMode: TextEdit.Wrap
                    textFormat: TextEdit.PlainText
                    font.family: "GohuFont 11 Nerd Font Mono"
                    font.pixelSize: 11
                    color: Colors.white
                    selectByMouse: true
                    enabled: details.selectedTask !== null && details.writable
                    selectionColor: Colors.magenta
                    selectedTextColor: Colors.black
                    onTextChanged: {
                        if (details.feedback === "SAVED")
                            details.feedback = "";
                    }
                }
                TextHashGlow {
                    safeSource: descriptionInput.visible && descriptionInput.width > 0 && descriptionInput.height > 0
                                && descriptionInput.width <= 1024 && descriptionInput.height <= 512
                                && descriptionInput.text.length > 0 ? descriptionInput : null
                    foregroundColor: descriptionInput.color
                }
            }
            NeonScrollBar {
                id: descriptionRail
                objectName: "taskDetailsDescriptionRail"
                flickable: descriptionViewport
                geometryMode: "viewport"
                // The viewport bleeds outside the editor for its existing
                // text glow; keep the actual rail inside the editor border.
                rightInset: 9; edgeInset: 2
                visible: descriptionViewport.visible && scrollable
                protectHandleDragFromAncestor: true
            }
        }

        Row {
            spacing: 5
            width: parent.width
            ActionButton {
                id: savePresentationAction0
                width: 60
                height: 25
                label: "SAVE"; accentColor: Colors.green
                showLabel:false
                Accessible.name:label
                contentGlowEnabled:false
                SaveActionContent{
                    id:savePresentationContent0;anchors.fill:parent
                    caption:savePresentationAction0.label;compactIconOnly:false
                    captionPixelSize:savePresentationAction0.labelPixelSize
                    lightFace:Qt.colorEqual(savePresentationAction0.fillColor,Colors.yellow)
                    captionColor:lightFace?Colors.black:savePresentationAction0.foregroundColor
                    maximumCardHeight:18;maximumCardWidth:14
                    horizontalPadding:4
                    captionGlowEnabled:showsCaption
                    captionGlowColor:savePresentationAction0.contentGlowColor
                    captionGlowOpacity:savePresentationAction0.effectiveContentGlowOpacity
                    captionGlowRadius:savePresentationAction0.contentGlowRadius
                    captionGlowSamples:savePresentationAction0.contentGlowSamples
                    showToolTip:savePresentationAction0.hovered
                }
                available: details.selectedTask !== null && details.writable
                           && details.dirty && details.fieldsValid
                onLeftClicked: details.saveDetails()
            }
            ActionButton {
                width: 70
                height: 25
                label: "DISCARD"
                available: details.selectedTask !== null && details.writable
                           && details.dirty
                onLeftClicked: {
                    details.resetDraft();
                    details.feedback = "DRAFT DISCARDED";
                }
            }
            TaskSelectableGlowText {
                selectedTextDraftHandoff: details.selectedTextDraftHandoff
                width: Math.max(30, parent.width - 140)
                height: 25
                verticalAlignment: Text.AlignVCenter
                horizontalAlignment: Text.AlignRight
                elide: Text.ElideRight
                font.pixelSize: 9
                color: details.fieldsValid ? Colors.cyan : Colors.orange
                text: details.feedback
                      || (!details.fieldsValid ? "INVALID FIELDS"
                      : details.dirty ? "UNSAVED" : "")
            }
        }
    }
}
