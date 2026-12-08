import QtQuick
import QtQuick.Controls

// A disposable candidate interface. Opening never starts a storage operation.
Item {
    id: panel
    property var store: null
    property bool contextActive: false
    property string phase: "idle"
    property string pending: ""
    property bool invalidated: false
    property var inspection: null
    property var backup: null
    property string message: "Inspect existing notes before preparing a backup."
    readonly property bool busy: pending !== ""
    readonly property bool available: contextActive && store !== null && store.attachmentActivationReady === true && !store.attachmentBusy && !busy
    signal closeRequested()
    function invalidate() {
        inspection=null;backup=null;phase="idle";
        invalidated=busy;
        message="REVIEW CLEARED // INSPECT AGAIN";
    }
    onContextActiveChanged: if (!contextActive) invalidate()
    onStoreChanged: {pending="";invalidate();}
    function start(op) {
        if (!available) return;
        if (op==="attachment_backup" && (phase!=="inspected" || !inspection || inspection.sourceHash!==store.sourceHash)) return;
        if (op==="attachment_activate" && (phase!=="backed" || !backup || backup.sourceHash!==store.sourceHash)) return;
        if (op==="attachment_preflight") {inspection=null;backup=null;}
        pending=op;invalidated=false;
        message="WORKING // NOT CONFIRMED";
        let accepted=false;
        if (op==="attachment_preflight") accepted=store.requestActivationInspection();
        else if (op==="attachment_backup") accepted=store.requestActivationBackup(inspection);
        else if (op==="attachment_activate") accepted=store.requestReviewedActivation(backup);
        if (!accepted) {pending="";invalidate();message="REQUEST NOT STARTED // INSPECT AGAIN";}
    }
    Connections {
        target: panel.store
        ignoreUnknownSignals: true
        function onSourceHashChanged() {panel.invalidate();}
        function onAttachmentActivationResult(operation,receipt,error) {
            if (panel.pending!==operation) return;
            panel.pending="";
            if (!panel.contextActive || panel.invalidated) {panel.invalidate();return;}
            if (error || !receipt || receipt.sourceHash!==panel.store.sourceHash) {
                panel.invalidate();
                panel.message=(error||"RESULT NOT CONFIRMED")+" // INSPECT AGAIN";
                return;
            }
            if (operation==="attachment_preflight") {
                panel.inspection=receipt;
                panel.phase=receipt.attachmentPolicy==="legacy"?"inspected":"strict";
                panel.message=receipt.attachmentPolicy==="strict"?"STRICT POLICY ALREADY ACTIVE":"COMPATIBILITY CONFIRMED // REVIEW BEFORE BACKUP";
            } else if (operation==="attachment_backup" && panel.phase==="inspected" && panel.inspection) {
                panel.backup=receipt;panel.phase="backed";
                panel.message="BACKUP CONFIRMED // REVIEW BEFORE ENABLE";
            } else if (operation==="attachment_activate" && panel.phase==="backed" && panel.backup &&
                    receipt.attachmentPolicy==="strict" && receipt.backupHash===panel.backup.backupHash) {
                panel.phase="strict";panel.backup=null;panel.inspection=null;
                panel.message="STRICT POLICY CONFIRMED // RELOAD REQUIRED";
            } else {panel.invalidate();panel.message="RESULT NOT CONFIRMED // INSPECT AGAIN";}
        }
    }
    Flickable {
        anchors.fill: parent
        anchors.margins: 8
        contentWidth: width
        contentHeight: content.implicitHeight
        clip: true
        Column {
            id: content
            width: parent.width
            spacing: 8
            Text {width:parent.width;text:"ATTACHMENT ACTIVATION";color:"white";font.pixelSize:14}
            Text {width:parent.width;text:panel.message;textFormat:Text.PlainText;wrapMode:Text.Wrap;color:"#55cfca";font.pixelSize:12}
            Text {
                width:parent.width
                visible:panel.inspection!==null
                text:panel.inspection ? panel.inspection.notes+" NOTES // "+panel.inspection.references+" UNIQUE REFERENCES // "+panel.inspection.assets+" IMAGES // "+panel.inspection.assetBytes+" BYTES" : ""
                wrapMode:Text.Wrap;color:"#55cfca"
            }
            Text {
                width:parent.width
                visible:panel.backup!==null
                text:panel.backup ? "PRIVATE BACKUP // "+panel.backup.backupBytes+" BYTES\nEnabling strict protection blocks incompatible older writers. Existing notes and images remain unchanged." : ""
                wrapMode:Text.Wrap;color:"#e99a44"
            }
            Flow {
                width:parent.width;spacing:5
                Button {objectName:"inspectActivation";text:"INSPECT";enabled:panel.available;onClicked:panel.start("attachment_preflight")}
                Button {objectName:"backupActivation";text:"BACKUP";enabled:panel.available && panel.phase==="inspected";onClicked:panel.start("attachment_backup")}
                Button {objectName:"confirmActivation";text:"ENABLE";enabled:panel.available && panel.phase==="backed";onClicked:panel.start("attachment_activate")}
                Button {objectName:"backActivation";text:"BACK";enabled:!panel.busy;onClicked:panel.closeRequested()}
            }
        }
    }
}
