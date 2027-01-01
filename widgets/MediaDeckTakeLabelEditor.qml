import QtQuick
import "../components"

FocusScope {
    id: editor
    required property var store
    property string ref: ""
    property string identity: ""
    property bool available: false
    readonly property bool editing: !!lockedRef
    readonly property bool activeEdit: editing && visible && available
        && ref === lockedRef && identity === lockedIdentity
    property string lockedRef: ""
    property string lockedIdentity: ""
    property bool saving: false
    readonly property string message: editing ? store?.status ?? "" : ""
    width: editing ? Math.min(206,parent.width - 8) : 44
    height: editing ? 70 : 18
    visible: available
    z: 12

    function start() {
        if (!available || !store?.ready || !ref || !identity) return;
        lockedRef=ref;
        lockedIdentity=identity;
        entry.text=store.label(lockedRef,lockedIdentity);
        entry.forceActiveFocus();
        entry.selectAll();
    }
    function cancel() { lockedRef=""; lockedIdentity=""; saving=false; entry.text=""; }
    function submit() {
        if (!activeEdit || saving) return;
        saving=true;
        if (!store?.save(lockedRef,lockedIdentity,entry.text)) saving=false;
    }
    onActiveEditChanged: if (!activeEdit && editing) cancel()
    Keys.onEscapePressed: if (editing && !saving) cancel()
    Connections {
        target: editor.store
        function onStatusChanged() {
            if (!editor.saving) return;
            if (editor.store.status === "LABEL SAVED") editor.cancel();
            else if (editor.store.status) editor.saving=false;
        }
    }


    ActionButton {
        objectName: "mediaDeckPx7EditTakeLabel"
        visible: !editor.editing
        anchors.fill: parent
        label: "LABEL"
        labelPixelSize: 8
        contentPadding: 1
        available: editor.store?.ready ?? false
        Accessible.name: "Edit saved take label"
        onTriggered: editor.start()
    }
    Rectangle {
        visible: editor.editing
        anchors.fill: parent
        radius: 4
        color: "#21192b"
        border.color: Colors.magenta
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }
        TextInput {
            id: entry
            objectName: "mediaDeckPx7TakeLabelEntry"
            x: 6; y: 6; width: parent.width-12; height: 20
            clip: true
            color: Colors.white
            selectionColor: "#7a3276"
            font.pixelSize: 11
            maximumLength: 144
            selectByMouse: true
            readOnly: editor.saving
            Accessible.name: "Saved take label, blank to restore default"
            onAccepted: editor.submit()
        }
        ActionButton {
                id: savePresentationAction0
            x: 5; y: 31; width: Math.round(parent.width*.44); height: 22
            label: "SAVE"; labelPixelSize: 8; contentPadding: 1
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
            available: editor.activeEdit && !editor.saving && (editor.store?.ready ?? false)
            onTriggered: editor.submit()
        }
        CancelButton {
            x: parent.width - width - 5; y: 31; width: Math.round(parent.width*.44); height: 22
            label: "CANCEL"; labelPixelSize: 8; contentPadding: 1
            available: !editor.saving
            onTriggered: editor.cancel()
        }
        Text {
            x: 6; y: 55; width: parent.width-12
            text: editor.saving ? "SAVING…" : editor.message
            color: Colors.orange
            font.pixelSize: 7
            elide: Text.ElideRight
        }
    }
}
