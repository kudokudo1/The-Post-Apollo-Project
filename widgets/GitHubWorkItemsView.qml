import QtQuick
import Quickshell
import qs.components

Item {
    id: root

    required property var workService
    required property var projectService
    required property var gitService

    property var keyboardHost: null

    property string kind: "issues"
    property string stateFilter: isPulls ? "open" : "all"
    property bool showProjectControls: false
    property string projectFilter: "all"
    property string searchText: ""
    property string armedProjectRemoveUrl: ""

    signal pullRequestControlRequested(var row)
    signal issueControlRequested(var row)
    signal issueCreateRequested()

    readonly property bool isPulls: kind === "pulls"
    readonly property var sourceRows:
        isPulls
        ? workService.pulls
        : workService.issues
    readonly property bool busy:
        isPulls
        ? workService.pullsBusy
        : workService.issuesBusy
    readonly property string lastError:
        isPulls
        ? workService.pullsError
        : workService.issuesError
    readonly property var visibleRows:
        filteredRows()

    function filteredRows() {
        const rows = Array.isArray(sourceRows) ? sourceRows : [];
        const state = String(stateFilter || "all").toLowerCase();
        const projectMode =
            String(projectFilter || "all").toLowerCase();
        const query = String(searchText || "").trim().toLowerCase();
        const out = [];

        for (let i = 0; i < rows.length; ++i) {
            const row = rows[i] || {};
            const rowState = workService.rowState(row).toLowerCase();
            const closedLike =
                rowState === "closed"
                || rowState === "merged";

            if (state === "open" && rowState !== "open")
                continue;

            if (state === "closed" && !closedLike)
                continue;

            const itemUrl = workService.rowUrl(row);
            const inProject =
                projectService.selectedNumber() > 0
                && projectService.containsItemUrl(itemUrl);

            if (projectMode === "in" && !inProject)
                continue;

            if (projectMode === "out" && inProject)
                continue;

            if (query) {
                const haystack = [
                    workService.rowNumber(row),
                    workService.rowTitle(row),
                    workService.rowAuthor(row),
                    workService.rowState(row),
                    isPulls
                    ? workService.pullBranches(row)
                    : workService.issueLabels(row).join(" "),
                    inProject
                    ? projectService.itemStatusByUrl(itemUrl)
                    : ""
                ].join(" ").toLowerCase();

                if (haystack.indexOf(query) < 0)
                    continue;
            }

            out.push(row);
        }

        return out;
    }

    function refresh() {
        armedProjectRemoveUrl = "";

        if (isPulls)
            workService.refreshPulls(gitService.repoRemoteSlug);
        else
            workService.refreshIssues(gitService.repoRemoteSlug);

        if (!projectService.busy
                && projectService.projects.length === 0)
            projectService.refreshProjects();
        else if (!projectService.busy
                && projectService.selectedNumber() > 0)
            projectService.refreshSelectedProject();
    }

    function stepProjectStatus(url, delta) {
        armedProjectRemoveUrl = "";
        projectService.moveItemStatusByUrl(url, delta);
    }

    function removeFromProject(url) {
        const clean = String(url || "");

        if (!clean)
            return;

        if (armedProjectRemoveUrl !== clean) {
            armedProjectRemoveUrl = clean;
            return;
        }

        armedProjectRemoveUrl = "";
        projectService.removeItemByUrl(clean, true);
    }

    component ViewButton: Rectangle {
        id: button

        property string label: ""
        property bool selectedAction: false
        property bool openKey: false
        Accessible.role: Accessible.Button
        Accessible.name: button.label
        property bool enabledAction: true
        property bool primaryBlue: false
        property color accent: primaryBlue ? Colors.blue : Colors.cyan
        property bool progressBusy: false
        property string progressPhase: "idle"
        property double progressClock: 0
        property double progressStartedAt: 0
        readonly property bool progressQuiet: progressBusy
            && progressClock - progressStartedAt >= 8000
        onProgressBusyChanged: {
            if (progressBusy) {
                progressPhase = "running";
                progressStartedAt = Date.now();
                progressClock = progressStartedAt;
                progressResultHold.stop();
            } else if (progressPhase === "running") {
                progressPhase = root.lastError ? "failure" : "success";
                progressResultHold.restart();
            }
        }
        Timer {
            interval: 400
            repeat: true
            running: button.progressBusy && button.visible
            onTriggered: button.progressClock = Date.now()
        }
        Timer {
            id: progressResultHold
            interval: 1300
            repeat: false
            onTriggered: button.progressPhase = "idle"
        }
        property int keyboardListIndex: -1

        readonly property bool keyboardSelected:
            !!root.keyboardHost
            && root.keyboardHost.gitKeyboardControl === button
        readonly property bool keyboardSelector:
            keyboardSelected
            && root.keyboardHost.gitSelectorSource === "keyboard"
        readonly property bool mouseSelector:
            keyboardSelected
            && root.keyboardHost.gitSelectorSource === "mouse"

        signal triggered()

        Component.onCompleted: {
            if (root.keyboardHost)
                root.keyboardHost.registerGitKeyboardControl(button);
        }

        Component.onDestruction: {
            if (root.keyboardHost)
                root.keyboardHost.unregisterGitKeyboardControl(button);
        }

        onKeyboardSelectedChanged: {
            if (keyboardSelected && keyboardListIndex >= 0)
                root.ensureListIndexVisible(keyboardListIndex);
        }

        height: 28
        opacity: 1.0
        color:
            keyboardSelector || selectedAction
            ? Colors.yellow
            : Colors.black
        border.width:
            keyboardSelector || mouseSelector
            ? 2
            : 1
        border.color:
            openKey ? (mouse.pressed || selectedAction ? Colors.magenta : Colors.orange) :
            keyboardSelector || mouseSelector
            ? Colors.orange
            : selectedAction
            ? Colors.orange
            : mouse.containsMouse
            ? Colors.orange
            : accent

        EnergyProgressFace {
            anchors.fill: parent
            anchors.margins: 1
            z: 0
            clip: true
            visible: button.progressPhase !== "idle"
            variant: "default"
            energyColor: button.accent
            chassisColor: button.accent
            phase: button.progressPhase
            progressMode: "indeterminate"
            activityMotionEnabled: !button.progressQuiet
        }

        GohuText {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.rightMargin: 3
            font.pixelSize: 6
            color: button.accent
            text: "NO RESPONSE"
            visible: button.progressQuiet
            z: 2
        }

        GohuText {
            id: buttonLabel
            visible: !button.openKey
            anchors.centerIn: parent
            text: button.label
            font.pixelSize: 9
            color:
                button.keyboardSelector
                || button.selectedAction
                ? Colors.magenta
                : button.accent
            opacity:
                button.enabledAction
                ? 1.0
                : 0.34
        }

        TextHashGlow {
            safeSource: buttonLabel
            foregroundColor: buttonLabel.color
            requestedVisible: !button.openKey && root.isPulls && button.enabledAction && button.visible
        }

        Loader {
            active:button.openKey
            anchors.fill:parent
            opacity:button.enabledAction?1:.34
            sourceComponent:OpenActionContent {
                caption:button.label;captionPixelSize:9
                captionColor:button.keyboardSelector||button.selectedAction?Colors.magenta:Colors.orange
                artworkHovered:button.enabledAction&&(mouse.containsMouse||button.keyboardSelector);artworkPressed:button.enabledAction&&mouse.pressed;artworkSelected:button.enabledAction&&button.selectedAction
                illuminate:button.enabledAction&&!mouse.containsMouse&&!button.selectedAction&&!button.keyboardSelector
            }
        }

        MouseArea {
            id: mouse
            anchors.fill: parent
            enabled: button.enabledAction
            hoverEnabled: true
            cursorShape:
                enabled
                ? Qt.PointingHandCursor
                : Qt.ArrowCursor

            onEntered: {
                if (root.keyboardHost)
                    root.keyboardHost
                        .selectGitControlFromMouse(button);
            }

            onPositionChanged: {
                if (root.keyboardHost)
                    root.keyboardHost
                        .selectGitControlFromMouse(button);
            }

            onClicked: {
                if (root.keyboardHost)
                    root.keyboardHost
                        .selectGitControlFromMouse(button);

                button.triggered();
            }
        }
    }

    component SearchField: Rectangle {
        id: field

        property alias text: editor.text
        property string placeholderText: "SEARCH"

        readonly property bool keyboardSelected:
            !!root.keyboardHost
            && root.keyboardHost.gitKeyboardControl === field
        readonly property bool keyboardSelector:
            keyboardSelected
            && root.keyboardHost.gitSelectorSource === "keyboard"

        signal triggered()

        Component.onCompleted: {
            if (root.keyboardHost)
                root.keyboardHost.registerGitKeyboardControl(field);
        }

        Component.onDestruction: {
            if (root.keyboardHost)
                root.keyboardHost.unregisterGitKeyboardControl(field);
        }

        onTriggered: editor.forceActiveFocus()

        height: 28
        color: Colors.black
        border.width: keyboardSelector ? 2 : 1
        border.color:
            editor.activeFocus
            ? Colors.magenta
            : keyboardSelector
            ? Colors.orange
            : Colors.cyan

        TextInput {
            id: editor
            anchors {
                fill: parent
                leftMargin: 8
                rightMargin: 8
            }

            activeFocusOnPress: true
            selectByMouse: true
            verticalAlignment: TextInput.AlignVCenter
            font.family: "GohuFont 11 Nerd Font Mono"
            font.pixelSize: 9
            color: Colors.white
            selectionColor: Colors.magenta
            selectedTextColor: Colors.black
            clip: true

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

                if (activeFocus) {
                    root.keyboardHost.gitKeyboardControl = field;
                    root.keyboardHost.activeTextEditor = editor;
                } else if (root.keyboardHost.activeTextEditor === editor) {
                    root.keyboardHost.activeTextEditor = null;
                }
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: !editor.text && !editor.activeFocus
                text: field.placeholderText
                font.family: editor.font.family
                font.pixelSize: editor.font.pixelSize
                color: Colors.cyan
                opacity: 0.40
            }
        }
    }

    function ensureListIndexVisible(index) {
        const target = Number(index);

        if (!isFinite(target)
                || target < 0
                || target >= root.visibleRows.length)
            return;

        sourceList.positionViewAtIndex(
            target,
            ListView.Contain
        );
    }

    onVisibleChanged: {
        if (visible)
            refresh();
    }

    Connections {
        target: root.gitService

        function onRepoRemoteSlugChanged() {
            if (root.visible)
                root.refresh();
        }
    }

    Column {
        anchors.fill: parent
        spacing: root.isPulls ? 4 : 8

        SectionFrame {
            width: parent.width
            height: root.isPulls && !root.showProjectControls ? 30 : 54
            fillColor: Colors.dark
            borderWidth: 1
            borderColor: Colors.cyan
            inset: 8

            Column {
                anchors.fill: parent
                spacing: 3

                Row {
                    width: parent.width
                    height: 20

                    GohuText {
                        width: parent.width - 210
                        anchors.verticalCenter: parent.verticalCenter
                        text:
                            (root.isPulls ? root.stateFilter.toUpperCase() + " PULL REQUESTS // " : "ALL ISSUES // ")
                            + String(root.visibleRows.length)
                        font.pixelSize: 12
                        color: Colors.magenta
                        elide: Text.ElideRight
                    }

                    GohuText {
                        width: 210
                        anchors.verticalCenter: parent.verticalCenter
                        horizontalAlignment: Text.AlignRight
                        text:
                            root.gitService.repoRemoteSlug
                            || "NO ACTIVE REPOSITORY"
                        font.pixelSize: 9
                        color:
                            root.gitService.repoRemoteSlug
                            ? Colors.blue
                            : Colors.orange
                        elide: Text.ElideLeft
                    }
                }

                GohuText {
                    width: parent.width
                    visible: !root.isPulls || root.showProjectControls
                    text:
                        "PROJECT TARGET // "
                        + (
                            root.projectService.selectedNumber() > 0
                            ? (
                                "#"
                                + String(root.projectService.selectedNumber())
                                + " // "
                                + root.projectService.selectedTitle()
                              )
                            : "NO PROJECT SELECTED"
                          )
                    font.pixelSize: 9
                    color:
                        root.projectService.selectedNumber() > 0
                        ? Colors.cyan
                        : Colors.orange
                    elide: Text.ElideRight
                }
            }
        }

        Row {
            id: filterRow
            width: parent.width
            height: 28
            spacing: 4

            GohuText {
                visible: root.isPulls
                width: 45
                anchors.verticalCenter: parent.verticalCenter
                text: "FILTER"
                color: Colors.magenta
                font.pixelSize: 10
            }

            ViewButton {
                visible: !root.isPulls
                width: 52
                height: parent.height
                label: "ALL"
                selectedAction: root.stateFilter === "all"
                onTriggered: root.stateFilter = "all"
            }

            ViewButton {
                width: 58
                height: parent.height
                label: "OPEN"
                accent: root.isPulls ? Colors.green : Colors.cyan
                selectedAction: root.stateFilter === "open"
                onTriggered: root.stateFilter = "open"
            }

            ViewButton {
                width: 64
                height: parent.height
                label: "CLOSED"
                accent: root.isPulls ? Colors.magenta : Colors.cyan
                selectedAction: root.stateFilter === "closed"
                onTriggered: root.stateFilter = "closed"
            }

            ViewButton {
                visible: root.isPulls
                width: 44
                label: "ALL"
                selectedAction: root.stateFilter === "all"
                onTriggered: root.stateFilter = "all"
            }

            SearchField {
                id: searchField
                width:
                    parent.width
                    - (root.isPulls ? 371 : 362)
                height: parent.height
                placeholderText:
                    root.isPulls
                    ? "SEARCH PULL REQUESTS"
                    : "SEARCH ISSUES"

                onTextChanged:
                    root.searchText = text
            }

            ViewButton {
                visible: !root.isPulls
                width: 92
                height: parent.height
                label: "NEW ISSUE"
                primaryBlue: true
                enabledAction:
                    !root.busy
                    && !!root.gitService.repoRemoteSlug
                onTriggered: root.issueCreateRequested()
            }

            ViewButton {
                visible: root.isPulls
                width: 64
                label: "PROJECT"
                accent: Colors.magenta
                selectedAction: root.showProjectControls
                onTriggered: {
                    root.showProjectControls = !root.showProjectControls;
                    if (!root.showProjectControls) root.projectFilter = "all";
                }
            }

            ViewButton {
                width: 72
                height: parent.height
                accent: root.isPulls ? Colors.yellow : Colors.blue
                label: root.busy ? "..." : "REFRESH"
                progressBusy: root.isPulls && root.busy
                primaryBlue: true
                enabledAction: !root.busy && !!root.gitService.repoRemoteSlug
                onTriggered: root.refresh()
            }
        }

        Row {
            visible: !root.isPulls || root.showProjectControls
            width: parent.width
            height: visible ? 28 : 0
            spacing: 6

            GohuText {
                width: 96
                anchors.verticalCenter: parent.verticalCenter
                text: "PROJECT FILTER"
                font.pixelSize: 9
                color: Colors.magenta
            }

            ViewButton {
                width: 62
                height: parent.height
                label: "ALL"
                selectedAction: root.projectFilter === "all"
                onTriggered: {
                    root.projectFilter = "all";
                    root.armedProjectRemoveUrl = "";
                }
            }

            ViewButton {
                width: 88
                height: parent.height
                label: "IN PROJECT"
                selectedAction: root.projectFilter === "in"
                enabledAction:
                    root.projectService.selectedNumber() > 0
                onTriggered: {
                    root.projectFilter = "in";
                    root.armedProjectRemoveUrl = "";
                }
            }

            ViewButton {
                width: 92
                height: parent.height
                label: "OUTSIDE"
                selectedAction: root.projectFilter === "out"
                enabledAction:
                    root.projectService.selectedNumber() > 0
                onTriggered: {
                    root.projectFilter = "out";
                    root.armedProjectRemoveUrl = "";
                }
            }

            GohuText {
                width: parent.width - 356
                anchors.verticalCenter: parent.verticalCenter
                horizontalAlignment: Text.AlignRight
                text:
                    root.projectService.selectedNumber() > 0
                    ? (
                        "#"
                        + String(root.projectService.selectedNumber())
                        + " // "
                        + root.projectService.selectedTitle()
                      )
                    : "NO PROJECT SELECTED"
                font.pixelSize: 9
                color:
                    root.projectService.selectedNumber() > 0
                    ? Colors.cyan
                    : Colors.orange
                elide: Text.ElideLeft
            }
        }

        Rectangle {
            width: parent.width
            height: Math.max(0, parent.height - (root.isPulls ? (root.showProjectControls ? 126 : 66) : 134))
            color: Colors.black
            border.width: 1
            border.color: root.lastError ? Colors.red : Colors.cyan

            ListView {
                id: sourceList

                anchors {
                    fill: parent
                    margins: 8
                    // Keep row content clear of the newly starred indicator.
                    // Star cross-axis footprint is larger than the old 4px rail.
                    rightMargin: scrollTrack.width + 9
                }

                clip: true
                spacing: 5
                model: root.visibleRows
                cacheBuffer: Math.max(height, 416)
                boundsBehavior: Flickable.StopAtBounds

                delegate: Rectangle {
                    id: sourceRow

                    required property int index
                    required property var modelData

                    readonly property string itemUrl:
                        root.workService.rowUrl(modelData)
                    readonly property bool alreadyAdded:
                        root.projectService.containsItemUrl(itemUrl)
                    readonly property string projectStatus:
                        alreadyAdded
                        ? (
                            root.projectService.itemStatusByUrl(itemUrl)
                            || "NO STATUS"
                          )
                        : ""
                    readonly property string checkState:
                        root.isPulls
                        ? root.workService.pullCheckState(modelData)
                        : ""
                    readonly property string reviewState:
                        root.isPulls
                        ? root.workService.pullReviewState(modelData)
                        : ""
                    readonly property string mergeState:
                        root.isPulls
                        ? root.workService.pullMergeState(modelData)
                        : ""

                    width: sourceList.width
                    height: root.isPulls && !root.showProjectControls ? 76 : 132
                    color: Colors.dark
                    border.width: 1
                    border.color:
                        rowMouse.containsMouse
                        ? Colors.orange
                        : Colors.blue

                    Column {
                        anchors {
                            left: parent.left
                            right: actionColumn.left
                            top: parent.top
                            bottom: parent.bottom
                            margins: 7
                            rightMargin: 8
                        }
                        spacing: root.isPulls ? 1 : 4

                        Row {
                            id: workTitleRow

                            width: parent.width
                            height: root.isPulls ? 17 : 22
                            spacing: 3

                            GohuText {
                                id: workNumberLabel

                                width: implicitWidth
                                anchors.verticalCenter: parent.verticalCenter
                                text:
                                    "#"
                                    + String(
                                        root.workService.rowNumber(
                                            sourceRow.modelData
                                        )
                                      )
                                font.pixelSize: 10
                                color: Colors.orange
                            }

                            GohuText {
                                width:
                                    parent.width
                                    - workNumberLabel.width
                                    - workTitleRow.spacing
                                anchors.verticalCenter: parent.verticalCenter
                                text:
                                    root.workService.rowTitle(
                                        sourceRow.modelData
                                    )
                                font.pixelSize: 11
                                color: Colors.white
                                elide: Text.ElideRight
                            }
                        }

                        GohuText {
                            width: parent.width
                            text:
                                root.workService.rowState(sourceRow.modelData)
                                + (
                                    root.workService.pullIsDraft(sourceRow.modelData)
                                    ? " // DRAFT"
                                    : ""
                                  )
                                + (
                                    root.workService.rowAuthor(sourceRow.modelData)
                                    ? " // @"
                                      + root.workService.rowAuthor(
                                          sourceRow.modelData
                                        )
                                    : ""
                                  )
                            font.pixelSize: 9
                            color:
                                root.workService.rowState(sourceRow.modelData)
                                === "OPEN"
                                ? (root.isPulls && root.workService.pullIsDraft(sourceRow.modelData) ? Colors.orange : Colors.green)
                                : root.workService.rowState(sourceRow.modelData) === "MERGED" ? Colors.magenta : Colors.orange
                            elide: Text.ElideRight
                        }

                        Row {
                            width: parent.width
                            height: root.isPulls ? 15 : 0
                            visible: root.isPulls
                            spacing: 8

                            GohuText {
                                width: (parent.width - 16) / 3
                                anchors.verticalCenter: parent.verticalCenter
                                text:
                                    "CHECKS // "
                                    + root.workService.pullCheckSummary(
                                        sourceRow.modelData
                                    )
                                font.pixelSize: 9
                                color:
                                    sourceRow.checkState === "FAIL"
                                    || sourceRow.checkState === "ERROR"
                                    ? Colors.red
                                    : sourceRow.checkState === "PENDING"
                                    ? Colors.orange
                                    : sourceRow.checkState === "PASS"
                                    ? Colors.green
                                    : Colors.white
                                opacity:
                                    sourceRow.checkState === "NONE"
                                    ? 0.46
                                    : 1.0
                                elide: Text.ElideRight
                            }

                            GohuText {
                                width: (parent.width - 16) / 3
                                anchors.verticalCenter: parent.verticalCenter
                                text:
                                    "APPROVAL // "
                                    + root.workService.pullReviewSummary(
                                        sourceRow.modelData
                                    )
                                font.pixelSize: 9
                                color:
                                    sourceRow.reviewState === "CHANGES_REQUESTED"
                                    || sourceRow.reviewState === "ERROR"
                                    ? Colors.red
                                    : sourceRow.reviewState === "REVIEW_REQUIRED"
                                    ? Colors.orange
                                    : sourceRow.reviewState === "APPROVED"
                                    ? Colors.green
                                    : Colors.white
                                opacity:
                                    sourceRow.reviewState === "NONE"
                                    ? 0.46
                                    : 1.0
                                elide: Text.ElideRight
                            }

                            GohuText {
                                width: (parent.width - 16) / 3
                                anchors.verticalCenter: parent.verticalCenter
                                text:
                                    "MERGE // "
                                    + root.workService.pullMergeSummary(
                                        sourceRow.modelData
                                    )
                                font.pixelSize: 9
                                color:
                                    sourceRow.mergeState === "BLOCKED"
                                    || sourceRow.mergeState === "DIRTY"
                                    ? Colors.red
                                    : sourceRow.mergeState === "BEHIND"
                                    || sourceRow.mergeState === "UNSTABLE"
                                    ? Colors.orange
                                    : sourceRow.mergeState === "CLEAN"
                                    ? Colors.green
                                    : Colors.white
                                elide: Text.ElideRight
                            }
                        }

                        GohuText {
                            width: parent.width
                            text:
                                (
                                    root.isPulls
                                    ? (
                                        root.workService.pullBranches(
                                            sourceRow.modelData
                                        )
                                        || "BRANCH DATA UNAVAILABLE"
                                      )
                                    : (
                                        root.workService.issueLabels(
                                            sourceRow.modelData
                                        ).join(" // ")
                                        || "NO LABELS"
                                      )
                                )
                                + (
                                    sourceRow.alreadyAdded
                                    ? (
                                        " // PROJECT "
                                        + sourceRow.projectStatus
                                      )
                                    : ""
                                  )
                            font.pixelSize: 9
                            color: Colors.cyan
                            opacity: 0.60
                            elide: Text.ElideRight
                        }
                    }

                    Column {
                        id: actionColumn

                        anchors {
                            right: parent.right
                            verticalCenter: parent.verticalCenter
                            rightMargin: 7
                        }

                        width: root.isPulls && !root.showProjectControls ? 70 : 126
                        spacing: root.isPulls ? 3 : 5

                        ViewButton {
                            width: parent.width
                            height: 25
                            label: "OPEN"
                            openKey: true
                            accent: Colors.orange
                            keyboardListIndex: sourceRow.index
                            enabledAction: !!sourceRow.itemUrl
                            onTriggered: {
                                root.armedProjectRemoveUrl = "";

                                if (root.isPulls) {
                                    root.pullRequestControlRequested(
                                        sourceRow.modelData
                                    );
                                } else {
                                    root.issueControlRequested(
                                        sourceRow.modelData
                                    );
                                }
                            }
                        }

                        ViewButton {
                            visible: true
                            width: parent.width
                            height: 25
                            label: root.isPulls ? "GITHUB ↗" : "WEB"
                            keyboardListIndex: sourceRow.index
                            enabledAction: !!sourceRow.itemUrl
                            onTriggered: {
                                root.armedProjectRemoveUrl = "";
                                Qt.openUrlExternally(sourceRow.itemUrl);
                            }
                        }

                        ViewButton {
                            visible: (!root.isPulls || root.showProjectControls) && !sourceRow.alreadyAdded
                            width: parent.width
                            height: 25
                            label: "ADD TO PROJECT"
                            keyboardListIndex: sourceRow.index
                            primaryBlue: true
                            enabledAction:
                                !root.projectService.busy
                                && root.projectService.selectedNumber() > 0
                                && !!sourceRow.itemUrl
                            onTriggered: {
                                root.armedProjectRemoveUrl = "";
                                root.projectService.addExistingItem(
                                    sourceRow.itemUrl,
                                    root.isPulls ? "pull" : "issue"
                                );
                            }
                        }

                        Row {
                            visible: (!root.isPulls || root.showProjectControls) && sourceRow.alreadyAdded
                            width: parent.width
                            height: 25
                            spacing: 4

                            ViewButton {
                                width: (parent.width - 4) / 2
                                height: parent.height
                                label: "◀ STATUS"
                                keyboardListIndex: sourceRow.index
                                enabledAction:
                                    !root.projectService.busy
                                    && root.projectService.statusOptions().length > 0
                                onTriggered:
                                    root.stepProjectStatus(
                                        sourceRow.itemUrl,
                                        -1
                                    )
                            }

                            ViewButton {
                                width: (parent.width - 4) / 2
                                height: parent.height
                                label: "STATUS ▶"
                                keyboardListIndex: sourceRow.index
                                enabledAction:
                                    !root.projectService.busy
                                    && root.projectService.statusOptions().length > 0
                                onTriggered:
                                    root.stepProjectStatus(
                                        sourceRow.itemUrl,
                                        1
                                    )
                            }
                        }

                        ViewButton {
                            visible: (!root.isPulls || root.showProjectControls) && sourceRow.alreadyAdded
                            width: parent.width
                            height: 25
                            keyboardListIndex: sourceRow.index
                            label:
                                root.armedProjectRemoveUrl
                                === sourceRow.itemUrl
                                ? "CONFIRM REMOVE"
                                : "REMOVE PROJECT"
                            enabledAction:
                                !root.projectService.busy
                            onTriggered:
                                root.removeFromProject(
                                    sourceRow.itemUrl
                                )
                        }
                    }

                    MouseArea {
                        id: rowMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.NoButton
                    }
                }

                GohuText {
                    anchors.centerIn: parent
                    visible:
                        !root.busy
                        && root.visibleRows.length === 0
                    text:
                        root.lastError
                        ? "ERROR // " + root.lastError
                        : root.gitService.repoRemoteSlug
                        ? (
                            root.searchText
                            || root.stateFilter !== "all"
                            ? "NO MATCHING ITEMS"
                            : root.isPulls
                            ? "NO PULL REQUESTS"
                            : "NO ISSUES"
                          )
                        : "SELECT A REPOSITORY"
                    font.pixelSize: 10
                    color:
                        root.lastError
                        ? Colors.red
                        : Colors.white
                    opacity: root.lastError ? 1.0 : 0.40
                }
            }

            NeonScrollBar {
                handleStyle: "star"
                id: scrollTrack

                flickable: sourceList

                x: parent.width - width - 5
                y: 5
                height: Math.max(0, parent.height - 10)
                // Keep the complete rail above the clipped work-item list,
                // inside the space already reserved for its 16px star track.
                z: 2

                barAreaWidth: 4
                railWidth: 4
                barHandleWidth: 4
                minimumHandleHeight: 18
                scrollThreshold: 0

                // The historical dark track was display-only and nearly
                // invisible. Use the established cyan Git rail, distinct
                // from the magenta position star, for real track targeting.
                railColor: Colors.cyan
                railOpacity: 0.84
                railRadius: 1
                railGlowEnabled: true
                railGlowOpacity: 0.30
                railGlowColor: Colors.cyan

                handleColor: Colors.magenta
                barHandleRadius: 0
                handleBorderWidth: 0
                handleGlowEnabled: true

                // Mouse click moves to the clicked position; dragging the
                // star moves through long Pull/Issue lists. No row hitboxes
                // are covered because sourceList reserves this right lane.
                interactive: true
                wheelEnabled: true
                clickToJump: true

                visible: scrollable
            }
        }
    }
}
