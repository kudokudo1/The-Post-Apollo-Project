import QtQuick
import "../../components"

// Display the exact read-only observation, then obtain explicit confirmation.
// Neither opening this pane nor selecting a TASKS mode starts a writer.
Rectangle {
    id: pane
    required property string startupRoute
    property var provider: null
    readonly property var review: provider ? provider.productionReview : null
    readonly property var identity: review ? review.review.identity : null
    readonly property var readOnlyPreview: review && review.preview ? review.preview : null
    readonly property bool canInspect: !!provider && provider.productionReviewAvailable
    readonly property bool canConfirm: canInspect && !!identity

    // This pane is visible only in the opened widget's storage-review modes.
    // Wait for startup route and the existing pinned inspector to be ready.
    property bool autoInspectedThisOpen: false
    readonly property bool autoInspectReady: visible && startupRoute === "SQLITE" && canInspect
    function requestOpenInspection() {
        if (!autoInspectReady || autoInspectedThisOpen) return;
        autoInspectedThisOpen = true;
        provider.inspectProduction(); // Read-only; never confirms writer access.
    }
    onAutoInspectReadyChanged: {
        if (autoInspectReady) Qt.callLater(requestOpenInspection);
    }
    onVisibleChanged: {
        if (!visible) autoInspectedThisOpen = false;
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
        anchors.fill:parent
        anchors.margins:12
        contentHeight:body.implicitHeight
        clip:true
        Column {
            id:body
            width:parent.width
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
                visible: !!pane.identity
                width: parent.width
                color: Colors.yellow
                wrapMode: Text.WordWrap
                text: !pane.readOnlyPreview ? "READ-ONLY LIST UNAVAILABLE // INSPECTION AND CONFIRM STILL AVAILABLE"
                    : pane.readOnlyPreview.total === 0 ? "READ-ONLY PREVIEW // NO TASKS"
                    : "READ-ONLY PREVIEW // " + pane.readOnlyPreview.items.length + " OF " + pane.readOnlyPreview.total
            }
            ListView {
                id: previewList
                width: body.width
                height: Math.min(Math.max(contentHeight, count > 0 ? 24 : 0), 160)
                visible: count > 0
                clip: true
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
            ActionButton {
                objectName:"productionConfirm"
                visible:!!pane.identity
                width:parent.width;height:38
                label:"CONFIRM / OPEN TASKS"
                accentColor:Colors.green
                available:pane.canConfirm
                keyboardActivationSignal:"leftClicked"
                onLeftClicked: if(pane.canConfirm)pane.provider.confirmProductionReview(pane.identity,true)
            }
            TaskGlowText {
                width:parent.width
                text:pane.startupRoute==="CHECKING"
                    ? "Checking the storage route. Editing is closed."
                    : pane.startupRoute!=="SQLITE"
                    ? "Storage could not be safely selected. JSON remains closed. Review the migration and activation records."
                    : "Inspect the current database, then review its exact identity before opening editing. No interrupted save is replayed."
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
                onLeftClicked: if(pane.canInspect)pane.provider.inspectProduction()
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
}
