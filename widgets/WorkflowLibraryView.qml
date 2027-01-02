import QtQuick
import Quickshell
import qs.components
import "../services/github/WorkflowSearchPolicy.js" as WorkflowSearch

Item {
    id: root

    required property var githubService
    required property var libraryStore

    property var keyboardHost: null
    property string setNameDraft: ""
    property string armedSetAction: ""
    property string armedSetName: ""
    property string armedSetRepository: ""
    property string workflowQuery: ""
    property bool workflowHelpOpen: false
    readonly property var filteredWorkflows: WorkflowSearch.filter(root.libraryStore.workflows, workflowQuery)
    onWorkflowQueryChanged: { clearSetArm(); if (workflowFlick) workflowFlick.positionViewAtBeginning(); }
    onVisibleChanged: if (!visible) clearSetArm()

    signal workflowSelected(int index)

    function setActionArmed(action, nameValue) {
        return root.armedSetAction === String(action || "")
            && root.armedSetName === String(nameValue || "")
            && root.armedSetRepository === root.libraryStore.repoSlug;
    }

    function armSetAction(action, nameValue) {
        root.armedSetAction = String(action || "");
        root.armedSetName = String(nameValue || "");
        root.armedSetRepository = root.libraryStore.repoSlug;
    }

    function clearSetArm() {
        root.armedSetAction = "";
        root.armedSetName = "";
        root.armedSetRepository = "";
    }

    function batchStateColor(stateValue) {
        const state = String(stateValue || "");

        if (state === "OK")
            return Colors.cyan;
        if (state === "FAILED" || state === "UNCERTAIN")
            return Colors.red;
        if (state === "SKIPPED")
            return Colors.orange;

        return Colors.white;
    }

    Connections {
        target: root.libraryStore

        function onRepoSlugChanged() { root.clearSetArm(); }
        function onWorkflowsChanged() { root.clearSetArm(); }

        function onQueueRefChanged() {
            if (!queueRefInput.activeFocus
                    && queueRefInput.text
                       !== root.libraryStore.queueRef)
                queueRefInput.text =
                    root.libraryStore.queueRef;
        }
    }

    // Preserve GitW keyboard registration and routing; share the actual face.
    component LibraryButton: ActionButton {
        id: button
        property bool enabledAction: true
        property bool selectedAction: false
        property string actionRole: "normal"
        property bool keyboardNavigable: label !== "↑" && label !== "↓"
        readonly property bool hostSelected: !!root.keyboardHost
            && root.keyboardHost.gitKeyboardControl === button
        readonly property bool runAction: actionRole === "run"
        readonly property bool refreshAction: actionRole === "refresh"
        repeatArtwork: refreshAction
        readonly property bool redAction: actionRole === "clear" || actionRole === "delete" || destructive

        height: 28
        contentPadding: 2
        labelPixelSize: 10
        labelFontSizeMode: Text.HorizontalFit
        available: enabledAction
        selected: selectedAction
        acceptedButtons: Qt.LeftButton
        keyboardActivationSignal: "triggered"
        function activateFromGitKeyboard() {
            if (available && interactive)
                triggered(null);
        }
        keyboardSelected: hostSelected && root.keyboardHost.gitSelectorSource === "keyboard"
        contentKeyboardNavigationActive: !!root.keyboardHost
            && root.keyboardHost.gitSelectorSource === "keyboard"

        accentColor: redAction ? Colors.red : runAction ? Colors.green
            : refreshAction ? Colors.yellow : Colors.cyan
        idleFillColor: refreshAction ? Colors.yellow : Colors.black
        idleForegroundColor: redAction ? Colors.white : refreshAction ? Colors.magenta : accentColor
        idleBorderColor: refreshAction ? Colors.orange : accentColor
        // Red actions: white at rest, red lettering on yellow hover.
        // Other actions inherit the normal orange hover and magenta press.
        hoverForegroundColor: redAction ? Colors.red : Colors.orange
        // Glyph halo plus transparent perimeter halo, never a filled shadow.
        contentGlowEnabled: true
        washSafePerimeter: true
        softGlowEnabled: true
        perimeterGlowEnabled: true
        wideGlowEnabled: false

        Component.onCompleted: if (root.keyboardHost) root.keyboardHost.registerGitKeyboardControl(button)
        Component.onDestruction: if (root.keyboardHost) root.keyboardHost.unregisterGitKeyboardControl(button)
        onPointerMoved: if (root.keyboardHost) root.keyboardHost.selectGitControlFromMouse(button)
        onLeftClicked: if (root.keyboardHost) root.keyboardHost.selectGitControlFromMouse(button)
    }

    component LibraryInformationButton: InformationButton {
        id: button
        hoverContentGlowColor: Colors.orange
        contentGlowEnabled: true
        washSafePerimeter: true
        softGlowEnabled: true
        perimeterGlowEnabled: true
        wideGlowEnabled: false
        property bool enabledAction: true
        property bool keyboardNavigable: true
        available: enabledAction
        keyboardActivationSignal: "triggered"
        function activateFromGitKeyboard() {
            if (available && interactive)
                triggered(null);
        }
        keyboardSelected: !!root.keyboardHost
            && root.keyboardHost.gitKeyboardControl === button
            && root.keyboardHost.gitSelectorSource === "keyboard"
        contentKeyboardNavigationActive: !!root.keyboardHost
            && root.keyboardHost.gitSelectorSource === "keyboard"
        Component.onCompleted: if (root.keyboardHost) root.keyboardHost.registerGitKeyboardControl(button)
        Component.onDestruction: if (root.keyboardHost) root.keyboardHost.unregisterGitKeyboardControl(button)
        onPointerMoved: if (root.keyboardHost) root.keyboardHost.selectGitControlFromMouse(button)
        onLeftClicked: if (root.keyboardHost) root.keyboardHost.selectGitControlFromMouse(button)
    }

    Row {
        anchors.fill: parent
        spacing: 10

        // ===== EXECUTION / SAVED SETS ==========================

        Column {
            id: executionPane

            width: (parent.width - 10) * 0.46
            height: parent.height
            spacing: 10

            SectionFrame {
                id: queuePane

                width: parent.width
                height: (parent.height - 10) * 0.58

                fillColor: Colors.dark
                borderWidth: 1
                borderColor: Colors.orange
                inset: 8

                Column {
                    anchors.fill: parent

                    spacing: 6

                    Row {
                        width: parent.width - 2
                        height: 26
                        spacing: 6

                        GohuText {
                            width: parent.width - 146
                            text: "RUN QUEUE // ORDER"
                            font.pixelSize: 11
                            color: Colors.magenta
                        }

                        LibraryButton {
                            width: 62
                            objectName: "gitWorkflowQueueClear"
                            actionRole: "clear"
                            label: "CLEAR"
                            enabledAction: root.libraryStore.queue.length > 0

                            onTriggered: root.libraryStore.clearQueue()
                        }

                        LibraryButton {
                            width: 72
                            objectName: "gitWorkflowRunQueue"
                            actionRole: "run"
                            label:
                                root.githubService.actionBusy
                                ? "RUNNING"
                                : "RUN QUEUE"

                            enabledAction:
                                root.libraryStore.queue.length > 0
                                && root.libraryStore.missingQueueCount === 0
                                && root.libraryStore.queueRepositoryMatches
                                && !root.githubService.actionBusy

                            onTriggered: root.libraryStore.runQueue()
                        }
                    }

                    GohuText {
                        width: parent.width

                        text:
                            root.libraryStore.missingQueueCount > 0
                            ? String(root.libraryStore.missingQueueCount)
                              + " MISSING // RUN BLOCKED"
                            : root.githubService.actionResult !== "READY"
                            ? root.githubService.actionResult
                            : String(root.libraryStore.queue.length) + " READY"

                        font.pixelSize: 7
                        color:
                            root.libraryStore.missingQueueCount > 0
                            ? Colors.red
                            : Colors.cyan
                    }

                    SectionFrame {
                        id: procedureReport

                        width: parent.width
                        height:
                            visible
                            ? 86
                            : 0
                        visible:
                            root.githubService.batchStepResults.length > 0

                        fillColor: Colors.black
                        borderWidth: 1
                        borderColor:
                            root.githubService.batchStepFailureCount > 0
                            ? Colors.red
                            : Colors.cyan
                        inset: 5

                        Column {
                            anchors.fill: parent
                            spacing: 3

                            GohuText {
                                width: parent.width
                                text:
                                    (
                                        root.libraryStore.activeProcedureName
                                        || "PROCEDURE"
                                    )
                                    + " // "
                                    + (
                                        root.githubService.batchRepository
                                        || root.libraryStore.repoSlug
                                    )
                                    + " // REF "
                                    + (
                                        root.githubService.batchRef
                                        || "DEFAULT"
                                    )
                                font.pixelSize: 8
                                color: Colors.magenta
                                elide: Text.ElideMiddle
                            }

                            Flickable {
                                id: syntagmaPane1
                                width: parent.width
                                height: parent.height - 22
                                clip: true
                                contentWidth: width
                                contentHeight:
                                    procedureStepColumn.implicitHeight
                                boundsBehavior:
                                    Flickable.StopAtBounds

                                Column {
                                    id: procedureStepColumn
                                    width: parent.width
                                    spacing: 2

                                    Repeater {
                                        model:
                                            root.githubService
                                                .batchStepResults

                                        GohuText {
                                            required property int index
                                            required property var modelData

                                            width:
                                                procedureStepColumn.width
                                            text:
                                                String(index + 1)
                                                + " // "
                                                + String(
                                                    modelData.state
                                                    || "UNKNOWN"
                                                  )
                                                + " // "
                                                + String(
                                                    modelData.workflow
                                                    || ""
                                                  )
                                                + (
                                                    modelData.detail
                                                    ? " // "
                                                      + String(
                                                          modelData.detail
                                                        )
                                                    : ""
                                                  )
                                            font.pixelSize: 7
                                            color:
                                                root.batchStateColor(
                                                    modelData.state
                                                )
                                            elide: Text.ElideMiddle
                                        }
                                    }
                                }
                            }
                            NeonScrollBar {
                                flickable: syntagmaPane1
                                handleStyle: "star"
                                mountingParent: syntagmaPane1.parent.parent
                                visible: syntagmaPane1.visible && scrollable
                            }
                        }
                    }

                    Row {
                        width: parent.width
                        height: 28
                        spacing: 6

                        GohuText {
                            width: 68
                            anchors.verticalCenter: parent.verticalCenter
                            text: "TARGET REF"
                            font.pixelSize: 8
                            color: Colors.orange
                        }

                        Rectangle {
                            width: parent.width - 74
                            height: 28
                            color: Colors.black
                            border.width: 1
                            border.color:
                                queueRefInput.activeFocus
                                ? Colors.magenta
                                : Colors.cyan

                            GohuText {
                                anchors {
                                    left: parent.left
                                    verticalCenter: parent.verticalCenter
                                    leftMargin: 6
                                }
                                visible:
                                    queueRefInput.text.length === 0
                                    && !queueRefInput.activeFocus
                                text: "DEFAULT BRANCH // OR TYPE BRANCH / TAG / SHA"
                                font.pixelSize: 8
                                color: Colors.white
                                opacity: 0.38
                            }

                            TextInput {
                                id: queueRefInput
                                anchors {
                                    fill: parent
                                    margins: 5
                                }
                                activeFocusOnPress: true
                                selectByMouse: true
                                verticalAlignment: TextInput.AlignVCenter
                                font.family: "GohuFont 11 Nerd Font Mono"
                                font.pixelSize: 8
                                color: Colors.white
                                selectionColor: Colors.magenta
                                selectedTextColor: Colors.black
                                text: root.libraryStore.queueRef

                                onTextChanged: {
                                    root.libraryStore.setQueueRef(text);
                                    root.clearSetArm();
                                }

                                onAccepted: {
                                    focus = false;

                                    if (root.keyboardHost) {
                                        root.keyboardHost.activeTextEditor = null;
                                        root.keyboardHost.restoreGitKeyboardFocus(false);
                                    }
                                }

                                Keys.onEscapePressed: function(event) {
                                    focus = false;

                                    if (root.keyboardHost) {
                                        root.keyboardHost.activeTextEditor = null;
                                        root.keyboardHost.restoreGitKeyboardFocus(false);
                                    }

                                    event.accepted = true;
                                }

                                onActiveFocusChanged: {
                                    if (!root.keyboardHost)
                                        return;

                                    if (activeFocus)
                                        root.keyboardHost.activeTextEditor = queueRefInput;
                                    else if (root.keyboardHost.activeTextEditor === queueRefInput)
                                        root.keyboardHost.activeTextEditor = null;
                                }
                            }
                        }
                    }

                    Flickable {
                        id: syntagmaPane2
                        width: parent.width
                        height:
                            parent.height
                            - 126
                            - (
                                procedureReport.visible
                                ? procedureReport.height + 6
                                : 0
                              )

                        clip: true
                        contentWidth: width
                        contentHeight: queueColumn.height
                        boundsBehavior: Flickable.StopAtBounds

                        Column {
                            id: queueColumn

                            width: parent.width
                            spacing: 4

                            Repeater {
                                model: root.libraryStore.queue

                                Rectangle {
                                    required property int index
                                    required property var modelData

                                    width: queueColumn.width
                                    height: 34

                                    color: Colors.black
                                    border.width: 1
                                    border.color:
                                        root.libraryStore.workflowAvailable(modelData.path)
                                        ? Colors.cyan
                                        : Colors.red

                                    Row {
                                        anchors {
                                            fill: parent
                                            margins: 3
                                        }

                                        spacing: 3

                                        GohuText {
                                            width: parent.width - 114
                                            anchors.verticalCenter: parent.verticalCenter

                                            text:
                                                String(index + 1)
                                                + " // "
                                                + String(modelData.name || modelData.path || "UNKNOWN")
                                                + (
                                                    root.libraryStore.workflowAvailable(modelData.path)
                                                    ? ""
                                                    : " // MISSING"
                                                )

                                            font.pixelSize: 7
                                            color:
                                                root.libraryStore.workflowAvailable(modelData.path)
                                                ? Colors.white
                                                : Colors.red
                                            elide: Text.ElideRight
                                        }

                                        LibraryButton {
                                            width: 32
                                            height: 26
                                            label: "↑"
                                            enabledAction: index > 0

                                            onTriggered: root.libraryStore.moveQueueIndex(index, -1)
                                        }

                                        LibraryButton {
                                            width: 32
                                            height: 26
                                            label: "↓"
                                            enabledAction: index < root.libraryStore.queue.length - 1

                                            onTriggered: root.libraryStore.moveQueueIndex(index, 1)
                                        }

                                        LibraryButton {
                                            width: 38
                                            height: 26
                                            label: "×"
                                            actionRole: "delete"

                                            onTriggered: root.libraryStore.removeQueueIndex(index)
                                        }
                                    }
                                }
                            }
                        }
                    }
                    NeonScrollBar {
                        flickable: syntagmaPane2
                        handleStyle: "star"
                        mountingParent: syntagmaPane2.parent.parent
                        visible: syntagmaPane2.visible && scrollable
                    }

                    Row {
                        width: parent.width
                        height: 28
                        spacing: 6

                        Rectangle {
                            width: parent.width - 98
                            height: 28

                            color: Colors.black
                            border.width: 1
                            border.color:
                                setNameInput.activeFocus
                                ? Colors.magenta
                                : Colors.orange

                            GohuText {
                                anchors {
                                    left: parent.left
                                    verticalCenter: parent.verticalCenter
                                    leftMargin: 6
                                }

                                visible:
                                    setNameInput.text.length === 0
                                    && !setNameInput.activeFocus

                                text: "SET NAME"
                                font.pixelSize: 8
                                color: Colors.white
                                opacity: 0.40
                            }

                            TextInput {
                                id: setNameInput

                                anchors {
                                    fill: parent
                                    margins: 5
                                }

                                activeFocusOnPress: true
                                selectByMouse: true
                                verticalAlignment: TextInput.AlignVCenter
                                font.family: "GohuFont 11 Nerd Font Mono"
                                font.pixelSize: 8
                                color: Colors.white
                                selectionColor: Colors.magenta
                                selectedTextColor: Colors.black

                                text: root.setNameDraft

                                onTextChanged: root.setNameDraft = text

                                onAccepted: {
                                    focus = false;

                                    if (root.keyboardHost) {
                                        root.keyboardHost.activeTextEditor = null;
                                        root.keyboardHost.restoreGitKeyboardFocus(false);
                                    }
                                }

                                Keys.onEscapePressed: function(event) {
                                    focus = false;

                                    if (root.keyboardHost) {
                                        root.keyboardHost.activeTextEditor = null;
                                        root.keyboardHost.restoreGitKeyboardFocus(false);
                                    }

                                    event.accepted = true;
                                }

                                onActiveFocusChanged: {
                                    if (!root.keyboardHost)
                                        return;

                                    if (activeFocus)
                                        root.keyboardHost.activeTextEditor = setNameInput;
                                    else if (root.keyboardHost.activeTextEditor === setNameInput)
                                        root.keyboardHost.activeTextEditor = null;
                                }
                            }
                        }

                        LibraryButton {
                            width: 92
                            label: {
                                const name =
                                    root.setNameDraft.trim();
                                const exists =
                                    root.libraryStore.globalSetIndex(
                                        root.libraryStore.repoSlug,
                                        name
                                    ) >= 0;

                                if (exists
                                        && root.setActionArmed(
                                            "overwrite",
                                            name
                                        ))
                                    return "CONFIRM";

                                return exists
                                    ? "OVERWRITE"
                                    : "SAVE SET";
                            }

                            enabledAction:
                                root.libraryStore.queue.length > 0
                                && root.libraryStore.queueRepositoryMatches
                                && root.setNameDraft.trim().length > 0

                            onTriggered: {
                                const name =
                                    root.setNameDraft.trim();
                                const exists =
                                    root.libraryStore.globalSetIndex(
                                        root.libraryStore.repoSlug,
                                        name
                                    ) >= 0;

                                if (exists
                                        && !root.setActionArmed(
                                            "overwrite",
                                            name
                                        )) {
                                    root.armSetAction(
                                        "overwrite",
                                        name
                                    );
                                    return;
                                }

                                root.libraryStore.saveQueueAsSet(
                                    name,
                                    exists
                                );
                                root.clearSetArm();
                            }
                        }
                    }
                }
            }

            SectionFrame {
                width: parent.width
                height: parent.height - queuePane.height - 10

                fillColor: Colors.dark
                borderWidth: 1
                borderColor: Colors.blue
                inset: 8

                Column {
                    anchors.fill: parent

                    spacing: 6

                    Row {
                        width: parent.width
                        height: 22

                        GohuText {
                            width: parent.width - 82
                            text: "SAVED SETS // ORDERS"
                            font.pixelSize: 11
                            color: Colors.magenta
                        }

                        GohuText {
                            width: 82
                            text: String(root.libraryStore.repoSets.length) + " SETS"
                            horizontalAlignment: Text.AlignRight
                            font.pixelSize: 8
                            color: Colors.orange
                        }
                    }

                    Flickable {
                        id: syntagmaPane3
                        width: parent.width
                        height: parent.height - 28

                        clip: true
                        contentWidth: width
                        contentHeight: setColumn.height
                        boundsBehavior: Flickable.StopAtBounds

                        Column {
                            id: setColumn

                            width: parent.width
                            spacing: 4

                            Repeater {
                                model: root.libraryStore.repoSets

                                Rectangle {
                                    required property int index
                                    required property var modelData

                                    width: setColumn.width
                                    height: 46

                                    color: Colors.black
                                    border.width: 1
                                    border.color:
                                        root.libraryStore.setMissingCount(modelData) > 0
                                        ? Colors.red
                                        : Colors.blue

                                    Row {
                                        anchors {
                                            fill: parent
                                            margins: 4
                                        }

                                        spacing: 4

                                        Column {
                                            width: parent.width - 166
                                            anchors.verticalCenter: parent.verticalCenter
                                            spacing: 1

                                            GohuText {
                                                width: parent.width
                                                text: String(modelData.name || "UNNAMED SET")
                                                font.pixelSize: 8
                                                color: Colors.white
                                                elide: Text.ElideRight
                                            }

                                            GohuText {
                                                width: parent.width
                                                text:
                                                    String(
                                                        Array.isArray(modelData.items)
                                                        ? modelData.items.length
                                                        : 0
                                                    )
                                                    + " WORKFLOWS // REF "
                                                    + (
                                                        String(modelData.ref || "").trim()
                                                        || "DEFAULT"
                                                      )
                                                    + (
                                                        root.libraryStore.setMissingCount(modelData) > 0
                                                        ? " // MISSING "
                                                          + String(root.libraryStore.setMissingCount(modelData))
                                                        : ""
                                                    )
                                                font.pixelSize: 7
                                                color:
                                                    root.libraryStore.setMissingCount(modelData) > 0
                                                    ? Colors.red
                                                    : Colors.cyan
                                                elide: Text.ElideRight
                                            }
                                        }

                                        LibraryButton {
                                            width: 48
                                            height: 26
                                            label: "LOAD"

                                            onTriggered: {
                                                root.libraryStore.loadSet(
                                                    modelData
                                                );
                                                root.setNameDraft =
                                                    String(
                                                        modelData.name
                                                        || ""
                                                    );
                                                root.clearSetArm();
                                            }
                                        }

                                        LibraryButton {
                                            width: 48
                                            height: 26
                                            objectName: "gitWorkflowRunSet"
                                            actionRole: "run"
                                            label: "RUN"

                                            enabledAction:
                                                root.libraryStore.setMissingCount(modelData) === 0
                                                && !root.githubService.actionBusy

                                            onTriggered: root.libraryStore.runSet(modelData)
                                        }

                                        LibraryButton {
                                            width: 58
                                            height: 26
                                            actionRole: "delete"
                                            label:
                                                root.setActionArmed(
                                                    "delete",
                                                    String(
                                                        modelData.name
                                                        || ""
                                                    )
                                                )
                                                ? "CONFIRM"
                                                : "DELETE"

                                            onTriggered: {
                                                const name =
                                                    String(
                                                        modelData.name
                                                        || ""
                                                    );

                                                if (!root.setActionArmed(
                                                        "delete",
                                                        name
                                                    )) {
                                                    root.armSetAction(
                                                        "delete",
                                                        name
                                                    );
                                                    return;
                                                }

                                                root.libraryStore.deleteSet(
                                                    modelData,
                                                    true
                                                );
                                                root.clearSetArm();
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                    NeonScrollBar {
                        flickable: syntagmaPane3
                        handleStyle: "star"
                        mountingParent: syntagmaPane3.parent.parent
                        visible: syntagmaPane3.visible && scrollable
                    }
                }
            }
        }

        // ===== COMPLETE WORKFLOW LIBRARY =======================

        SectionFrame {
            id: workflowPane

            width: (parent.width - 10) * 0.54
            height: parent.height

            fillColor: Colors.dark
            borderWidth: 1
            borderColor: Colors.cyan
            inset: 9

            Column {
                anchors.fill: parent

                spacing: 7

                Row {
                    width: parent.width
                    height: 24

                    GohuText {
                        width: Math.max(0, parent.width - 124)
                        text: "ALL WORKFLOWS"
                        font.pixelSize: 12
                        color: Colors.magenta
                    }

                    GohuText {
                        width: 100
                        text: String(root.filteredWorkflows.length) + " / " + String(root.libraryStore.workflows.length) + " LOADED"
                        horizontalAlignment: Text.AlignRight
                        font.pixelSize: 8
                        color: Colors.orange
                    }
                    LibraryInformationButton {
                        objectName: "gitWorkflowInfo"
                        anchors.verticalCenter: parent.verticalCenter
                        selected: root.workflowHelpOpen
                        Accessible.name: "Workflow library information"
                        onTriggered: root.workflowHelpOpen = !root.workflowHelpOpen
                    }
                }

                Row {
                    id: workflowSearchRow
                    width: parent.width; height: 32; spacing: 5
                    Rectangle {
                        width: Math.max(0, parent.width - 120); height: 32
                        color: Colors.black; border.width: 1
                        border.color: workflowSearchInput.activeFocus ? Colors.magenta : Colors.cyan
                        GohuText {
                            anchors.fill: parent; anchors.margins: 6
                            verticalAlignment: Text.AlignVCenter
                            visible: !workflowSearchInput.text.length && !workflowSearchInput.activeFocus
                            text: "SEARCH WORKFLOW NAME / PATH"; color: Colors.cyan; font.pixelSize: 10
                        }
                        TextInput {
                            id: workflowSearchInput
                            objectName: "gitWorkflowSearch"
                            anchors.fill: parent; anchors.margins: 6
                            activeFocusOnPress: true; selectByMouse: true; clip: true
                            verticalAlignment: TextInput.AlignVCenter
                            font.family: "GohuFont 11 Nerd Font Mono"; font.pixelSize: 11
                            color: Colors.white; selectionColor: Colors.magenta; selectedTextColor: Colors.black
                            text: root.workflowQuery
                            onTextChanged: root.workflowQuery = text
                            onActiveFocusChanged: {
                                if (!root.keyboardHost) return;
                                if (activeFocus) root.keyboardHost.activeTextEditor = workflowSearchInput;
                                else if (root.keyboardHost.activeTextEditor === workflowSearchInput)
                                    root.keyboardHost.activeTextEditor = null;
                            }
                            Keys.onEscapePressed: function(event) {
                                focus = false;
                                if (root.keyboardHost) root.keyboardHost.restoreGitKeyboardFocus(false);
                                event.accepted = true;
                            }
                        }
                    }
                    LibraryButton { objectName: "gitWorkflowSearchClear"; actionRole: "clear"; width: 48; height: 32; label: "CLEAR"; onTriggered: { workflowSearchInput.text = ""; } }
                    LibraryButton { objectName: "gitWorkflowRefresh"; actionRole: "refresh"; width: 62; height: 32; label: "REFRESH"; enabledAction: !root.githubService.refreshing && !root.githubService.actionBusy && !root.githubService.factoryBusy; onTriggered: root.githubService.refresh() }
                }
                GohuText {
                    id: workflowHelp
                    width: parent.width; visible: root.workflowHelpOpen
                    wrapMode: Text.WordWrap; font.pixelSize: 10; color: Colors.cyan
                    text: "SEARCH // matches loaded names and paths. RUN // confirm the exact workflow on the default branch; no queue required. CONTROL // open the existing selector. + QUEUE // append to ordered batch. X // two-click delete. REFRESH // fetch repository workflows."
                }
                GohuText {
                    id: workflowInventoryNotice
                    width: parent.width; height: implicitHeight
                    wrapMode: Text.WordWrap; font.pixelSize: 9; color: Colors.orange
                    text: root.githubService.refreshing ? "REFRESHING WORKFLOW INVENTORY"
                        : "SEARCHING LOADED WORKFLOWS // older PX may limit inventory to 50; absence is not proof a workflow is missing remotely."
                }

                Rectangle {
                    id: workflowActionStatus

                    width: parent.width
                    height: visible ? 34 : 0
                    visible:
                        (root.githubService.actionKind === "delete-workflow" || root.githubService.actionKind === "run")
                        && root.githubService.actionResult !== "READY"

                    color: Colors.black
                    border.width: visible ? 1 : 0
                    border.color:
                        root.githubService.actionResult.indexOf("ERROR //") === 0
                        ? Colors.red
                        : root.githubService.actionBusy
                        ? Colors.orange
                        : Colors.cyan

                    GohuText {
                        anchors {
                            fill: parent
                            margins: 5
                        }

                        text:
                            root.githubService.actionResult
                            + (
                                root.githubService.actionTarget
                                ? " // " + root.githubService.actionTarget
                                : ""
                              )
                        font.pixelSize: 7
                        color:
                            root.githubService.actionResult.indexOf("ERROR //") === 0
                            ? Colors.red
                            : root.githubService.actionBusy
                            ? Colors.orange
                            : Colors.cyan
                        wrapMode: Text.WrapAnywhere
                        maximumLineCount: 2
                        elide: Text.ElideRight
                    }
                }

                Item {
                    width: parent.width
                    height: Math.max(0,
                        parent.height
                        - 31 - workflowSearchRow.height - 7
                        - workflowInventoryNotice.height - 7
                        - (workflowHelp.visible ? workflowHelp.height + 7 : 0)
                        - workflowActionStatus.height
                        - (workflowActionStatus.visible ? 7 : 0))

                    ListView {
                        id: workflowFlick
                        objectName: "gitWorkflowResults"
                        anchors {
                            left: parent.left
                            right: workflowScrollTrack.left
                            top: parent.top
                            bottom: parent.bottom
                            rightMargin: 7
                        }
                        clip: true
                        spacing: 5
                        cacheBuffer: 0
                        reuseItems: false
                        boundsBehavior: Flickable.StopAtBounds
                        model: root.filteredWorkflows
                                delegate: Rectangle {
                                    required property var modelData

                                    readonly property var workflow: modelData.workflow
                                    width: workflowFlick.width
                                    height: 48

                                    color: Colors.black
                                    border.width: 1
                                    border.color: Colors.orange

                                    Row {
                                        anchors {
                                            fill: parent
                                            margins: 6
                                        }

                                        spacing: 6

                                        Column {
                                            width: Math.max(0, parent.width - 242)
                                            anchors.verticalCenter: parent.verticalCenter
                                            spacing: 2

                                            GohuText {
                                                width: parent.width
                                                text: String(workflow.name || workflow.path || "UNKNOWN")
                                                font.pixelSize: 9
                                                color: Colors.white
                                                elide: Text.ElideRight
                                            }

                                            GohuText {
                                                width: parent.width
                                                text: String(workflow.path || "")
                                                font.pixelSize: 9
                                                color: Colors.orange
                                                opacity: 0.78
                                                elide: Text.ElideMiddle
                                            }
                                        }

                                        LibraryButton {
                                            width: 62
                                            objectName: "gitWorkflowControl"
                                            label: "CONTROL"

                                            onTriggered: root.workflowSelected(modelData.sourceIndex)
                                        }

                                        LibraryButton {
                                            width: 54
                                            objectName: "gitWorkflowRun"
                                            actionRole: "run"
                                            label: root.setActionArmed("run-workflow", String(workflow.path || "")) ? "GO?" : "RUN"
                                            enabledAction: !!workflow.path && workflow.state === "active"
                                                && root.githubService.available && !root.githubService.refreshing
                                                && !root.githubService.actionBusy && !root.githubService.factoryBusy
                                            onTriggered: {
                                                const path = String(workflow.path || "");
                                                if (!root.setActionArmed("run-workflow", path)) {
                                                    root.armSetAction("run-workflow", path);
                                                    return;
                                                }
                                                if (root.libraryStore.workflowAvailable(path))
                                                    root.githubService.runWorkflow(path, "");
                                                root.clearSetArm();
                                            }
                                        }

                                        LibraryButton {
                                            width: 68
                                            objectName: "gitWorkflowQueue"
                                            label: "+ QUEUE"

                                            onTriggered: root.libraryStore.addWorkflow(workflow)
                                        }

                                        LibraryButton {
                                            width: 34
                                            label:
                                                root.setActionArmed(
                                                    "delete-workflow",
                                                    String(
                                                        workflow.path
                                                        || ""
                                                    )
                                                )
                                                ? "!"
                                                : "X"
                                            destructive: true
                                            enabledAction:
                                                !root.githubService.actionBusy

                                            onTriggered: {
                                                const path =
                                                    String(
                                                        workflow.path
                                                        || ""
                                                    );

                                                if (!root.setActionArmed(
                                                        "delete-workflow",
                                                        path
                                                    )) {
                                                    root.armSetAction(
                                                        "delete-workflow",
                                                        path
                                                    );
                                                    return;
                                                }

                                                root.githubService
                                                    .deleteWorkflow(path);
                                                root.clearSetArm();
                                            }
                                        }
                                    }
                                }
                    }
                    GohuText {
                        anchors.centerIn: workflowFlick
                        visible: root.filteredWorkflows.length === 0
                        text: root.githubService.refreshing ? "LOADING WORKFLOWS" :
                            root.workflowQuery.trim().length ? "NO MATCH IN LOADED WORKFLOWS" : "NO LOADED WORKFLOWS"
                        color: Colors.cyan
                        font.pixelSize: 10
                    }

                    NeonScrollBar {

                        handleStyle: "star"
                        id: workflowScrollTrack

                        flickable: workflowFlick

                        x: parent.width - width
                        y: 0
                        height: parent.height
                        z: 2

                        barAreaWidth: 9
                        railWidth: 9
                        barHandleWidth: 5
                        minimumHandleHeight: 26
                        scrollThreshold: 0
                        autoHide: false

                        railColor: Colors.black
                        railOpacity: scrollable ? 1.0 : 0.28
                        railRadius: 0
                        railBorderWidth: 1
                        railBorderColor: Colors.orange
                        railGlowEnabled: true
                        railGlowOpacity: 0.20
                        railGlowColor: Colors.orange

                        handleColor: Colors.magenta
                        handleOpacity: scrollable ? 0.92 : 0.0672
                        barHandleRadius: 0
                        handleBorderWidth: 0
                        handleGlowEnabled: true

                        interactive: scrollable
                        preserveDragOffset: true
                        accountForContentOrigin: true
                        clickToJump: true
                        wheelEnabled: true
                        pointerCursorShape: Qt.ArrowCursor
                    }
                }
            }
        }
    }
}
