import QtQuick
import QtQuick.Controls

// Explicit two-action recovery; never retry a submitted operation.
Item {
    id: panel
    property var store: null
    property bool contextActive: false
    property var review: null
    property bool requestInvalidated: false
    property string phase: "idle"
    property string message: "Inspect interrupted attachment files. Published images are retained."
    readonly property bool busy: phase==="inspecting" || phase==="recovering"
    signal closeRequested()
    function invalidate() {
        review=null;
        if (busy) requestInvalidated=true;
        else phase="idle";
    }
    onContextActiveChanged: if(!contextActive) invalidate()
    onStoreChanged: {review=null;phase="idle";requestInvalidated=true;}
    function inspect() {
        if (!contextActive || busy || !store || !store.attachmentRecoveryReady) return;
        requestInvalidated=false;review=null;phase="inspecting";message="INSPECTING // NOT CONFIRMED";
        if (!store.requestRecoveryInspection()) {phase="idle";message="INSPECTION NOT STARTED";}
    }
    function recover() {
        if (!contextActive || phase!=="review" || !store || !review || review.sourceHash!==store.sourceHash || review.stages<1) return;
        const confirmed=review;
        requestInvalidated=false;review=null;phase="recovering";message="RECOVERING // NOT CONFIRMED";
        if (!store.requestReviewedRecovery(confirmed)) {phase="idle";message="RECOVERY NOT STARTED // INSPECT AGAIN";}
    }
    Connections {
        target: panel.store
        ignoreUnknownSignals: true
        function onAttachmentRecoveryResult(operation,receipt,error) {
            const inspecting=panel.phase==="inspecting" && operation==="attachment_inspect";
            const recovering=panel.phase==="recovering" && operation==="attachment_recover";
            if (!inspecting && !recovering) return;
            panel.phase="idle";panel.review=null;
            if (!panel.contextActive || panel.requestInvalidated) {panel.message="CONTEXT CLOSED // INSPECT AGAIN";return;}
            if (error || !receipt) {panel.message=(error||"RESULT NOT CONFIRMED")+" // INSPECT AGAIN";return;}
            if (inspecting && receipt.sourceHash===panel.store.sourceHash) {
                panel.review=receipt;
                panel.phase=receipt.stages>0?"review":"idle";
                panel.message=receipt.stages>0?receipt.stages+" INTERRUPTED FILE(S) // REVIEW BEFORE RECOVERY":"NO INTERRUPTED FILES";
            } else if (recovering) {
                panel.message=receipt.removedStages+" TEMPORARY FILE(S) REMOVED // CONFIRMED";
            } else panel.message="REVIEW OUTDATED // INSPECT AGAIN";
        }
        function onSourceHashChanged() {panel.invalidate();}
    }
    Column {
        anchors.fill: parent
        anchors.margins: 8
        spacing: 8
        Text {
            width: parent.width
            text: "ATTACHMENT RECOVERY"
            color: "white"
            font.pixelSize: 14
        }
        Text {
            width: parent.width
            text: panel.message
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            color: "#55cfca"
            font.pixelSize: 12
        }
        Text {
            width: parent.width
            visible: panel.phase==="review"
            text: "Only the reviewed interrupted temporary files will be removed. Published images and saved notes are retained."
            wrapMode: Text.Wrap
            color: "#e99a44"
        }
        Flow {
            width: parent.width
            spacing: 5
            Button {objectName:"inspectRecovery";text:"INSPECT";enabled:panel.contextActive && !panel.busy && panel.store && !panel.store.attachmentBusy;onClicked:panel.inspect()}
            Button {objectName:"confirmRecovery";text:"RECOVER";enabled:panel.contextActive && panel.phase==="review" && panel.review!==null && panel.store && !panel.store.attachmentBusy;onClicked:panel.recover()}
            Button {objectName:"backRecovery";text:"BACK";enabled:!panel.busy;onClicked:panel.closeRequested()}
        }
    }
}
