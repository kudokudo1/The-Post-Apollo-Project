import QtQuick
import "../components"

Item {
    id: pane
    objectName: "creationStationArchivePane"
    required property var owner
    required property var draft
    property string presetId: draft?.authoringRef?.id ?? (draft?.sourceKind==="user" && !draft.needsAuthoringArchive?draft.document.id:"")
    property string selectedId: ""
    readonly property var saved: owner?.snapshot?.user ?? []
    readonly property bool ready: owner && !owner.busy && !!owner.snapshot
                                 && ["ready","empty"].includes(owner.snapshot.userStatus)
    readonly property bool compatible: !!draft && draft.gestureBefore===null
                                        && draft.customSwatches.length<=128
    readonly property bool authoring: !!draft && draft.needsAuthoringArchive
    readonly property bool validName: /^[a-z][a-z0-9-]{0,63}$/.test(presetId)
                                     && presetId!=="original-post-apollo"
    readonly property bool sameSource: authoring?draft?.authoringRef?.id===presetId
                                         :draft?.sourceKind==="user" && draft.document.id===presetId
    readonly property bool existing: saved.some(entry=>entry.id===presetId)
    readonly property bool maySave: ready && compatible && validName && (!existing || sameSource)
    readonly property string status: owner?.busy?"WORKING..."
        : !compatible?"FINISH EDIT // AUTHORING SWATCH LIMIT 128"
        : owner?.notice?owner.notice
        : !ready?"ARCHIVE UNAVAILABLE"
        : existing&&!sameSource?"ID EXISTS // CHOOSE ANOTHER NAME"
        : sameSource?"SAVE REVISION // "+(authoring?"AUTHORING PRESET":"COLOR PRESET")
        : "SAVE AS // "+(authoring?"AUTHORING PRESET":"COLOR PRESET")
    function requestSave() {
        if (!maySave) return false;
        if (authoring) return owner.save({operation:"save-authoring",id:presetId,draft:draft.authoringDocument(),
            sourceRef:draft.authoringRef,expected:owner.snapshot.archiveReceipt});
        return owner.save({operation:"save",id:presetId,draft:draft.document,
            sourceKind:draft.sourceKind,sourceRef:draft.sourceKind==="user"?draft.sourceReceipt:null,
            extraCount:draft.customSwatches.length,expected:owner.snapshot.archiveReceipt});
    }

    Item {
        id: left
        width: Math.floor(parent.width*.45)
        anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.left: parent.left
        GohuText {
            id: heading
            anchors.top: parent.top; anchors.left: parent.left; anchors.right: refresh.left; anchors.rightMargin: 4
            text: "Archive // "+pane.saved.length
            color: Colors.white; font.pixelSize: 10
        }
        ModeButton {
            id: refresh
            objectName: "creationStationArchiveRefresh"
            anchors.top: parent.top; anchors.right: parent.right
            width: 65; height: 20
            textOnly: true; bordered: false; labelText: "Refresh"; labelFontSize: 10
            enabled: !!pane.owner && !pane.owner.busy
            onTriggered: pane.owner.read()
        }
        ListView {
            id: listing
            objectName: "creationStationArchiveCatalog"
            anchors.top: refresh.bottom; anchors.topMargin: 4
            anchors.left: parent.left; anchors.right: parent.right; anchors.rightMargin: bar.reservedExtent+3
            anchors.bottom: parent.bottom
            clip: true; spacing: 2
            model: pane.saved
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight>height
            delegate: ActionButton {
                required property var modelData
                objectName: "creationStationArchiveEntry_"+modelData.id
                width: listing.width; height: 24
                label: modelData.name+" // R"+modelData.ref.revision+(modelData.kind==="authoring"?" // EDIT":"")
                labelPixelSize: 10; contentPadding: 6; labelHorizontalAlignment: Text.AlignLeft
                accentColor: Colors.blue; selected: pane.selectedId===modelData.id
                acceptedButtons: Qt.LeftButton; keyboardActivationSignal: "leftClicked"
                activeFocusOnTab: visible&&enabled; keyboardSelected: activeFocus
                onLeftClicked: pane.selectedId=modelData.id
                Keys.onReturnPressed: pane.selectedId=modelData.id
                onWheel: wheel=>bar.handleWheel(wheel)
            }
        }
        NeonScrollBar {
            id: bar
            flickable: listing; accountForContentOrigin: true; geometryMode: "viewport"
            anchors.right: parent.right; anchors.top: listing.top; anchors.bottom: listing.bottom
            minimumHandleHeight: 12; handleStyle: "bar"
            railColor: Colors.cyan; handleColor: Colors.magenta
            visible: listing.height>0&&listing.contentHeight>listing.height
        }
    }
    Rectangle {
        id: divider
        x: left.width+6; width: 1
        anchors.top: parent.top; anchors.bottom: parent.bottom
        color: Colors.white
        PrismBorderGlow {
            anchors.centerIn: parent; width: divider.height; height: 1
            rotation: 90; divider: true; compact: true
        }
    }
    Item {
        anchors.left: left.right; anchors.leftMargin: 12; anchors.right: parent.right
        anchors.top: parent.top; anchors.bottom: parent.bottom; clip: true
        GohuText {
            id: title
            anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
            text: "PRESET NAME // LOWERCASE ID"
            color: Colors.white; font.pixelSize: 10
        }
        SaveButton {
            id: saveButton
            objectName: "creationStationArchiveSave"
            anchors.top: title.bottom; anchors.topMargin: 5; anchors.right: parent.right
            width: 46; height: 32
            available: pane.maySave
            enabled: pane.maySave
            activeFocusOnTab: enabled
            onSaveRequested: pane.requestSave()
        }
        SurfaceFrame {
            anchors.left: parent.left; anchors.right: saveButton.left; anchors.rightMargin: 5
            anchors.top: saveButton.top; height: saveButton.height
            fillColor: Colors.black; borderColor: Colors.cyan; borderWidth: 1
            PromptCompactInput {
                objectName: "creationStationArchiveName"
                anchors.fill: parent; anchors.margins: 5
                text: pane.presetId
                onTextEdited: pane.presetId=text
                color: Colors.white; font.pixelSize: 12
                useNativeCaret: true; maximumLength: 64
                verticalAlignment: TextInput.AlignVCenter
                accessibleName: "Preset name"
            }
        }
        GohuText {
            id: notice
            objectName: "creationStationArchiveStatus"
            anchors.top: saveButton.bottom; anchors.topMargin: 4
            anchors.left: parent.left; anchors.right: parent.right
            text: pane.status; color: Colors.cyan; font.pixelSize: 10
            elide: Text.ElideRight
        }
        GohuText {
            anchors.top: notice.bottom; anchors.topMargin: 4
            anchors.left: parent.left; anchors.right: parent.right
            text: pane.authoring?"LOSSLESS AUTHORING // NOT ACTIVE-ELIGIBLE":"PALETTE ONLY // NO THEME ACTIVATION"
            color: Colors.white; font.pixelSize: 9; elide: Text.ElideRight
        }
    }
}
