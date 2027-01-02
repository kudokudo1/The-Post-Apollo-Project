import QtQuick
import QtQuick.Effects
import qs.components

Rectangle {
    id: root

    required property var lifecycleService
    required property var queueProvider
    required property var queueLifecycleService
    required property var threadProvider
    required property var threadLifecycleService

    property string repositorySlug: ""
    property int pullRequestNumber: 0
    property string pullRequestTitle: ""
    property string pullRequestState: ""
    property bool pullRequestDraft: false
    property string pullRequestHeadSha: ""
    property string pullRequestBaseRef: ""
    property string pullRequestHeadRef: ""
    property bool externallyManagedTarget: false

    property string pullRequestBody: ""
    property bool pullRequestBodyAvailable: false
    property string pullRequestCheckSummary: "UNKNOWN"
    property string pullRequestReviewSummary: "UNKNOWN"
    property string pullRequestMergeSummary: "UNKNOWN"
    property bool factsBusy: false
    property string factsError: ""
    property string mode: "overview"
    property string armedAction: ""
    property int selectedThreadIndex: -1
    property string activeLifecycleAction: ""
    property string completedLifecycleAction: ""
    property bool completedLifecycleSuccess: false
    readonly property bool isOpen: String(pullRequestState || "").toUpperCase() === "OPEN"
    readonly property bool isClosed: String(pullRequestState || "").toUpperCase() === "CLOSED"
    readonly property bool isMerged: String(pullRequestState || "").toUpperCase() === "MERGED"

    // The service's active operation, not an arbitrary countdown, owns the
    // progress indicator. A command may dwell at 90% until verified.
    function markDraftReady() {
        if (!hasTarget || !isOpen || !pullRequestDraft) return false;
        clearArm();
        return startLifecycleAction("draft-toggle", function() {
            return lifecycleService.markReady(repositorySlug, pullRequestNumber);
        });
    }

    function startLifecycleAction(token, callback) {
        if (!hasTarget || lifecycleService.busy)
            return false;
        completedLifecycleAction = "";
        activeLifecycleAction = token;
        const accepted = callback();
        if (!accepted)
            activeLifecycleAction = "";
        return accepted;
    }

    readonly property bool hasTarget:
        repositorySlug.trim().length > 0
        && pullRequestNumber > 0
    readonly property string queueTargetKey: repositorySlug + "|" + pullRequestNumber
        + "|" + pullRequestBaseRef + "|" + pullRequestHeadSha
    property string activeQueueAction: ""
    property string completedQueueAction: ""
    property bool completedQueueSuccess: false
    property string activeQueueTarget: ""
    property string queueLifecycleTarget: ""
    readonly property bool queueLifecycleCurrent: queueLifecycleTarget === queueTargetKey
    readonly property bool queueScopeCurrent: !!queueProvider && hasTarget
        && queueProvider.repositorySlug === repositorySlug
        && queueProvider.branchName === pullRequestBaseRef
    readonly property bool queueReadCurrent: queueScopeCurrent && !queueProvider.busy
        && !queueProvider.lastError && queueProvider.status !== "READY"
    readonly property bool queueUsable: queueReadCurrent && queueProvider.queueAvailable
    readonly property var queueEntry: queueUsable
        ? queueProvider.entryForPullRequest(pullRequestNumber) : null
    readonly property var currentQueuePreview: {
        const p = queueLifecycleService ? queueLifecycleService.preview || {} : {};
        return p.repository === repositorySlug && Number(p.number) === pullRequestNumber
            && p.baseBranch === pullRequestBaseRef
            && String(p.headSha || "").toLowerCase() === pullRequestHeadSha.toLowerCase()
            ? p : ({});
    }
    onQueueTargetKeyChanged: {
        activeQueueAction = "";
        completedQueueAction = "";
        activeQueueTarget = "";
        clearArm();
    }
    function startQueueAction(token, callback) {
        if (!hasTarget || activeQueueAction !== "")
            return false;
        completedQueueAction = "";
        activeQueueTarget = queueTargetKey;
        if (token !== "queue-refresh") queueLifecycleTarget = queueTargetKey;
        activeQueueAction = token;
        const accepted = callback();
        if (!accepted && activeQueueAction === token)
            finishQueueAction(token, false);
        return accepted;
    }
    function finishQueueAction(token, succeeded) {
        if (activeQueueAction !== token || activeQueueTarget !== queueTargetKey)
            return;
        completedQueueSuccess = succeeded;
        completedQueueAction = token;
        activeQueueAction = "";
        activeQueueTarget = "";
    }
    readonly property string queueEmptyText: {
        if (!queueScopeCurrent)
            return "QUEUE NOT READ // REFRESH TO READ THE TARGET BRANCH";
        if (queueProvider.busy)
            return "READING QUEUE // WAITING FOR GITHUB";
        if (queueProvider.lastError)
            return "QUEUE READ FAILED // REFRESH TO RETRY";
        if (!queueReadCurrent)
            return "QUEUE NOT READ // REFRESH TO READ THE TARGET BRANCH";
        if (!queueProvider.queueAvailable)
            return "NO MERGE QUEUE CONFIGURED // GitHub has no native merge queue for this branch. Ordinary PR merge is available in OVERVIEW and CONTROL.";
        if (queueProvider.totalCount === 0)
            return "QUEUE EMPTY // No pull requests are waiting to merge.";
        return "QUEUE ENTRIES NOT RETURNED // Refresh to inspect the available entries.";
    }
    readonly property var selectedThread:
        threadProvider
        && selectedThreadIndex >= 0
        && selectedThreadIndex < threadProvider.threads.length
        ? threadProvider.threadAt(selectedThreadIndex)
        : null
    readonly property bool anyBusy:
        (lifecycleService && lifecycleService.busy)
        || (queueProvider && queueProvider.busy)
        || (queueLifecycleService && queueLifecycleService.busy)
        || (threadProvider && threadProvider.busy)
        || (threadLifecycleService && threadLifecycleService.busy)

    color: Colors.dark
    border.width: 1
    border.color: Colors.magenta

    signal targetRefreshRequested()
    signal closeRequested()

    function clearArm() {
        armedAction = "";
    }

    function refreshFacts() {
        clearArm();

        if (!hasTarget)
            return false;

        if (queueProvider && !queueProvider.busy)
            queueProvider.refresh(repositorySlug, pullRequestBaseRef);

        if (threadProvider && !threadProvider.busy)
            threadProvider.refresh(repositorySlug, pullRequestNumber);

        targetRefreshRequested();
        return true;
    }

    function syncEvidence(value) {
        const row = ((value || {}).pullRequest) || {};

        if (Number(row.number || 0) !== pullRequestNumber)
            return;

        if (externallyManagedTarget)
            return;

        if (row.title !== undefined)
            pullRequestTitle = String(row.title || "");
        if (row.state !== undefined)
            pullRequestState = String(row.state || "");
        if (row.isDraft !== undefined)
            pullRequestDraft = Boolean(row.isDraft);
        if (row.headRefOid)
            pullRequestHeadSha = String(row.headRefOid);
        if (row.baseRefName)
            pullRequestBaseRef = String(row.baseRefName);
        if (row.headRefName)
            pullRequestHeadRef = String(row.headRefName);
    }

    function armOrRun(token, callback) {
        if (armedAction !== token) {
            armedAction = token;
            return false;
        }

        armedAction = "";
        callback();
        return true;
    }

    function topCommentId(thread) {
        const comments =
            thread && Array.isArray(thread.comments)
            ? thread.comments
            : [];

        if (comments.length === 0)
            return "";

        return String((comments[0] || {}).fullDatabaseId || "");
    }

    onRepositorySlugChanged: {
        mode = "overview";
        clearArm();
        selectedThreadIndex = -1;
    }

    onPullRequestNumberChanged: {
        mode = "overview";
        clearArm();
        selectedThreadIndex = -1;
        activeLifecycleAction = "";
        completedLifecycleAction = "";
    }

    onModeChanged: clearArm()
    onPullRequestHeadShaChanged: clearArm()
    onPullRequestStateChanged: clearArm()
    onPullRequestDraftChanged: clearArm()
    onPullRequestBodyChanged: clearArm()
    onVisibleChanged: {
        if (visible && hasTarget) {
            mode = "overview";
            refreshFacts();
        }
    }

    Connections {
        target: root.lifecycleService
        ignoreUnknownSignals: true

        function onMutationFinished(
            mutationSucceeded,
            evidenceVerified,
            operation,
            evidence
        ) {
            root.clearArm();
            root.completedLifecycleSuccess =
                mutationSucceeded && evidenceVerified;
            root.completedLifecycleAction = root.activeLifecycleAction;
            root.activeLifecycleAction = "";

            if (mutationSucceeded && evidenceVerified)
                root.syncEvidence(evidence);

            if (mutationSucceeded)
                root.refreshFacts();
        }
    }

    Connections {
        target: root.queueProvider
        ignoreUnknownSignals: true
        function onRefreshed() {
            if (root.queueScopeCurrent)
                root.finishQueueAction("queue-refresh", root.queueReadCurrent);
        }
    }

    Connections {
        target: root.queueLifecycleService
        ignoreUnknownSignals: true

        function onPreviewReady(preview) {
            root.finishQueueAction("queue-preview-" + preview.action,
                root.currentQueuePreview.action === preview.action);
        }

        function onPreviewFailed(detail) {
            if (root.activeQueueAction.indexOf("queue-preview-") === 0)
                root.finishQueueAction(root.activeQueueAction, false);
        }

        function onQueueChanged(repository, number, queued, evidence) {
            if (String(repository || "") !== root.repositorySlug
                    || Number(number || 0) !== root.pullRequestNumber)
                return;

            if (root.queueProvider && !root.queueProvider.busy)
                root.queueProvider.refresh(
                    root.repositorySlug,
                    root.pullRequestBaseRef
                );
        }

        function onMutationFinished(
            mutationSucceeded,
            evidenceVerified,
            operation,
            evidence
        ) {
            root.clearArm();
            root.finishQueueAction("queue-execute-" + operation,
                mutationSucceeded && evidenceVerified);
        }
    }

    Connections {
        target: root.threadLifecycleService
        ignoreUnknownSignals: true

        function onThreadChanged(repository, number, threadId, evidence) {
            if (String(repository || "") !== root.repositorySlug
                    || Number(number || 0) !== root.pullRequestNumber)
                return;

            if (root.threadProvider && !root.threadProvider.busy)
                root.threadProvider.refresh(
                    root.repositorySlug,
                    root.pullRequestNumber
                );
        }

        function onMutationFinished(
            mutationSucceeded,
            evidenceVerified,
            operation,
            evidence
        ) {
            root.clearArm();
        }
    }

    component ActionButton: Rectangle {
        id: button

        property string label: ""
        property bool repeatArtwork: false
        property var repeatLifecycle: null
        readonly property bool showRepeatArtwork: repeatArtwork && (!!repeatLifecycle || visualPhase === "idle")
        Accessible.name: repeatArtwork ? label : ""
        property color accent: Colors.cyan
        property bool glowLabel: false
        property bool enabledAction: true
        property bool selectedAction: false
        property string actionToken: ""
        property string queueActionToken: ""
        objectName: queueActionToken
        readonly property bool queueCompletionMatches: queueActionToken.length > 0
            && root.completedQueueAction === queueActionToken
        property real loadingProgress: 0.0
        property bool loadingComplete: false
        property string visualPhase: "idle"
        property double visualClock: 0
        property double lastPhaseEvidenceAt: 0
        readonly property bool quietOperation: loading
            && lastPhaseEvidenceAt > 0
            && visualClock - lastPhaseEvidenceAt >= 8000
        readonly property bool loading:
            (actionToken.length > 0
            && root.activeLifecycleAction === actionToken)
            || (queueActionToken.length > 0 && root.activeQueueAction === queueActionToken)

        signal triggered()

        onLoadingChanged: {
            if (repeatLifecycle) return;
            if (loading) {
                loadingComplete = false;
                loadingProgress = 0.0;
                visualPhase = "running";
                lastPhaseEvidenceAt = Date.now();
                visualClock = lastPhaseEvidenceAt;
                progressSlow.restart();
                progressFinish.stop();
                progressReset.stop();
            } else {
                progressSlow.stop();
                if ((actionToken.length > 0
                        && root.completedLifecycleAction === actionToken
                        && root.completedLifecycleSuccess)
                        || (queueCompletionMatches && root.completedQueueSuccess)) {
                    loadingComplete = true;
                    progressFinish.restart();
                } else if ((actionToken.length > 0
                        && root.completedLifecycleAction === actionToken)
                        || queueCompletionMatches) {
                    loadingComplete = false;
                    visualPhase = "failure";
                    progressReset.restart();
                } else {
                    // A changed PR target or abandoned action is not failure.
                    loadingComplete = false;
                    loadingProgress = 0.0;
                    visualPhase = "idle";
                    progressReset.stop();
                }
            }
        }

        // GitHub CLI stdout is collected at completion; a stage transition
        // is evidence, silence is only "no new evidence", not a failure.
        Connections {
            target: button.queueActionToken.length > 0
                ? root.queueLifecycleService : root.lifecycleService
            ignoreUnknownSignals: true
            function onPhaseChanged() {
                if (button.loading && button.queueActionToken !== "queue-refresh")
                    button.lastPhaseEvidenceAt = Date.now();
            }
        }
        Timer {
            interval: 400
            repeat: true
            running: !button.repeatLifecycle && button.loading && button.visible
            onTriggered: button.visualClock = Date.now()
        }

        NumberAnimation {
            id: progressSlow
            target: button
            property: "loadingProgress"
            from: 0.0
            to: 0.9
            duration: 3600
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            id: progressFinish
            target: button
            property: "loadingProgress"
            to: 1.0
            duration: 260
            onFinished: {
                button.visualPhase = "success";
                progressReset.restart();
            }
        }
        Timer {
            id: progressReset
            interval: 1500
            repeat: false
            onTriggered: {
                button.loadingComplete = false;
                button.loadingProgress = 0.0;
                button.visualPhase = "idle";
            }
        }

        height: 29
        // Keep the active fill readable while the mutation temporarily
        // disables another click on its originating button.
        opacity: (enabledAction || loading || loadingComplete) ? 1.0 : 0.36
        color:
            selectedAction || mouse.containsMouse
            ? Colors.black
            : Colors.dark
        border.width: selectedAction ? 2 : 1
        border.color: selectedAction ? Colors.orange : accent

        Item {
            id: progressSurface
            anchors.fill: parent
            anchors.margins: 1
            clip: true
            z: 1
            visible: !button.repeatLifecycle && button.visualPhase !== "idle"
            EnergyProgressFace {
                anchors.fill: parent
                variant: "omnitrix"
                // The button owns its existing hue, not the animation.
                energyColor: button.accent
                chassisColor: button.accent
                phase: button.visualPhase
                progressMode: "timed"
                progress: button.loadingProgress
                activityMotionEnabled: !button.quietOperation
            }
        }

        GohuText {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.rightMargin: 3
            font.pixelSize: 6
            color: button.accent
            text: "NO NEW PHASE"
            visible: !button.repeatLifecycle && button.quietOperation
            z: 2
        }

        GohuText {
            id:actionText
            visible:!button.showRepeatArtwork
            anchors.centerIn: parent
            width: parent.width - 8
            z: 2
            text: button.label
            horizontalAlignment: Text.AlignHCenter
            font.pixelSize: 9
            color: !button.repeatLifecycle && (button.loading || button.loadingComplete)
                   ? Colors.black : button.accent
            elide: Text.ElideRight
            layer.enabled: visible && button.glowLabel && button.enabledAction
                           && button.visualPhase === "idle"
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: button.accent
                shadowOpacity: 0.8
                shadowBlur: 0.55
                shadowHorizontalOffset: 0
                shadowVerticalOffset: 0
            }
        }

        Loader {
            active:button.showRepeatArtwork; anchors.fill:parent; z:2
            sourceComponent:ResetActionContent {
                activationTarget: button
                activationMode: "triggered"
                caption:button.label; captionPixelSize:9; ink:actionText.color
                glowEnabled:button.glowLabel&&button.enabledAction
                showToolTip:mouse.containsMouse
                repeatLifecycle: button.repeatLifecycle
                failureInk: mouse.containsMouse || mouse.pressed || button.selectedAction ? actionText.color : Colors.red
            }
        }

        MouseArea {
            id: mouse
            anchors.fill: parent
            z: 3
            enabled: button.enabledAction
            hoverEnabled: true
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: button.triggered()
        }
    }

    component InputField: Rectangle {
        id: field

        property alias text: editor.text
        property string placeholder: ""
        property color accent: Colors.cyan

        height: 29
        color: Colors.black
        border.width: editor.activeFocus ? 2 : 1
        border.color: editor.activeFocus ? Colors.magenta : accent

        TextInput {
            id: editor
            anchors.fill: parent
            anchors.leftMargin: 7
            anchors.rightMargin: 7
            verticalAlignment: TextInput.AlignVCenter
            activeFocusOnPress: true
            selectByMouse: true
            clip: true
            font.family: "GohuFont 11 Nerd Font Mono"
            font.pixelSize: 9
            color: Colors.magenta
            selectionColor: Colors.magenta
            selectedTextColor: Colors.black
            cursorDelegate: Rectangle { width: 2; color: Colors.orange }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: !editor.text && !editor.activeFocus
                text: field.placeholder
                font.family: editor.font.family
                font.pixelSize: editor.font.pixelSize
                color: field.accent
                opacity: 0.42
            }
        }
    }

    component MultiLineField: Rectangle {
        id: field

        property alias text: editor.text
        property string placeholder: ""
        property color accent: Colors.cyan

        color: Colors.black
        border.width: editor.activeFocus ? 2 : 1
        border.color: editor.activeFocus ? Colors.magenta : accent

        Flickable {
            id: syntagmaPane1
            anchors.fill: parent
            anchors.margins: 6
            clip: true
            contentWidth: width
            contentHeight: Math.max(height, editor.implicitHeight)

            TextEdit {
                id: editor
                width: Math.max(0, parent.width - 20)
                wrapMode: TextEdit.Wrap
                selectByMouse: true
                font.family: "GohuFont 11 Nerd Font Mono"
                font.pixelSize: 9
                color: Colors.magenta
                selectionColor: Colors.magenta
                selectedTextColor: Colors.black
                cursorDelegate: Rectangle { width: 2; color: Colors.orange }

                Text {
                    visible: !editor.text && !editor.activeFocus
                    text: field.placeholder
                    font.family: editor.font.family
                    font.pixelSize: editor.font.pixelSize
                    color: field.accent
                    opacity: 0.42
                }
            }
        }
        NeonScrollBar {
            flickable: syntagmaPane1
            handleStyle: "star"
            visible: syntagmaPane1.visible && scrollable
        }
    }

    component StatusBox: Rectangle {
        id: statusBox
        property string text: ""
        property color accent: Colors.cyan
        property bool detail: false

        height: detail ? 94 : 38
        color: Colors.black
        border.width: 1
        border.color: accent

        // Real errors should not disappear into a one-line ellipsis. Text
        // wraps and can be scrolled when GitHub supplies a longer reason.
        Flickable {
            id: statusScroll
            anchors.fill: parent
            anchors.margins: 6
            clip: true
            contentWidth: width
            contentHeight: Math.max(height, statusText.implicitHeight + 4)
            boundsBehavior: Flickable.StopAtBounds
            GohuText {
                id: statusText
                width: Math.max(0, statusScroll.width - (statusBox.detail ? 20 : 0))
                text: statusBox.text
                font.pixelSize: detail ? 10 : 9
                color: statusBox.accent
                wrapMode: Text.WrapAnywhere
            }
        }
        NeonScrollBar {
            flickable: statusScroll
            handleStyle: "star"
            visible: statusBox.detail && scrollable
        }
    }

    Column {
        anchors.fill: parent
        anchors.margins: 8
        spacing: 7

        SectionFrame {
            width: parent.width
            height: 52
            fillColor: Colors.black
            borderWidth: 1
            borderColor: Colors.magenta
            inset: 7

            Row {
                anchors.fill: parent
                spacing: 6

                Column {
                    width: parent.width - 470
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2

                    GohuText {
                        width: parent.width
                        text:
                            root.hasTarget
                            ? "PULL REQUEST // #"
                                + String(root.pullRequestNumber)
                                + " // "
                                + String(root.pullRequestTitle || "UNTITLED")
                            : "PULL REQUEST // NO TARGET"
                        font.pixelSize: 12
                        color: Colors.magenta
                        elide: Text.ElideRight
                    }

                    GohuText {
                        width: parent.width
                        text:
                            String(root.repositorySlug || "NO REPOSITORY")
                            + " // "
                            + String(root.pullRequestHeadRef || "HEAD")
                            + " -> "
                            + String(root.pullRequestBaseRef || "BASE")
                            + " // "
                            + (
                                root.pullRequestDraft
                                ? "DRAFT"
                                : String(root.pullRequestState || "UNKNOWN")
                              )
                        font.pixelSize: 9
                        color: Colors.cyan
                        elide: Text.ElideRight
                    }
                }

                BackDaggerButton {
                    objectName: "gitHubPullRequestBack"
                    width: 82
                    height: 29
                    available: true
                    Accessible.name: "Back to pull requests"
                    onBackRequested: root.closeRequested()
                }

                Repeater {
                    model: ["overview", "control", "queue", "threads"]

                    delegate: ActionButton {
                        required property string modelData

                        width: 65
                        label: modelData.toUpperCase()
                        selectedAction: root.mode === modelData
                        accent:
                            modelData === "control"
                            ? Colors.cyan
                            : modelData === "queue"
                            ? Colors.blue
                            : Colors.magenta
                        onTriggered: root.mode = modelData
                    }
                }

                ActionButton {
                    width: 90
                    label: root.anyBusy ? "WORKING" : "REFRESH"
                    accent: Colors.green
                    enabledAction: root.hasTarget
                    onTriggered: root.refreshFacts()
                }
            }
        }

        StatusBox {
            id: prActionStatus
            width: parent.width
            detail: root.mode === "queue"
                ? (root.queueLifecycleCurrent && !!root.queueLifecycleService.lastError)
                    || (root.queueScopeCurrent && !!root.queueProvider.lastError)
                : !!root.lifecycleService.lastError
                    || root.lifecycleService.busy
                    || !!root.factsError
            text:
                root.armedAction
                ? "ARMED // "
                    + root.armedAction.toUpperCase()
                    + " // PRESS AGAIN TO EXECUTE"
                : root.mode === "queue"
                ? (root.queueLifecycleCurrent && root.queueLifecycleService.lastError
                    ? String(root.queueLifecycleService.lastError)
                    : root.queueScopeCurrent && root.queueProvider.lastError
                    ? String(root.queueProvider.lastError)
                    : root.queueLifecycleCurrent && (root.queueLifecycleService.busy
                        || root.completedQueueAction.indexOf("queue-execute-") === 0
                        || root.completedQueueAction.indexOf("queue-preview-") === 0)
                    ? String(root.queueLifecycleService.status || "QUEUE READY")
                    : root.queueScopeCurrent
                    ? String(root.queueProvider.status || "QUEUE READY")
                    : "QUEUE // REFRESH TARGET BRANCH")
                : root.mode === "threads"
                ? (
                    root.threadLifecycleService.lastError
                    ? "THREAD ACTION // "
                        + root.threadLifecycleService.lastError
                    : String(root.threadProvider.status || "THREADS READY")
                  )
                : (
                    root.lifecycleService.lastError
                    ? "GITHUB ERROR // " + root.lifecycleService.lastError
                    : root.lifecycleService.busy
                    ? "GITHUB WORKING // "
                      + String(root.lifecycleService.operation || "").toUpperCase()
                      + " // " + String(root.lifecycleService.phase || "")
                      + " // AWAITING VERIFIED RESULT"
                    : root.factsError
                    ? "PR DETAILS // " + root.factsError
                    : root.isMerged
                    ? "PR MERGED // READ-ONLY LIFECYCLE // ALREADY INTEGRATED; METADATA AND COMMENTS MAY STILL BE EDITED"
                    : root.isClosed
                    ? "PR CLOSED // REOPEN TO REVIEW, UPDATE BRANCH OR MERGE // METADATA EDITS MAY STILL BE POSSIBLE"
                    : root.factsBusy
                    ? "READING PR DETAILS"
                    : root.pullRequestDraft
                    ? "DRAFT // MARK READY BEFORE MERGING"
                    : root.isOpen
                    ? "OPEN // REVIEW DETAILS AND MERGE OPTIONS"
                    : "PR STATE UNKNOWN // REFRESH BEFORE ACTIONS"
                  )
            accent:
                root.lifecycleService.lastError ? Colors.red
                : root.armedAction
                ? Colors.orange
                : root.mode === "threads"
                ? Colors.magenta
                : root.mode === "queue"
                ? Colors.blue
                : Colors.cyan
        }

        Loader {
            id: detailPaneLoader
            width: parent.width
            height: Math.max(0, parent.height - 52 - prActionStatus.height - 14)
            sourceComponent:
                root.mode === "queue"
                ? queuePane
                : root.mode === "threads"
                ? threadsPane
                : root.mode === "overview"
                ? overviewPane
                : controlPane
        }
    }

    component PullMergeActions: Column {
        spacing: 7
        visible: root.isOpen

        GohuText {
            width: parent.width
            text: root.pullRequestDraft
                ? "MERGE // Mark ready first."
                : "MERGE // Merge preserves commits; squash combines them; rebase replays them. Press again to confirm."
            font.pixelSize: 10
            color: Colors.cyan
            wrapMode: Text.Wrap
        }
        ActionButton {
            visible: root.pullRequestDraft
            width: Math.min(110, parent.width)
            height: 28
            actionToken: "draft-toggle"
            label: "MARK READY"
            accent: Colors.omnitrix
            glowLabel: true
            enabledAction: root.hasTarget && root.isOpen && !root.lifecycleService.busy
            onTriggered: root.markDraftReady()
        }
        SectionFrame {
            width: parent.width
            height: mergeContents.implicitHeight + topInset + bottomInset
            fillColor: Colors.black
            borderWidth: 1
            borderColor: Colors.orange
            inset: 8

            Column {
                id: mergeContents
                width: parent.width
                spacing: 7

                GohuText {
                    width: parent.width
                    text: "MERGE // PINNED TO "
                        + (root.pullRequestHeadSha ? root.pullRequestHeadSha.slice(0, 12) : "UNKNOWN HEAD")
                    font.pixelSize: 10
                    color: Colors.orange
                    elide: Text.ElideRight
                }
                Flow {
                    id: mergeButtons
                    width: parent.width
                    spacing: 7

                    Repeater {
                        model: ["merge", "squash", "rebase"]

                        delegate: ActionButton {
                            required property string modelData
                            actionToken: "merge-" + modelData

                            width: Math.min(120, mergeButtons.width)
                            label:
                                root.armedAction
                                    === "merge-" + modelData
                                ? "CONFIRM "
                                    + modelData.toUpperCase()
                                : modelData.toUpperCase()
                            selectedAction:
                                root.armedAction
                                    === "merge-" + modelData
                            accent: Colors.orange
                            enabledAction:
                                root.hasTarget
                                && root.isOpen
                                && !root.pullRequestDraft
                                && /^[0-9a-fA-F]{40}$/.test(
                                    root.pullRequestHeadSha
                                   )
                                && !root.lifecycleService.busy
                            onTriggered: root.armOrRun(
                                "merge-" + modelData,
                                function() {
                                    root.startLifecycleAction("merge-" + modelData, function() {
                                        return root.lifecycleService.mergePullRequest(
                                            root.repositorySlug,
                                            root.pullRequestNumber,
                                            modelData,
                                            root.pullRequestHeadSha,
                                            true,
                                            "",
                                            ""
                                        );
                                    });
                                }
                            )
                        }
                    }
                }
            }
        }
    }

    Component {
        id: overviewPane

        Flickable {
            id: overviewScroll
            clip: true
            contentWidth: width
            contentHeight: overviewColumn.height
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: overviewColumn
                width: Math.max(0, overviewScroll.width - 20)
                spacing: 7

                GohuText {
                    width: parent.width
                    text: root.isMerged ? "MERGED // COMPLETE"
                          : root.isClosed ? "CLOSED // NOT MERGED"
                          : root.pullRequestDraft ? "OPEN // DRAFT"
                          : root.isOpen ? "OPEN // ACTIVE" : "UNKNOWN STATE"
                    font.pixelSize: 13
                    color: root.isMerged ? Colors.magenta : Colors.cyan
                    wrapMode: Text.Wrap
                }
                GohuText {
                    width: parent.width
                    text: root.isMerged
                        ? "This PR has already been merged. Branch updates, reviews and merge actions are no longer available."
                        : root.isClosed
                        ? "Reopen from CONTROL if work should continue. Closing is not merging."
                        : root.pullRequestDraft
                        ? "Mark this pull request ready below before merging."
                        : "Merge options are below. Branch updates and reviews are in CONTROL. GitHub still enforces permissions and branch rules."
                    font.pixelSize: 10
                    color: Colors.white
                    wrapMode: Text.Wrap
                }
                GohuText {
                    width: parent.width
                    text: "CHECKS // " + root.pullRequestCheckSummary
                        + "\nREVIEW // " + root.pullRequestReviewSummary
                        + "\nMERGE STATE // " + root.pullRequestMergeSummary
                        + "\nHEAD // " + (root.pullRequestHeadSha || "UNKNOWN")
                    font.pixelSize: 10
                    color: Colors.cyan
                    wrapMode: Text.WrapAnywhere
                }
                GohuText {
                    text: "DESCRIPTION"
                    font.pixelSize: 11
                    color: Colors.magenta
                }
                TextEdit {
                    width: parent.width
                    readOnly: true
                    selectByMouse: true
                    textFormat: TextEdit.PlainText
                    wrapMode: TextEdit.Wrap
                    text: root.pullRequestBodyAvailable
                        ? (root.pullRequestBody || "No description supplied.")
                        : root.factsError ? "Description unavailable. Refresh to retry."
                        : root.factsBusy ? "Loading description..."
                        : "Description not loaded. Refresh to retry."
                    font.family: "GohuFont 11 Nerd Font Mono"
                    font.pixelSize: 11
                    color: Colors.white
                }

                PullMergeActions {
                    objectName: "pullOverviewActions"
                    width: parent.width
                }
            }
            NeonScrollBar {
                flickable: overviewScroll
                handleStyle: "star"
                visible: overviewScroll.visible && scrollable
            }
        }
    }

    Component {
        id: controlPane

        Flickable {
            id: syntagmaPane2
            clip: true
            contentWidth: width
            contentHeight: controlColumn.height

            Column {
                id: controlColumn
                // Keep every PR form and its action buttons LEFT of the
                // permanent star rail. The full 20px lane is intentional.
                width: Math.max(0, syntagmaPane2.width - 20)
                spacing: 7

                GohuText {
                    width: parent.width
                    text: root.isMerged
                        ? "MERGED // Metadata and comments only. No branch or merge actions."
                        : root.isClosed
                        ? "CLOSED // Reopen to resume work. Enter values to enable edit buttons."
                        : "BRANCH / LIFECYCLE // Update Branch incorporates the base branch. Update Rebase replays commits on it. Neither merges this PR."
                    font.pixelSize: 10
                    color: Colors.cyan
                    wrapMode: Text.Wrap
                }
                Row {
                    width: parent.width
                    visible: root.isOpen || root.isClosed
                    height: visible ? 31 : 0
                    spacing: 6

                    ActionButton {
                        visible: root.isOpen
                        width: 100
                        actionToken: "draft-toggle"
                        label:
                            root.pullRequestDraft
                            ? "MARK READY"
                            : "MAKE DRAFT"
                        accent: root.pullRequestDraft ? Colors.omnitrix : Colors.cyan
                        glowLabel: root.pullRequestDraft
                        enabledAction:
                            root.hasTarget
                            && root.isOpen
                            && !root.lifecycleService.busy
                        onTriggered: {
                            root.clearArm();

                            if (root.pullRequestDraft) {
                                root.markDraftReady();
                            } else {
                                root.startLifecycleAction("draft-toggle", function() {
                                    return root.lifecycleService.convertToDraft(
                                    root.repositorySlug,
                                    root.pullRequestNumber
                                );
                                });
                            }
                        }
                    }

                    ActionButton {
                        width: 110
                        visible: root.isOpen
                        actionToken: "update-branch"
                        label:
                            root.armedAction === "update-branch"
                            ? "CONFIRM UPDATE"
                            : "UPDATE BRANCH"
                        selectedAction:
                            root.armedAction === "update-branch"
                        accent: Colors.orange
                        enabledAction:
                            root.hasTarget
                            && root.isOpen
                            && !root.lifecycleService.busy
                        onTriggered: root.armOrRun(
                            "update-branch",
                            function() {
                                root.startLifecycleAction("update-branch", function() {
                                    return root.lifecycleService.updateBranch(
                                        root.repositorySlug,
                                        root.pullRequestNumber,
                                        false,
                                        true
                                    );
                                });
                            }
                        )
                    }

                    ActionButton {
                        width: 112
                        visible: root.isOpen
                        actionToken: "update-rebase"
                        label:
                            root.armedAction === "update-rebase"
                            ? "CONFIRM REBASE"
                            : "UPDATE REBASE"
                        selectedAction:
                            root.armedAction === "update-rebase"
                        accent: Colors.orange
                        enabledAction:
                            root.hasTarget
                            && root.isOpen
                            && !root.lifecycleService.busy
                        onTriggered: root.armOrRun(
                            "update-rebase",
                            function() {
                                root.startLifecycleAction("update-rebase", function() {
                                    return root.lifecycleService.updateBranch(
                                        root.repositorySlug,
                                        root.pullRequestNumber,
                                        true,
                                        true
                                    );
                                });
                            }
                        )
                    }

                    ActionButton {
                        width: 100
                        actionToken: "close-reopen"
                        label:
                            root.isClosed
                            ? "REOPEN"
                            : root.armedAction === "close"
                            ? "CONFIRM CLOSE"
                            : "CLOSE"
                        selectedAction: root.armedAction === "close"
                        accent: Colors.red
                        enabledAction:
                            root.hasTarget
                            && (root.isOpen || root.isClosed)
                            && !root.lifecycleService.busy
                        onTriggered: {
                            if (String(root.pullRequestState || "").toUpperCase()
                                    === "CLOSED") {
                                root.clearArm();
                                root.startLifecycleAction("close-reopen", function() {
                                    return root.lifecycleService.reopenPullRequest(
                                    root.repositorySlug,
                                    root.pullRequestNumber,
                                    ""
                                );
                                });
                                return;
                            }

                            root.armOrRun(
                                "close",
                                function() {
                                    root.startLifecycleAction("close-reopen", function() {
                                    return root.lifecycleService.closePullRequest(
                                        root.repositorySlug,
                                        root.pullRequestNumber,
                                        true,
                                        ""
                                    );
                                });
                                }
                            );
                        }
                    }

                    Item { width: 1; height: 1 }

                    GohuText {
                        width: Math.max(0, parent.width - 458)
                        anchors.verticalCenter: parent.verticalCenter
                        horizontalAlignment: Text.AlignRight
                        text:
                            root.pullRequestHeadSha
                            ? "HEAD // "
                                + root.pullRequestHeadSha.slice(0, 12)
                            : "HEAD // UNKNOWN"
                        font.pixelSize: 9
                        color: Colors.cyan
                        elide: Text.ElideRight
                    }
                }

                Row {
                    width: parent.width
                    height: 31
                    spacing: 6

                    InputField {
                        id: titleInput
                        width: parent.width - 116
                        placeholder:
                            root.pullRequestTitle
                            ? root.pullRequestTitle
                            : "NEW TITLE"
                    }

                    ActionButton {
                        width: 110
                        actionToken: "title"
                        label: "SET TITLE"
                        accent: Colors.cyan
                        enabledAction:
                            root.hasTarget
                            && titleInput.text.trim().length > 0
                            && !root.lifecycleService.busy
                        onTriggered: {
                            root.clearArm();
                            root.startLifecycleAction("title", function() {
                                    return root.lifecycleService.editPullRequest(
                                        root.repositorySlug,
                                        root.pullRequestNumber,
                                        titleInput.text.trim(),
                                        null,
                                        null
                                    );
                                });
                        }
                    }
                }

                Row {
                    width: parent.width
                    height: 31
                    spacing: 6

                    InputField {
                        id: baseInput
                        width: parent.width - 116
                        placeholder:
                            root.pullRequestBaseRef
                            ? "BASE // " + root.pullRequestBaseRef
                            : "NEW BASE BRANCH"
                    }

                    ActionButton {
                        width: 110
                        actionToken: "base"
                        label: "SET BASE"
                        accent: Colors.cyan
                        enabledAction:
                            root.hasTarget
                            && root.isOpen
                            && baseInput.text.trim().length > 0
                            && !root.lifecycleService.busy
                        onTriggered: {
                            root.clearArm();
                            root.startLifecycleAction("base", function() {
                                    return root.lifecycleService.editPullRequest(
                                        root.repositorySlug,
                                        root.pullRequestNumber,
                                        null,
                                        null,
                                        baseInput.text.trim()
                                    );
                                });
                        }
                    }
                }

                GohuText {
                    width: parent.width
                    text: "DESCRIPTION // Load existing text, edit, then confirm replacement. Clearing requires the same confirmation."
                    font.pixelSize: 10
                    color: Colors.cyan
                    wrapMode: Text.Wrap
                }
                Row {
                    id: bodyEditRow
                    width: parent.width
                    height: 96
                    spacing: 6
                    property bool editing: false
                    property string originalBody: ""
                    readonly property bool changed: editing && bodyInput.text !== originalBody
                    readonly property bool current: root.pullRequestBodyAvailable
                        && root.pullRequestBody === originalBody
                    MultiLineField {
                        id: bodyInput
                        width: parent.width - 116
                        height: parent.height
                        enabled: bodyEditRow.editing
                        placeholder: bodyEditRow.editing ? "EMPTY WILL CLEAR DESCRIPTION" : "LOAD BODY TO EDIT"
                        onTextChanged: root.clearArm()
                    }
                    Column {
                        width: 110
                        spacing: 5
                        ActionButton {
                            width: parent.width
                            label: "LOAD BODY"
                            enabledAction: root.hasTarget && root.pullRequestBodyAvailable
                                && !root.lifecycleService.busy && !root.factsBusy && !root.factsError
                            onTriggered: {
                                root.clearArm();
                                bodyEditRow.originalBody = root.pullRequestBody;
                                bodyInput.text = bodyEditRow.originalBody;
                                bodyEditRow.editing = true;
                            }
                        }
                        ActionButton {
                            width: parent.width
                            actionToken: "body"
                            label: root.armedAction === "body"
                                ? (bodyInput.text.length === 0 ? "CONFIRM CLEAR" : "CONFIRM SET")
                                : "SET BODY"
                            accent: Colors.cyan
                            enabledAction: root.hasTarget && bodyEditRow.changed
                                && bodyEditRow.current && !root.lifecycleService.busy && !root.factsBusy && !root.factsError
                            onTriggered: root.armOrRun("body", function() {
                                root.startLifecycleAction("body", function() {
                                    return root.lifecycleService.editPullRequest(
                                        root.repositorySlug, root.pullRequestNumber,
                                        null, bodyInput.text, null
                                    );
                                });
                            })
                        }
                    }
                }

                Row {
                    width: parent.width
                    height: 31
                    spacing: 5

                    InputField {
                        id: metaInput
                        width: Math.max(0, parent.width - 103)
                        placeholder: "LABEL / ASSIGNEE / REVIEWER / MILESTONE"
                    }

                    ActionButton {
                        width: 88
                        actionToken: "label-add"
                        label: "+ LABEL"
                        enabledAction:
                            metaInput.text.trim().length > 0
                            && !root.lifecycleService.busy
                        onTriggered: root.startLifecycleAction("label-add", function() {
                            return root.lifecycleService.updateLabels(
                            root.repositorySlug,
                            root.pullRequestNumber,
                            [metaInput.text.trim()],
                            []
                        );
                        })
                    }

                }

                GohuText {
                    width: parent.width
                    text: "METADATA // Enter a label, login or milestone, then choose the corresponding action."
                    font.pixelSize: 10
                    color: Colors.cyan
                    wrapMode: Text.Wrap
                }

                // A single row of 552px fixed buttons made the entry unusable.
                // Keep controls in two rows, with a usable full text field.
                Row {
                    width: parent.width
                    height: 31
                    spacing: 5

                    ActionButton {
                        width: 88
                        actionToken: "label-remove"
                        label: "- LABEL"
                        accent: Colors.red
                        enabledAction:
                            metaInput.text.trim().length > 0
                            && !root.lifecycleService.busy
                        onTriggered: root.startLifecycleAction("label-remove", function() {
                            return root.lifecycleService.updateLabels(
                            root.repositorySlug,
                            root.pullRequestNumber,
                            [],
                            [metaInput.text.trim()]
                        );
                        })
                    }

                    ActionButton {
                        width: 104
                        actionToken: "assignee"
                        label: "+ ASSIGNEE"
                        enabledAction:
                            metaInput.text.trim().length > 0
                            && !root.lifecycleService.busy
                        onTriggered: root.startLifecycleAction("assignee", function() {
                            return root.lifecycleService.updateAssignees(
                            root.repositorySlug,
                            root.pullRequestNumber,
                            [metaInput.text.trim()],
                            []
                        );
                        })
                    }

                    ActionButton {
                        width: 104
                        actionToken: "reviewer"
                        label: "+ REVIEWER"
                        enabledAction:
                            metaInput.text.trim().length > 0
                            && !root.lifecycleService.busy
                        onTriggered: root.startLifecycleAction("reviewer", function() {
                            return root.lifecycleService.updateReviewers(
                            root.repositorySlug,
                            root.pullRequestNumber,
                            [metaInput.text.trim()],
                            []
                        );
                        })
                    }

                    ActionButton {
                        width: 92
                        actionToken: "milestone"
                        label: "MILESTONE"
                        enabledAction:
                            metaInput.text.trim().length > 0
                            && !root.lifecycleService.busy
                        onTriggered: root.startLifecycleAction("milestone", function() {
                            return root.lifecycleService.setMilestone(
                            root.repositorySlug,
                            root.pullRequestNumber,
                            metaInput.text.trim()
                        );
                        })
                    }

                    ActionButton {
                        width: 76
                        actionToken: "milestone-clear"
                        label: "CLEAR"
                        accent: Colors.red
                        enabledAction: !root.lifecycleService.busy
                        onTriggered: root.startLifecycleAction("milestone-clear", function() {
                            return root.lifecycleService.clearMilestone(
                            root.repositorySlug,
                            root.pullRequestNumber
                        );
                        })
                    }
                }

                Rectangle {
                    width: parent.width
                    height: 132
                    color: Colors.black
                    border.width: 1
                    border.color: Colors.magenta

                    Column {
                        anchors.fill: parent
                        anchors.margins: 7
                        spacing: 6

                        GohuText {
                            text: "REVIEW / COMMENT"
                            font.pixelSize: 10
                            color: Colors.magenta
                        }

                        MultiLineField {
                            id: reviewInput
                            width: parent.width
                            height: 58
                            placeholder: "TYPE COMMENT OR REVIEW TEXT"
                            accent: Colors.magenta
                        }

                        Row {
                            width: parent.width
                            height: 29
                            spacing: 6

                            ActionButton {
                                width: 94
                                actionToken: "comment"
                                label: "COMMENT"
                                accent: Colors.cyan
                                enabledAction:
                                    reviewInput.text.trim().length > 0
                                    && !root.lifecycleService.busy
                                onTriggered: root.startLifecycleAction("comment", function() {
                            return root.lifecycleService.commentPullRequest(
                                    root.repositorySlug,
                                    root.pullRequestNumber,
                                    reviewInput.text.trim()
                                );
                        })
                            }

                            ActionButton {
                                width: 94
                                visible: root.isOpen
                                actionToken: "review-approve"
                                label: "APPROVE"
                                accent: Colors.green
                                enabledAction:
                                    root.isOpen && !root.lifecycleService.busy
                                onTriggered: root.startLifecycleAction("review-approve", function() {
                            return root.lifecycleService.reviewPullRequest(
                                    root.repositorySlug,
                                    root.pullRequestNumber,
                                    "approve",
                                    reviewInput.text.trim()
                                );
                        })
                            }

                            ActionButton {
                                width: 106
                                visible: root.isOpen
                                actionToken: "review-comment"
                                label: "REVIEW COMMENT"
                                accent: Colors.cyan
                                enabledAction:
                                    root.isOpen &&
                                    reviewInput.text.trim().length > 0
                                    && !root.lifecycleService.busy
                                onTriggered: root.startLifecycleAction("review-comment", function() {
                            return root.lifecycleService.reviewPullRequest(
                                    root.repositorySlug,
                                    root.pullRequestNumber,
                                    "comment",
                                    reviewInput.text.trim()
                                );
                        })
                            }

                            ActionButton {
                                width: 126
                                visible: root.isOpen
                                actionToken: "review-changes"
                                label: "REQUEST CHANGES"
                                accent: Colors.orange
                                enabledAction:
                                    root.isOpen &&
                                    reviewInput.text.trim().length > 0
                                    && !root.lifecycleService.busy
                                onTriggered: root.startLifecycleAction("review-changes", function() {
                            return root.lifecycleService.reviewPullRequest(
                                    root.repositorySlug,
                                    root.pullRequestNumber,
                                    "request-changes",
                                    reviewInput.text.trim()
                                );
                        })
                            }
                        }
                    }
                }

                PullMergeActions {
                    width: parent.width
                }
            }
            NeonScrollBar {
                flickable: syntagmaPane2
                handleStyle: "star"
                visible: syntagmaPane2.visible && scrollable
            }
        }
    }

    Component {
        id: queuePane

        Item {
            clip: true

            // One bounded viewport: controls, preview and entries all scroll
            // together instead of adding a full-height list below fixed rows.
            ListView {
                id: syntagmaPane3
                objectName: "queueViewport"
                anchors.fill: parent
                clip: true
                spacing: 4
                boundsBehavior: Flickable.StopAtBounds
                model: root.queueUsable ? root.queueProvider.entries : []

                header: Column {
                    width: Math.max(0, syntagmaPane3.width - 20)
                    spacing: 6

                    Flow {
                        width: parent.width
                        spacing: 7

                        ActionButton {
                            width: 118
                            repeatArtwork: true; label: "REFRESH QUEUE"
                            repeatLifecycle: root.queueScopeCurrent ? root.queueProvider.refreshLifecycle : ({phase:"idle",progress:-1})
                            accent: Colors.blue
                            queueActionToken: "queue-refresh"
                            enabledAction: root.hasTarget && root.queueProvider.refreshAvailable
                                && root.activeQueueAction === ""
                            onTriggered: {
                                root.clearArm();
                                root.startQueueAction("queue-refresh", function() {
                                    return root.queueProvider.refresh(root.repositorySlug, root.pullRequestBaseRef);
                                });
                            }
                        }
                        ActionButton {
                            width: 126
                            label: "PREVIEW ENQUEUE"
                            accent: Colors.blue
                            queueActionToken: "queue-preview-enqueue"
                            enabledAction: root.queueUsable && root.isOpen && !root.pullRequestDraft
                                && !root.queueEntry && /^[0-9a-fA-F]{40}$/.test(root.pullRequestHeadSha)
                                && !root.queueLifecycleService.busy && root.activeQueueAction === ""
                            onTriggered: {
                                root.clearArm();
                                root.startQueueAction("queue-preview-enqueue", function() {
                                    return root.queueLifecycleService.previewEnqueue(
                                        root.repositorySlug, root.pullRequestNumber, root.pullRequestHeadSha);
                                });
                            }
                        }
                        ActionButton {
                            width: 126
                            label: "PREVIEW DEQUEUE"
                            accent: Colors.orange
                            queueActionToken: "queue-preview-dequeue"
                            enabledAction: root.queueUsable && root.isOpen && !root.pullRequestDraft
                                && !!root.queueEntry && !root.queueLifecycleService.busy
                                && root.activeQueueAction === ""
                            onTriggered: {
                                root.clearArm();
                                root.startQueueAction("queue-preview-dequeue", function() {
                                    return root.queueLifecycleService.previewDequeue(
                                        root.repositorySlug, root.pullRequestNumber);
                                });
                            }
                        }
                    }

                    GohuText {
                        width: parent.width
                        color: Colors.blue
                        font.pixelSize: 10
                        text: "QUEUE // " + (root.pullRequestBaseRef || "UNKNOWN BRANCH")
                            + (root.queueUsable ? " // " + root.queueProvider.totalCount + " ENTRIES" : "")
                        wrapMode: Text.WrapAnywhere
                    }
                    GohuText {
                        width: parent.width
                        color: Colors.blue
                        font.pixelSize: 10
                        text: root.queueEntry
                            ? "THIS PR // POSITION " + String(root.queueEntry.position || "?")
                                + " // " + String(root.queueEntry.stateLabel || root.queueEntry.state || "")
                            : root.queueUsable ? "THIS PR // NOT IN QUEUE" : "THIS PR // QUEUE STATUS UNAVAILABLE"
                        wrapMode: Text.WrapAnywhere
                    }

                    SectionFrame {
                        width: parent.width
                        height: queuePreviewColumn.implicitHeight + 16
                        fillColor: Colors.black
                        borderWidth: 1
                        borderColor: root.currentQueuePreview.action ? Colors.orange : Colors.blue
                        inset: 8

                        Column {
                            id: queuePreviewColumn
                            anchors.fill: parent
                            spacing: 6

                            GohuText {
                                width: parent.width
                                text: root.currentQueuePreview.action
                                    ? "PREVIEW // " + String(root.currentQueuePreview.action).toUpperCase()
                                    : "PREVIEW // NONE"
                                font.pixelSize: 11
                                color: Colors.orange
                                wrapMode: Text.WrapAnywhere
                            }
                            GohuText {
                                width: parent.width
                                text: root.currentQueuePreview.pullRequestId
                                    ? "BASE // " + String(root.currentQueuePreview.baseBranch || "")
                                        + " // HEAD // " + String(root.currentQueuePreview.headSha || "").slice(0, 12)
                                    : "BUILD A FRESH PREVIEW BEFORE EXECUTION"
                                font.pixelSize: 9
                                color: Colors.cyan
                                wrapMode: Text.WrapAnywhere
                            }
                            Flow {
                                width: parent.width
                                spacing: 7

                                ActionButton {
                                    width: 150
                                    label: "EXECUTE ENQUEUE"
                                    accent: Colors.green
                                    queueActionToken: "queue-execute-enqueue"
                                    enabledAction: root.queueUsable && root.isOpen && !root.pullRequestDraft
                                        && root.currentQueuePreview.action === "enqueue" && !root.queueEntry
                                        && !root.queueLifecycleService.busy && root.activeQueueAction === ""
                                    onTriggered: root.startQueueAction("queue-execute-enqueue", function() {
                                        return root.queueLifecycleService.executeEnqueue();
                                    })
                                }
                                ActionButton {
                                    width: 150
                                    label: root.armedAction === "dequeue" ? "CONFIRM DEQUEUE" : "EXECUTE DEQUEUE"
                                    selectedAction: root.armedAction === "dequeue"
                                    accent: Colors.red
                                    queueActionToken: "queue-execute-dequeue"
                                    enabledAction: root.queueUsable && root.isOpen && !root.pullRequestDraft
                                        && root.currentQueuePreview.action === "dequeue" && !!root.queueEntry
                                        && !root.queueLifecycleService.busy && root.activeQueueAction === ""
                                    onTriggered: root.armOrRun("dequeue", function() {
                                        root.startQueueAction("queue-execute-dequeue", function() {
                                            return root.queueLifecycleService.executeDequeue(true);
                                        });
                                    })
                                }
                            }
                        }
                    }
                    GohuText {
                        width: parent.width
                        color: Colors.blue
                        font.pixelSize: 10
                        text: "QUEUE ENTRIES"
                    }
                    Item { width: 1; height: 2 }
                }

                footer: GohuText {
                    width: Math.max(0, syntagmaPane3.width - 20)
                    height: syntagmaPane3.count === 0 ? implicitHeight + 12 : 0
                    visible: syntagmaPane3.count === 0
                    text: root.queueEmptyText
                    font.pixelSize: 10
                    color: Colors.blue
                    wrapMode: Text.Wrap
                    verticalAlignment: Text.AlignVCenter
                }

                delegate: Rectangle {
                    required property var modelData

                    width: Math.max(0, ListView.view.width - 20)
                    height: 48
                    color: Colors.black
                    border.width: 1
                    border.color:
                        Number(
                            ((modelData || {}).pullRequest || {}).number
                            || 0
                        ) === root.pullRequestNumber
                        ? Colors.orange
                        : Colors.blue

                    Row {
                        anchors.fill: parent
                        anchors.margins: 7
                        spacing: 8

                        GohuText {
                            width: 62
                            anchors.verticalCenter: parent.verticalCenter
                            text: "#" + String(
                                ((modelData || {}).pullRequest || {}).number
                                || "?"
                            )
                            font.pixelSize: 10
                            color: Colors.magenta
                        }

                        GohuText {
                            width: Math.max(0, parent.width - 210)
                            anchors.verticalCenter: parent.verticalCenter
                            text:
                                String(
                                    ((modelData || {}).pullRequest || {}).title
                                    || "UNTITLED"
                                )
                            font.pixelSize: 9
                            color: Colors.white
                            elide: Text.ElideRight
                        }

                        GohuText {
                            width: 126
                            anchors.verticalCenter: parent.verticalCenter
                            horizontalAlignment: Text.AlignRight
                            text:
                                "POS "
                                + String(modelData.position || "?")
                                + " // "
                                + String(
                                    modelData.stateLabel
                                    || modelData.state
                                    || ""
                                  )
                            font.pixelSize: 9
                            color: Colors.blue
                            elide: Text.ElideRight
                        }
                    }
                }

            }
            NeonScrollBar {
                flickable: syntagmaPane3
                handleStyle: "star"
                visible: syntagmaPane3.visible && scrollable
            }
        }
    }

    Component {
        id: threadsPane

        Row {
            spacing: 8

            Rectangle {
                width: Math.floor(parent.width * 0.42)
                height: parent.height
                color: Colors.dark
                border.width: 1
                border.color: Colors.magenta

                Column {
                    anchors.fill: parent
                    anchors.margins: 6
                    spacing: 6

                    Row {
                        width: parent.width
                        height: 30
                        spacing: 6

                        GohuText {
                            width: parent.width - 112
                            anchors.verticalCenter: parent.verticalCenter
                            text:
                                "THREADS // "
                                + String(root.threadProvider.unresolvedCount)
                                + " UNRESOLVED // "
                                + String(root.threadProvider.threadCount)
                                + " TOTAL"
                            font.pixelSize: 9
                            color: Colors.magenta
                            elide: Text.ElideRight
                        }

                        ActionButton {
                            width: 106
                            repeatArtwork: true; label: "REFRESH"
                            repeatLifecycle: root.threadProvider.repositorySlug === root.repositorySlug && root.threadProvider.pullRequestNumber === root.pullRequestNumber ? root.threadProvider.refreshLifecycle : ({phase:"idle",progress:-1})
                            accent: Colors.magenta
                            enabledAction:
                                root.hasTarget
                                && root.threadProvider.refreshAvailable
                            onTriggered: root.threadProvider.refresh(
                                root.repositorySlug,
                                root.pullRequestNumber
                            )
                        }
                    }

                    ListView {
                        id: threadList
                        width: parent.width
                        height: parent.height - 36
                        clip: true
                        spacing: 4
                        model:
                            root.threadProvider
                            ? root.threadProvider.threads
                            : []
                        currentIndex: root.selectedThreadIndex

                        delegate: Rectangle {
                            required property int index
                            required property var modelData

                            width: threadList.width
                            height: 62
                            color:
                                root.selectedThreadIndex === index
                                ? Colors.black
                                : Colors.dark
                            border.width:
                                root.selectedThreadIndex === index
                                ? 2
                                : 1
                            border.color:
                                modelData.isResolved
                                ? Colors.green
                                : modelData.isOutdated
                                ? Colors.orange
                                : Colors.magenta

                            MouseArea {
                                anchors.fill: parent
                                onClicked: {
                                    root.selectedThreadIndex = index;
                                    root.clearArm();
                                }
                            }

                            Column {
                                anchors.fill: parent
                                anchors.margins: 6
                                spacing: 2

                                GohuText {
                                    width: parent.width
                                    text:
                                        String(modelData.primaryState || "")
                                        + " // "
                                        + String(modelData.path || "NO PATH")
                                    font.pixelSize: 9
                                    color:
                                        modelData.isResolved
                                        ? Colors.green
                                        : modelData.isOutdated
                                        ? Colors.orange
                                        : Colors.magenta
                                    elide: Text.ElideRight
                                }

                                GohuText {
                                    width: parent.width
                                    text:
                                        "LINE "
                                        + String(
                                            modelData.line >= 0
                                            ? modelData.line
                                            : modelData.originalLine
                                          )
                                        + " // "
                                        + String(modelData.commentCount || 0)
                                        + " COMMENTS // "
                                        + String(
                                            modelData.latestCommentAuthor
                                            || "UNKNOWN"
                                          )
                                    font.pixelSize: 8
                                    color: Colors.cyan
                                    elide: Text.ElideRight
                                }

                                GohuText {
                                    width: parent.width
                                    text:
                                        String(
                                            (
                                                modelData.latestComment
                                                || {}
                                            ).bodyText
                                            || ""
                                        )
                                    font.pixelSize: 8
                                    color: Colors.white
                                    elide: Text.ElideRight
                                }
                            }
                        }
                    }
                    NeonScrollBar {
                        flickable: threadList
                        handleStyle: "star"
                        mountingParent: threadList.parent.parent
                        visible: threadList.visible && scrollable
                    }
                }
            }

            Rectangle {
                width: parent.width - Math.floor(parent.width * 0.42) - 8
                height: parent.height
                color: Colors.black
                border.width: 1
                border.color: Colors.cyan

                Column {
                    anchors.fill: parent
                    anchors.margins: 7
                    spacing: 6

                    GohuText {
                        width: parent.width
                        text:
                            root.selectedThread
                            ? String(root.selectedThread.path || "NO PATH")
                                + " // LINE "
                                + String(
                                    root.selectedThread.line >= 0
                                    ? root.selectedThread.line
                                    : root.selectedThread.originalLine
                                  )
                                + " // "
                                + String(
                                    root.selectedThread.primaryState || ""
                                  )
                            : "SELECT A REVIEW THREAD"
                        font.pixelSize: 10
                        color: Colors.magenta
                        elide: Text.ElideRight
                    }

                    ListView {
                        id: syntagmaPane5
                        width: parent.width
                        height: parent.height - 150
                        clip: true
                        spacing: 4
                        model:
                            root.selectedThread
                            ? root.selectedThread.comments
                            : []

                        delegate: Rectangle {
                            required property var modelData

                            width: ListView.view.width
                            height: Math.max(52, commentText.implicitHeight + 28)
                            color: Colors.dark
                            border.width: 1
                            border.color: Colors.cyan

                            Column {
                                anchors.fill: parent
                                anchors.margins: 6
                                spacing: 3

                                GohuText {
                                    width: parent.width
                                    text:
                                        String(modelData.authorLogin || "UNKNOWN")
                                        + " // "
                                        + String(modelData.updatedAt || modelData.createdAt || "")
                                    font.pixelSize: 8
                                    color: Colors.cyan
                                    elide: Text.ElideRight
                                }

                                GohuText {
                                    id: commentText
                                    width: parent.width
                                    text: String(modelData.bodyText || modelData.body || "")
                                    font.pixelSize: 9
                                    color: Colors.white
                                    wrapMode: Text.Wrap
                                }
                            }
                        }
                    }
                    NeonScrollBar {
                        flickable: syntagmaPane5
                        handleStyle: "star"
                        mountingParent: syntagmaPane5.parent.parent
                        visible: syntagmaPane5.visible && scrollable
                    }

                    MultiLineField {
                        id: replyInput
                        width: parent.width
                        height: 58
                        placeholder: "REPLY TO SELECTED REVIEW THREAD"
                        accent: Colors.magenta
                    }

                    Row {
                        width: parent.width
                        height: 30
                        spacing: 7

                        ActionButton {
                            width: 112
                            label: "REPLY"
                            accent: Colors.cyan
                            enabledAction:
                                !!root.selectedThread
                                && Boolean(root.selectedThread.viewerCanReply)
                                && root.topCommentId(root.selectedThread)
                                && replyInput.text.trim().length > 0
                                && !root.threadLifecycleService.busy
                            onTriggered: {
                                root.clearArm();
                                root.threadLifecycleService.replyToThread(
                                    root.repositorySlug,
                                    root.pullRequestNumber,
                                    root.selectedThread.id,
                                    root.topCommentId(root.selectedThread),
                                    replyInput.text.trim()
                                );
                            }
                        }

                        ActionButton {
                            width: 142
                            label:
                                root.selectedThread
                                && root.selectedThread.isResolved
                                ? (
                                    root.armedAction
                                        === "thread-unresolve"
                                    ? "CONFIRM UNRESOLVE"
                                    : "UNRESOLVE"
                                  )
                                : (
                                    root.armedAction
                                        === "thread-resolve"
                                    ? "CONFIRM RESOLVE"
                                    : "RESOLVE"
                                  )
                            selectedAction:
                                root.armedAction === "thread-resolve"
                                || root.armedAction === "thread-unresolve"
                            accent:
                                root.selectedThread
                                && root.selectedThread.isResolved
                                ? Colors.orange
                                : Colors.green
                            enabledAction:
                                !!root.selectedThread
                                && !root.threadLifecycleService.busy
                                && (
                                    root.selectedThread.isResolved
                                    ? Boolean(
                                        root.selectedThread.viewerCanUnresolve
                                      )
                                    : Boolean(
                                        root.selectedThread.viewerCanResolve
                                      )
                                   )
                            onTriggered: {
                                if (!root.selectedThread)
                                    return;

                                const resolving =
                                    !root.selectedThread.isResolved;
                                const token =
                                    resolving
                                    ? "thread-resolve"
                                    : "thread-unresolve";

                                root.armOrRun(
                                    token,
                                    function() {
                                        if (resolving) {
                                            root.threadLifecycleService.resolveThread(
                                                root.repositorySlug,
                                                root.pullRequestNumber,
                                                root.selectedThread.id,
                                                true
                                            );
                                        } else {
                                            root.threadLifecycleService.unresolveThread(
                                                root.repositorySlug,
                                                root.pullRequestNumber,
                                                root.selectedThread.id,
                                                true
                                            );
                                        }
                                    }
                                );
                            }
                        }

                        GohuText {
                            width: parent.width - 268
                            anchors.verticalCenter: parent.verticalCenter
                            horizontalAlignment: Text.AlignRight
                            text:
                                root.threadProvider.threadsTruncated
                                || root.threadProvider.commentsTruncated
                                ? "BOUNDED READ // MORE THREAD DATA EXISTS"
                                : "THREAD READ COMPLETE"
                            font.pixelSize: 8
                            color:
                                root.threadProvider.threadsTruncated
                                || root.threadProvider.commentsTruncated
                                ? Colors.orange
                                : Colors.cyan
                            elide: Text.ElideRight
                        }
                    }
                }
            }
        }
    }
}
