import QtQuick
import "../../components"
import "../../services/connections/AiPermissionPreviewPolicy.js" as PreviewPolicy

// III.5b: local, synthetic form; no signals or commands to a broker or owner.
Column {
    id: preview
    spacing: 7
    property bool expanded: false
    property var draft: PreviewPolicy.blank()
    property var reviewedScope: null
    readonly property var candidate: PreviewPolicy.review(draft)

    function resetPreview() {
        reviewedScope = null;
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
            text: "SIMULATED // NO REAL ACCESS"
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
        ActionButton {
            width: parent.width
            height: 32
            label: "SYNTHETIC LANTERN // R1"
            labelPixelSize: 10
            accentColor: Colors.cyan
            selected: preview.draft.noteSelected
            onClicked: preview.draft = PreviewPolicy.selectNote(preview.draft)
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
            onClicked: preview.reviewedScope = PreviewPolicy.review(preview.draft)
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
                preview.draft = PreviewPolicy.blank();
            }
        }
    }
}
