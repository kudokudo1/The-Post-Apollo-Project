import QtQuick
import "../../components"
import qs.services.hub
import "../../services/connections/AiPermissionPreviewPolicy.js" as PreviewPolicy

// III.5g: explicit local selection of saved Notes metadata; no external release.
Column {
    id: preview
    spacing: 7
    property bool expanded: false
    property var draft: PreviewPolicy.blank()
    property var reviewedScope: null
    property string selectedId: ""
    property string lastSelectionKey: ""
    property int checkId: 0
    property string pendingIntent: ""
    readonly property var releaseIntent: PreviewPolicy.releaseIntent(reviewedScope)
    property string checkStatus: ""
    function resetCheck() {
        checkId = 0;
        pendingIntent = "";
        checkStatus = "";
    }
    onReviewedScopeChanged: resetCheck()
    Connections {
        target: preview.expanded && preview.visible ? ApolloHubNotesStore : null
        function onAiScopeChecked(requestId, confirmed) {
            if (preview.checkId !== requestId || !preview.reviewedScope
                    || !preview.expanded || !preview.visible
                    || preview.pendingIntent !== JSON.stringify(preview.releaseIntent)) return;
            preview.checkId = 0;
            preview.pendingIntent = "";
            preview.checkStatus = confirmed ? "SAVED SCOPE CHECKED // NOT A GRANT"
                : "SAVED SCOPE NOT CONFIRMED // REVIEW AGAIN";
        }
    }
    readonly property bool notesDemand: expanded && visible
    function refreshNotesOnEntry() {
        if (notesDemand) ApolloHubNotesStore.requestConsumerRefresh();
    }
    onNotesDemandChanged: refreshNotesOnEntry()
    Component.onCompleted: refreshNotesOnEntry()
    readonly property var selection: notesDemand ? ApolloHubNotesStore.aiSelection() : null
    readonly property var candidate: PreviewPolicy.savedReview(draft, selection, selectedId)

    function selectSavedNote(id) {
        var next = PreviewPolicy.blank();
        next.seconds = draft.seconds;
        next.noteSelected = selectedId !== id;
        selectedId = next.noteSelected ? id : "";
        draft = next;
    }

    onSelectionChanged: {
        const key = selection ? JSON.stringify(selection) : "";
        if (key === lastSelectionKey) return;
        lastSelectionKey = key;
        selectedId = "";
        reviewedScope = null;
        draft = PreviewPolicy.blank();
    }
    onSelectedIdChanged: reviewedScope = null

    function resetPreview() {
        reviewedScope = null;
        selectedId = "";
        draft = PreviewPolicy.blank();
        expanded = false;
    }

    onVisibleChanged: {
        if (!visible) resetPreview();
    }
    onDraftChanged: reviewedScope = null

    Rectangle { width: parent.width; height: 1; color: Colors.cyan }

    ActionButton {
        width: parent.width
        height: 32
        label: preview.expanded ? "CLOSE PERMISSION PREVIEW" : "PERMISSION PREVIEW"
        labelPixelSize: 10
        accentColor: Colors.magenta
        onClicked: {
            if (preview.expanded) preview.resetPreview();
            else preview.expanded = true;
        }
    }

    Column {
        visible: preview.expanded
        width: parent.width
        spacing: 7

        GohuText {
            width: parent.width
            text: "LOCAL SAVED NOTES // NO EXTERNAL ACCESS"
            color: Colors.orange
            font.pixelSize: 11
            wrapMode: Text.WordWrap
        }
        QuietText {
            width: parent.width
            text: "CLAUDE CODE // LIVE ENROLLMENT UNVERIFIED"
            color: Colors.white
            font.pixelSize: 10
            wrapMode: Text.WordWrap
        }
        GohuText {
            width: parent.width
            text: "RESOURCE // NOTES"
            color: Colors.magenta
            font.pixelSize: 10
        }
        QuietText {
            width: parent.width
            visible: !preview.selection
            text: "SAVED NOTES UNAVAILABLE // OPEN NOTES OR FINISH CURRENT OPERATION"
            wrapMode: Text.WordWrap
        }
        QuietText {
            width: parent.width
            visible: !!preview.selection
            text: preview.selection ? "SAVED NOTES // " + preview.selection.notes.length : ""
        }
        Repeater {
            model: preview.selection ? preview.selection.notes : []
            delegate: ActionButton {
                required property var modelData
                width: preview.width
                height: 32
                label: modelData.title + " // " + modelData.id + " / R" + modelData.revision
                labelItem.textFormat: Text.PlainText
                labelPixelSize: 10
                accentColor: Colors.cyan
                selected: preview.selectedId === modelData.id
                onClicked: preview.selectSavedNote(modelData.id)
            }
        }
        QuietText {
            width: parent.width
            text: "ONE NOTE // READ ONLY // ONE RETRIEVAL"
            color: Colors.white
            font.pixelSize: 10
            wrapMode: Text.WordWrap
        }
        GohuText {
            width: parent.width
            text: "FIELDS // SELECT EXPLICITLY"
            color: Colors.magenta
            font.pixelSize: 10
            wrapMode: Text.WordWrap
        }
        Grid {
            width: parent.width
            columns: width >= 150 ? 2 : 1
            spacing: 5
            Repeater {
                model: PreviewPolicy.fieldNames()
                delegate: ActionButton {
                    required property string modelData
                    width: (parent.width - (parent.columns - 1) * parent.spacing) / parent.columns
                    height: 29
                    label: modelData.toUpperCase()
                    labelPixelSize: 10
                    accentColor: Colors.cyan
                    available: preview.draft.noteSelected
                    selected: preview.draft.fields.indexOf(modelData) >= 0
                    onClicked: preview.draft = PreviewPolicy.toggleField(preview.draft, modelData)
                }
            }
        }
        GohuText {
            width: parent.width
            text: "DURATION // PROPOSED SECONDS"
            color: Colors.magenta
            font.pixelSize: 10
            wrapMode: Text.WordWrap
        }
        Grid {
            width: parent.width
            columns: width >= 150 ? 3 : 1
            spacing: 5
            Repeater {
                model: PreviewPolicy.durations()
                delegate: ActionButton {
                    required property int modelData
                    width: (parent.width - (parent.columns - 1) * parent.spacing) / parent.columns
                    height: 29
                    label: modelData + " S"
                    labelPixelSize: 10
                    accentColor: Colors.cyan
                    selected: preview.draft.seconds === modelData
                    onClicked: preview.draft = PreviewPolicy.setDuration(preview.draft, modelData)
                }
            }
        }
        ActionButton {
            width: parent.width
            height: 32
            label: "REVIEW SCOPE"
            labelPixelSize: 10
            accentColor: Colors.cyan
            available: preview.candidate !== null
            onClicked: preview.reviewedScope = PreviewPolicy.savedReview(preview.draft, preview.selection, preview.selectedId)
        }
        Column {
            visible: preview.reviewedScope !== null
            width: parent.width
            spacing: 5
            Rectangle { width: parent.width; height: 1; color: Colors.cyan }
            GohuText {
                width: parent.width
                text: "REVIEW ONLY // NOT A GRANT"
                color: Colors.orange
                font.pixelSize: 10
                wrapMode: Text.WordWrap
            }
            QuietText {
                width: parent.width
                color: Colors.white
                font.pixelSize: 10
                wrapMode: Text.WordWrap
                textFormat: Text.PlainText
                text: preview.reviewedScope ? "RECIPIENT // " + preview.reviewedScope.recipient
                    + "\nAUDIENCE // " + preview.reviewedScope.audience
                    + "\nPURPOSE // " + preview.reviewedScope.purpose
                    + "\nNOTE // " + preview.reviewedScope.note + " / " + preview.reviewedScope.title
                    + "\nREVISION // " + preview.reviewedScope.revision
                    + "\nOPERATION // " + preview.reviewedScope.operation
                    + "\nFIELDS // " + preview.reviewedScope.fields.join(", ")
                    + "\nDURATION // " + preview.reviewedScope.seconds + " S"
                    + "\nUSES // " + preview.reviewedScope.uses : ""
            }
        }
        ActionButton {
            visible: preview.reviewedScope !== null
            width: parent.width
            height: 32
            label: preview.checkId !== 0 ? "CHECKING SAVED SCOPE..." : "CHECK SAVED SCOPE"
            labelPixelSize: 10
            accentColor: Colors.cyan
            available: preview.releaseIntent !== null && preview.checkId === 0
                && !ApolloHubNotesStore.aiScopeCheckBusy
            onClicked: {
                preview.pendingIntent = JSON.stringify(preview.releaseIntent);
                preview.checkId = ApolloHubNotesStore.requestAiScopeCheck(preview.reviewedScope);
                if (preview.checkId === 0) preview.pendingIntent = "";
                preview.checkStatus = preview.checkId !== 0 ? "CHECKING..."
                    : "SAVED SCOPE NOT CONFIRMED // REVIEW AGAIN";
            }
        }
        QuietText {
            visible: preview.reviewedScope !== null && preview.checkStatus !== ""
            width: parent.width
            text: preview.checkStatus
            color: Colors.white
            quietOpacity: 1
            wrapMode: Text.WordWrap
        }
        ActionButton {
            width: parent.width
            height: 32
            label: "GRANT // UNAVAILABLE"
            labelPixelSize: 10
            accentColor: Colors.orange
            available: false
            interactive: false
        }
        ActionButton {
            width: parent.width
            height: 30
            label: "CLEAR DRAFT"
            labelPixelSize: 10
            accentColor: Colors.cyan
            onClicked: {
                preview.reviewedScope = null;
                preview.selectedId = "";
                preview.draft = PreviewPolicy.blank();
            }
        }
    }
}
