import QtQuick
import QtQuick.Effects
import "../../components"
import QtQuick.Controls

// A disposable candidate interface. Opening never starts a storage operation.
Item {
    id: panel
    component PanelGlowButton: Button {
        id: control
        contentItem: Item {
            implicitWidth: actionLabel.implicitWidth
            implicitHeight: actionLabel.implicitHeight
            Text {
                id: actionLabel
                anchors.fill: parent
                text: control.text
                font: control.font
                color: control.down ? Colors.black : control.hovered ? Colors.orange : Colors.cyan
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
            TextHashGlow {
                safeSource: control.visible && control.enabled ? actionLabel : null
                foregroundColor: actionLabel.color
            }
        }
        background: Rectangle {
            color: control.down ? Colors.magenta : control.hovered ? Colors.yellow : Colors.black
            border.color: Colors.cyan
            opacity: control.enabled ? 1 : 0.45
            implicitWidth: 32
            implicitHeight: 24
            HaloGlow {
                color: parent.border.color
                baseOpacity: 0.5
                glowEnabled: control.enabled && control.visible
            }
        }
    }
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
            Text { id: glowLabel1; layer.enabled: glowLabel1.visible && glowLabel1.width > 0 && glowLabel1.height > 0 && glowLabel1.width <= 1024 && glowLabel1.height <= 512; layer.effect: MultiEffect { shadowEnabled: true; shadowColor: glowLabel1.color === Colors.white ? Colors.cyan : glowLabel1.color; shadowOpacity: 0.84; shadowBlur: 0.5; shadowHorizontalOffset: 0; shadowVerticalOffset: 0 }
width:parent.width;text:"ATTACHMENT ACTIVATION";color:"white";font.pixelSize:14}
            Text { id: glowLabel2; layer.enabled: glowLabel2.visible && glowLabel2.width > 0 && glowLabel2.height > 0 && glowLabel2.width <= 1024 && glowLabel2.height <= 512; layer.effect: MultiEffect { shadowEnabled: true; shadowColor: glowLabel2.color === Colors.white ? Colors.cyan : glowLabel2.color; shadowOpacity: 0.84; shadowBlur: 0.5; shadowHorizontalOffset: 0; shadowVerticalOffset: 0 }
width:parent.width;text:panel.message;textFormat:Text.PlainText;wrapMode:Text.Wrap;color:"#55cfca";font.pixelSize:12}
            Text { id: glowLabel3; layer.enabled: glowLabel3.visible && glowLabel3.width > 0 && glowLabel3.height > 0 && glowLabel3.width <= 1024 && glowLabel3.height <= 512; layer.effect: MultiEffect { shadowEnabled: true; shadowColor: glowLabel3.color === Colors.white ? Colors.cyan : glowLabel3.color; shadowOpacity: 0.84; shadowBlur: 0.5; shadowHorizontalOffset: 0; shadowVerticalOffset: 0 }

                width:parent.width
                visible:panel.inspection!==null
                text:panel.inspection ? panel.inspection.notes+" NOTES // "+panel.inspection.references+" UNIQUE REFERENCES // "+panel.inspection.assets+" IMAGES // "+panel.inspection.assetBytes+" BYTES" : ""
                wrapMode:Text.Wrap;color:"#55cfca"
            }
            Text { id: glowLabel4; layer.enabled: glowLabel4.visible && glowLabel4.width > 0 && glowLabel4.height > 0 && glowLabel4.width <= 1024 && glowLabel4.height <= 512; layer.effect: MultiEffect { shadowEnabled: true; shadowColor: glowLabel4.color === Colors.white ? Colors.cyan : glowLabel4.color; shadowOpacity: 0.84; shadowBlur: 0.5; shadowHorizontalOffset: 0; shadowVerticalOffset: 0 }

                width:parent.width
                visible:panel.backup!==null
                text:panel.backup ? "PRIVATE BACKUP // "+panel.backup.backupBytes+" BYTES\nEnabling strict protection blocks incompatible older writers. Existing notes and images remain unchanged." : ""
                wrapMode:Text.Wrap;color:"#e99a44"
            }
            Flow {
                width:parent.width;spacing:5
                PanelGlowButton {objectName:"inspectActivation";text:"INSPECT";enabled:panel.available;onClicked:panel.start("attachment_preflight")}
                PanelGlowButton {objectName:"backupActivation";text:"BACKUP";enabled:panel.available && panel.phase==="inspected";onClicked:panel.start("attachment_backup")}
                PanelGlowButton {objectName:"confirmActivation";text:"ENABLE";enabled:panel.available && panel.phase==="backed";onClicked:panel.start("attachment_activate")}
                PanelGlowButton {objectName:"backActivation";text:"BACK";enabled:!panel.busy;onClicked:panel.closeRequested()}
            }
        }
    }
}
