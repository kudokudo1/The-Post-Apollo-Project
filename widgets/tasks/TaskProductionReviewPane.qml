import QtQuick
import "../../components"

// Display the exact read-only observation. Only an owner-approved, verified
// normal restart may use the same confirmation path automatically.
Rectangle {
    id: pane
    required property string startupRoute
    property var provider: null
    readonly property var review: provider ? provider.productionReview : null
    readonly property var identity: review ? review.review.identity : null
    readonly property var readOnlyPreview: review && review.preview ? review.preview : null
    readonly property bool canInspect: !!provider && provider.productionReviewAvailable
    readonly property bool canConfirm: canInspect && !!identity

    // An opening is the actual TASKS window, not a mode or a transient
    // review-pane visibility change. The normal-only policy must never
    // turn a refusal or a new identity into a retry.
    property bool widgetOpen: visible
    property bool autoInspectedThisOpen: false
    property bool automaticAttemptUsed: false
    property bool automaticInspectionArmed: false
    property int openingGeneration: 0
    property string automaticStatus: ""
    readonly property bool autoInspectReady: widgetOpen && visible && startupRoute === "SQLITE" && canInspect
    readonly property bool automaticReviewReady: autoInspectReady && automaticInspectionArmed
        && !automaticAttemptUsed && !!review && canConfirm

    function requestOpenInspection() {
        if (!autoInspectReady || autoInspectedThisOpen) return;
        autoInspectedThisOpen = true;
        const mayAutomate = !automaticAttemptUsed && !provider.failed;
        // The request first clears any older packet, then arms only its
        // asynchronous result. A retained inspection cannot be admitted.
        if (provider.inspectProduction()) {
            automaticInspectionArmed = mayAutomate;
        } else {
            automaticInspectionArmed = false;
            automaticAttemptUsed = true;
            automaticStatus = "INSPECTION REFUSED // REVIEW MANUALLY";
        }
    }
    function cleanObservation(observed) {
        return observed?.status === "CLEAN_REVIEW"
            && observed.review?.confirmed === false
            && ["writeReady","savedAcknowledged","replayAuthorized","attributionProven"]
                .every(key => observed[key] === false)
            && provider?.exactProductionIdentity(observed.review.identity) === true;
    }
    function considerAutomaticReview() {
        if (!automaticReviewReady) return;
        const observed=review, owner=provider, generation=openingGeneration;
        automaticAttemptUsed=true;
        automaticInspectionArmed=false;
        // First use, unexpected exit, interrupted save and invalid packets
        // remain explicitly reviewable. Merely seeing another packet must
        // not arm an automatic retry within this same opening.
        if (!cleanObservation(observed) || owner.failed) return;
        const exact=Object.freeze(Object.assign({},observed.review.identity));
        Qt.callLater(function() {
            if (generation!==pane.openingGeneration || !pane.widgetOpen) return;
            if (!pane.visible || pane.startupRoute!=="SQLITE" || pane.provider!==owner
                    || owner.failed || !pane.canConfirm || pane.review!==observed
                    || !pane.cleanObservation(pane.review)
                    || pane.identity.revision!==exact.revision
                    || pane.identity.digest!==exact.digest
                    || pane.identity.historyDigest!==exact.historyDigest) {
                pane.automaticStatus="NORMAL RESTART CHANGED // REVIEW MANUALLY";
                return;
            }
            pane.automaticStatus="VERIFIED NORMAL RESTART // OPENING";
            // Same pinned admission and host-side revalidation as the
            // existing explicit button. No writer or recovery bypass.
            if (!owner.confirmProductionReview(exact,true))
                pane.automaticStatus="AUTO-OPEN REFUSED // REVIEW MANUALLY";
        });
    }
    function disarmAutomaticReview() {
        automaticInspectionArmed=false;
        automaticAttemptUsed=true;
    }
    onAutoInspectReadyChanged: {
        if (autoInspectReady) Qt.callLater(requestOpenInspection);
    }
    onAutomaticReviewReadyChanged: {
        if (automaticReviewReady) considerAutomaticReview();
    }
    onWidgetOpenChanged: {
        openingGeneration++;
        if (!widgetOpen) {
            autoInspectedThisOpen=false;
            automaticInspectionArmed=false;
            automaticAttemptUsed=false;
            automaticStatus="";
        }
    }
    onVisibleChanged: {
        if (!visible) {
            autoInspectedThisOpen=false;
            if (automaticInspectionArmed) disarmAutomaticReview();
        }
    }
    Connections {
        target: pane.provider
        function onProductionReviewErrorChanged() {
            if (pane.provider.productionReviewError!=="" && pane.automaticInspectionArmed) {
                pane.disarmAutomaticReview();
                pane.automaticStatus="INSPECTION REFUSED // REVIEW MANUALLY";
            }
        }
        function onFailedChanged() {
            if (pane.provider.failed && pane.widgetOpen) {
                pane.disarmAutomaticReview();
                if (pane.automaticStatus!=="")
                    pane.automaticStatus="AUTO-OPEN FAILED // REVIEW MANUALLY";
            }
        }
    }

    color: Colors.black
    border.color: Colors.cyan
    border.width: 1

    function statusText() {
        if(startupRoute==="CHECKING")return "CHECKING STORAGE"
        if(startupRoute!=="SQLITE" || !provider)return "STORAGE LOCKED"
        if(provider.productionReviewPending)return "INSPECTING DATABASE"
        if(provider.productionReviewError!=="")return "INSPECTION REFUSED"
        if(review){
            const names={
                INITIAL_REVIEW:"FIRST SQLITE SESSION",
                CLEAN_REVIEW:"NORMAL RESTART",
                OWNER_EXIT_REVIEW:"PREVIOUS WRITER EXITED",
                INTERRUPTED_BASELINE:"INTERRUPTED SAVE // ORIGINAL STATE",
                INTERRUPTED_SUCCESSOR_UNATTRIBUTED:"INTERRUPTED SAVE // SUCCESSOR OBSERVED"
            }
            return names[review.status] || "REVIEW REQUIRED"
        }
        if(provider.failed)return "SESSION LOST // REVIEW REQUIRED"
        if(provider.started)return "OPENING REVIEWED SESSION"
        return "SQLITE // REVIEW REQUIRED"
    }

    Flickable {
        id: reviewScroll
        objectName: "taskProductionReviewViewport"
        anchors.fill:parent
        anchors.margins:12
        contentWidth:width
        contentHeight:body.implicitHeight
        flickableDirection:Flickable.VerticalFlick
        boundsBehavior:Flickable.StopAtBounds
        clip:true
        Column {
            id:body
            width:Math.max(0,reviewScroll.width-reviewRail.reservedExtent)
            spacing:10
            TaskGlowText {
                width:parent.width
                text:pane.statusText()
                wrapMode:Text.WordWrap
                font.pixelSize:15
                font.bold:true
                color:Colors.magenta
            }
            TaskGlowText {
                visible: pane.automaticStatus!==""
                width: parent.width
                text: pane.automaticStatus
                wrapMode: Text.WordWrap
                color: pane.automaticStatus.includes("MANUALLY") ? Colors.orange : Colors.cyan
            }
            TaskGlowText {
                visible: !!pane.identity
                width: parent.width
                color: Colors.yellow
                wrapMode: Text.WordWrap
                text: !pane.readOnlyPreview ? "READ-ONLY LIST UNAVAILABLE // INSPECTION AND CONFIRM STILL AVAILABLE"
                    : pane.readOnlyPreview.total === 0 ? "READ-ONLY PREVIEW // NO TASKS"
                    : "READ-ONLY PREVIEW // " + pane.readOnlyPreview.items.length + " OF " + pane.readOnlyPreview.total
            }
            Item {
                id: previewHost
                width: body.width
                height: Math.min(Math.max(previewList.contentHeight, previewList.count > 0 ? 24 : 0), 160)
                visible: previewList.count > 0
                ListView {
                    id: previewList
                    objectName: "taskProductionPreviewViewport"
                    anchors.fill:parent; anchors.rightMargin:previewRail.reservedExtent
                    clip: true; boundsBehavior:Flickable.StopAtBounds
                    model: pane.readOnlyPreview ? pane.readOnlyPreview.items : []
                    delegate: TaskGlowText {
                        required property var modelData
                        width: previewList.width
                        textFormat: Text.PlainText
                        wrapMode: Text.WordWrap
                        color: Colors.white
                        text: (modelData.done ? "DONE // " : "OPEN // ") + modelData.title
                    }
                }
                NeonScrollBar {
                    id: previewRail
                    objectName: "taskProductionPreviewRail"
                    flickable:previewList;geometryHost:previewHost;mountingParent:previewHost
                    accountForContentOrigin:true;edgeInset:2
                    visible:previewHost.visible&&scrollable
                    // This list sits inside the outer review scroll. Keep its
                    // pointer drag and wheel at its own boundary.
                    protectHandleDragFromAncestor:true
                    nestedScrollMode:"contain"
                }
            }
            ActionButton {
                objectName:"productionConfirm"
                visible:!!pane.identity
                width:parent.width;height:38
                label:"CONFIRM / OPEN TASKS"
                accentColor:Colors.green
                available:pane.canConfirm
                keyboardActivationSignal:"leftClicked"
                onWheel:event=>reviewRail.handleWheel(event)
                onLeftClicked: if(pane.canConfirm) {
                    pane.disarmAutomaticReview();
                    pane.automaticStatus="";
                    pane.provider.confirmProductionReview(pane.identity,true);
                }
            }
            TaskGlowText {
                width:parent.width
                text:pane.startupRoute==="CHECKING"
                    ? "Checking the storage route. Editing is closed."
                    : pane.startupRoute!=="SQLITE"
                    ? "Storage could not be safely selected. JSON remains closed. Review the migration and activation records."
                    : "Verified normal restarts open automatically. First sessions, previous writer exits, interrupted saves or changed identities require review. No interrupted save is replayed."
                font.pixelSize:11
                wrapMode:Text.WordWrap
                color:Colors.white
            }
            ActionButton {
                objectName:"productionInspect"
                width:parent.width;height:34
                label:"INSPECT DATABASE"
                accentColor:Colors.magenta
                available:pane.canInspect
                keyboardActivationSignal:"leftClicked"
                onWheel:event=>reviewRail.handleWheel(event)
                onLeftClicked: if(pane.canInspect) {
                    pane.disarmAutomaticReview();
                    pane.automaticStatus="";
                    pane.provider.inspectProduction();
                }
            }
            TaskGlowText {
                visible:!!pane.identity
                width:parent.width
                text:pane.identity ? "REVISION // "+pane.identity.revision : ""
                color:Colors.yellow
                font.pixelSize:12
            }
            TaskGlowText {
                visible:!!pane.identity
                width:parent.width
                text:pane.identity ? "DATABASE SHA256 //\n"+pane.identity.digest : ""
                color:Colors.cyan
                font.pixelSize:11
                wrapMode:Text.WrapAnywhere
            }
            TaskGlowText {
                visible:!!pane.identity
                width:parent.width
                text:pane.identity ? "HISTORY SHA256 //\n"+pane.identity.historyDigest : ""
                color:Colors.cyan
                font.pixelSize:11
                wrapMode:Text.WrapAnywhere
            }
            TaskGlowText {
                visible:!!pane.identity
                width:parent.width
                text:"Confirm only if you accept the observed state. This does not acknowledge a lost save."
                wrapMode:Text.WordWrap
                color:Colors.white
                font.pixelSize:11
            }
        }
    }
    NeonScrollBar {
        id: reviewRail
        objectName: "taskProductionReviewRail"
        flickable:reviewScroll;geometryMode:"viewport";edgeInset:2
        visible:reviewScroll.visible&&scrollable
        protectHandleDragFromAncestor:true
    }

}
