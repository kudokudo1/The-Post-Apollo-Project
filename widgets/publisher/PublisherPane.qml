import QtQuick
import QtQuick.Controls
import Quickshell
import qs.services.publisher
import "../../components"

// P1 local-only Publisher. No network, identity grant, upload or scheduler.
// This lives in SocialW's existing content bay and creates no window.
Rectangle {
    id: publisher
    color: Colors.black
    border.width: 1
    border.color: Colors.cyan
    clip: true

    property string activeSection: "compose"
    property string selectedDraftId: ""
    readonly property int linkedMediaCount: PublisherMediaStore.snapshot.links.filter(function(link) {
        return link.draftId === publisher.selectedDraftId;
    }).length
    property string feedback: "LOCAL DRAFTS ONLY // NO PUBLICATION"
    readonly property var storeSnapshot: PublisherDraftStore.snapshot
    readonly property var sections: [
        {id:"compose", label:"COMPOSE"},
        {id:"library", label:"LIBRARY"},
        {id:"media", label:"MEDIA"},
        {id:"templates", label:"TEMPLATES"},
        {id:"calendar", label:"CALENDAR"},
        {id:"queue", label:"QUEUE"},
        {id:"access", label:"ACCESS"},
        {id:"history", label:"HISTORY"}
    ]

    function newDraft() {
        selectedDraftId = "";
        draftTitle.text = "";
        draftBody.text = "";
        activeSection = "compose";
        feedback = "NEW LOCAL DRAFT // NOT YET SAVED";
    }
    function openDraft(item) {
        if (!item || typeof item.id !== "string") return;
        selectedDraftId = item.id;
        draftTitle.text = item.title;
        draftBody.text = item.body;
        activeSection = "compose";
        feedback = "EDIT LOCAL " + item.id + " // SAVE TO CONFIRM";
    }
    function composerHasUnsavedChanges() {
        if (selectedDraftId === "")
            return draftTitle.text.trim() !== "" || draftBody.text !== "";
        for (var i = 0; i < storeSnapshot.drafts.length; i++) {
            var saved = storeSnapshot.drafts[i];
            if (saved.id === selectedDraftId)
                return draftTitle.text.trim() !== saved.title
                    || draftBody.text !== saved.body;
        }
        return true;
    }
    function saveEditor() {
        if (PublisherDraftStore.saveDraft(selectedDraftId,
                                         draftTitle.text, draftBody.text))
            feedback = "SAVE REQUESTED // WAIT FOR LOCAL CONFIRMATION";
        else
            feedback = "SAVE REFUSED // " + PublisherDraftStore.actionError;
    }

    Connections {
        target: PublisherDraftStore
        function onSavedSuccessfully(draftId) {
            // A FileView onSaved event, NOT an external publication receipt.
            publisher.selectedDraftId = String(draftId);
            publisher.feedback = "LOCAL SAVE ACKNOWLEDGED // " + draftId;
        }
        function onStorageStateChanged() {
            if (PublisherDraftStore.storageState === "error"
                    || PublisherDraftStore.storageState === "unsupported")
                publisher.feedback = "LOCAL STORAGE BLOCKED // "
                    + PublisherDraftStore.errorCode;
        }
    }

    Column {
        id: body
        anchors.fill: parent
        anchors.margins: 12
        spacing: 9

        Text {
            width: parent.width
            height: 25
            text: "SOCIAL // PUBLISHER"
            color: Colors.white
            font.pixelSize: 17
            font.bold: true
            verticalAlignment: Text.AlignVCenter
        }
        Row {
            id: sectionRail
            width: parent.width
            height: 38
            spacing: 5
            Repeater {
                model: publisher.sections
                ActionButton {
                    required property var modelData
                    width: (sectionRail.width - (publisher.sections.length - 1)
                           * sectionRail.spacing) / publisher.sections.length
                    height: 36
                    label: modelData.label
                    labelPixelSize: 11
                    accentColor: Colors.cyan
                    selected: publisher.activeSection === modelData.id
                    onTriggered: publisher.activeSection = modelData.id
                }
            }
        }
        Rectangle {
            id: workspace
            width: parent.width
            height: Math.max(50, parent.height - 126)
            color: Colors.black
            border.width: 1
            border.color: Colors.cyan

            Item {
                id: compose
                anchors.fill: parent
                anchors.margins: 10
                visible: publisher.activeSection === "compose"

                Column {
                    anchors.fill: parent
                    spacing: 8
                    Text {
                        width: parent.width
                        height: 20
                        color: Colors.cyan
                        text: publisher.selectedDraftId !== ""
                              ? "EDIT // " + publisher.selectedDraftId
                              : "NEW TEXT DRAFT"
                        font.pixelSize: 12
                    }
                    TextField {
                        id: draftTitle
                        width: parent.width
                        height: 36
                        placeholderText: "TITLE (REQUIRED)"
                        placeholderTextColor: Colors.cyan
                        color: Colors.white
                        selectByMouse: true
                        background: Rectangle {
                            color: Colors.black
                            border.width: 1
                            border.color: draftTitle.activeFocus
                                          ? Colors.magenta : Colors.cyan
                        }
                    }
                    ScrollView {
                        id: draftScroll
                        width: parent.width
                        height: Math.max(80, compose.height - 20 - 36 - 80)
                        clip: true
                        TextArea {
                            id: draftBody
                            placeholderText: "WRITE YOUR POST HERE. NO PLATFORM IS CONNECTED."
                            placeholderTextColor: Colors.cyan
                            wrapMode: TextEdit.Wrap
                            color: Colors.white
                            selectByMouse: true
                            background: Rectangle {
                                color: Colors.black
                                border.width: 1
                                border.color: draftBody.activeFocus
                                              ? Colors.magenta : Colors.cyan
                            }
                        }
                    }
                    Row {
                        width: parent.width
                        height: 36
                        spacing: 8
                        ActionButton {
                            width: (parent.width - 2 * parent.spacing) / 3
                            height: 36
                            label: "NEW"
                            accentColor: Colors.cyan
                            onTriggered: publisher.newDraft()
                        }
                        ActionButton {
                            width: (parent.width - 2 * parent.spacing) / 3
                            height: 36
                            label: "MEDIA // " + publisher.linkedMediaCount
                            accentColor: Colors.cyan
                            onTriggered: publisher.activeSection = "media"
                        }
                        ActionButton {
                            width: (parent.width - 2 * parent.spacing) / 3
                            height: 36
                            label: PublisherDraftStore.storageState === "saving"
                                   ? "SAVING" : "SAVE DRAFT"
                            accentColor: Colors.magenta
                            available: publisher.storeSnapshot.writable
                            onTriggered: publisher.saveEditor()
                        }
                    }
                }
            }

            Item {
                id: library
                anchors.fill: parent
                anchors.margins: 10
                visible: publisher.activeSection === "library"
                Column {
                    anchors.fill: parent
                    spacing: 7
                    Text {
                        width: parent.width
                        height: 22
                        text: "LOCAL DRAFTS // "
                              + publisher.storeSnapshot.drafts.length
                        color: Colors.cyan
                        font.pixelSize: 12
                    }
                    Item {
                        width: parent.width
                        height: Math.max(1, parent.height - 70)
                        Flickable {
                            id: draftList
                            objectName: "publisherScrollPane-draftList"
                            anchors.fill: parent
                            clip: true
                            contentWidth: width
                            contentHeight: draftColumn.height
                            boundsBehavior: Flickable.StopAtBounds
                            Column {
                                id: draftColumn
                                width: Math.max(0, draftList.width - draftListRail.reservedExtent)
                                spacing: 6
                                Repeater {
                                    model: publisher.storeSnapshot.drafts
                                    ActionButton {
                                        required property var modelData
                                        width: draftColumn.width
                                        height: 40
                                        label: modelData.id + " // " + modelData.title
                                        labelPixelSize: 12
                                        accentColor: Colors.cyan
                                        onTriggered: publisher.openDraft(modelData)
                                    }
                                }
                            }
                        }
                        NeonScrollBar {
                            id: draftListRail
                            objectName: "publisherRailPane-draftList"
                            flickable: draftList
                            geometryMode: "viewport"
                            visible: draftList.visible && scrollable
                        }
                    }
                    ActionButton {
                        width: parent.width
                        height: 34
                        objectName: "publisherDraftRefresh"
                    repeatArtwork: true; repeatLifecycle: PublisherDraftStore.reloadLifecycle; label: "RELOAD LOCAL FILE"
                        accentColor: Colors.cyan
                        available: PublisherDraftStore.canReload
                        onTriggered: {
                            if (!PublisherDraftStore.reloadFromDisk())
                                publisher.feedback = "RELOAD REFUSED // SAVE IN PROGRESS";
                            else
                                publisher.feedback = "RELOADING LOCAL DRAFTS";
                        }
                    }
                }
            }

            PublisherMediaLibraryPane {
                id: publisherMediaPane
                anchors.fill: parent
                anchors.margins: 10
                activeDraftId: publisher.selectedDraftId
                visible: publisher.activeSection === "media"
            }

            PublisherTemplatePane {
                id: publisherTemplatePane
                anchors.fill: parent
                anchors.margins: 10
                visible: publisher.activeSection === "templates"
                onGenerated: function(title, body) {
                    // Do not destroy an unsaved Compose edit when applying a
                    // preview. Explicitly save or clear it first.
                    if (publisher.composerHasUnsavedChanges()) {
                        publisherTemplatePane.feedback =
                            "COMPOSE HAS UNSAVED CHANGES // SAVE OR CLEAR IT FIRST";
                        return;
                    }
                    publisher.newDraft();
                    draftTitle.text = title;
                    draftBody.text = body;
                    publisher.feedback = "TEMPLATE APPLIED // REVIEW FACTS & SAVE";
                }
            }

            PublisherQueuePane {
                id: publisherQueuePane
                anchors.fill: parent
                anchors.margins: 10
                activeDraftId: publisher.selectedDraftId
                calendarMode: publisher.activeSection === "calendar"
                visible: publisher.activeSection === "calendar"
                         || publisher.activeSection === "queue"
            }

            PublisherAccessPane {
                id: publisherAccessPane
                anchors.fill: parent
                anchors.margins: 10
                visible: publisher.activeSection === "access"
            }

            PublisherHistoryPane {
                id: publisherHistoryPane
                anchors.fill: parent
                anchors.margins: 10
                visible: publisher.activeSection === "history"
            }
        }
        Text {
            width: parent.width
            height: 22
            verticalAlignment: Text.AlignVCenter
            color: publisher.storeSnapshot.state === "error"
                   || publisher.storeSnapshot.state === "unsupported"
                   ? Colors.orange : Colors.cyan
            font.pixelSize: 10
            elide: Text.ElideRight
            text: publisher.feedback + " // " + publisher.storeSnapshot.state.toUpperCase()
        }
    }
}
