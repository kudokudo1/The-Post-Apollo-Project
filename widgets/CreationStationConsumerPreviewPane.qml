import QtQuick
import "../components"

// A single review/export surface for exact saved Loadout consumer recipes.
// No profile paths, write/activation, launcher, or separate editor owner.
Item {
    id:pane
    objectName:"creationStationConsumerPreviewPane"
    required property var owner
    required property var sourceRef
    readonly property var targets:owner?.snapshot?.consumerTargets??[]
    property string targetFamily:""
    function reconcileTargets() {
        if(!targets.some(t=>t.id===targetFamily))
            targetFamily=targets.length?targets[0].id:"";
    }
    onTargetsChanged:reconcileTargets()
    property var receipt:null
    property var pending:null
    property var observedRef:null
    property int artifactIndex:0
    property string notice:"SELECT TARGET // REVIEW PALETTE RECIPE"
    readonly property bool available:!!sourceRef&&!!owner&&!owner.busy
        &&!!targetFamily&&typeof owner.previewConsumer==="function"
    readonly property bool receiptCurrent:!!receipt&&sameRef(receipt.sourceRef,sourceRef)
        &&receipt.targetFamily===targetFamily&&receipt.reviewRequired===true
        &&receipt.canApply===false&&receipt.activeEligible===false
    readonly property var artifact:receiptCurrent?receipt.artifacts[artifactIndex]??null:null
    function sameRef(a,b) {
        return !!a&&!!b&&a.domain===b.domain&&a.id===b.id
            &&a.version===b.version&&a.revision===b.revision&&a.sha256===b.sha256;
    }
    function clear() {
        receipt=null;pending=null;artifactIndex=0;
        notice="SELECT TARGET // REVIEW PALETTE RECIPE";
    }
    function request() {
        if(!available)return false;
        clear();
        pending={ref:JSON.parse(JSON.stringify(sourceRef)),targetFamily:targetFamily};
        if(!owner.previewConsumer(pending.ref,pending.targetFamily)) {pending=null;return false;}
        notice="READING EXACT SAVED LOADOUT";
        return true;
    }
    function copyText(value) {
        if(!receiptCurrent||typeof value!=="string"||!value.length)return false;
        exportClipboard.text=value;
        exportClipboard.selectAll();
        exportClipboard.copy();
        exportClipboard.deselect();
        exportClipboard.text="";
        notice="COPIED // REVIEW ONLY // NOT APPLIED";
        return true;
    }
    function sourceChanged() {
        // Snapshot notifications may rematerialize an equal JS reference
        // during busy/result changes. Revoke only on identity/revision/hash
        // change, not object allocation.
        if(!sameRef(observedRef,sourceRef)) {
            clear();
            observedRef=sourceRef?JSON.parse(JSON.stringify(sourceRef)):null;
        }
    }
    onSourceRefChanged:sourceChanged()
    Component.onCompleted:{sourceChanged();reconcileTargets()}
    onTargetFamilyChanged:clear()
    onVisibleChanged:if(!visible)clear()
    Connections {
        target:pane.owner;ignoreUnknownSignals:true
        function onConsumerPreviewed(result,submitted) {
            try {
                result=JSON.parse(JSON.stringify(result));
                submitted=JSON.parse(JSON.stringify(submitted));
            } catch(error) { return; }
            if(!pane.visible||!pane.pending||!pane.sameRef(pane.pending.ref,pane.sourceRef)
                    ||!pane.sameRef(submitted?.ref,pane.sourceRef)||!pane.sameRef(result?.sourceRef,pane.sourceRef)
                    ||submitted?.targetFamily!==pane.targetFamily||result?.targetFamily!==pane.targetFamily
                    ||pane.pending.targetFamily!==pane.targetFamily||result?.kind!=="hologram-consumer-preview"
                    ||result?.reviewRequired!==true||result?.canApply!==false||result?.activeEligible!==false
                    ||!Array.isArray(result?.artifacts)||!result.artifacts.length) return;
            pane.receipt=result;pane.artifactIndex=0;pane.pending=null;
            pane.notice="VERIFIED RECIPE // COPY FOR OWNER REVIEW";
        }
    }
    // Inert clipboard bridge, exact bytes are sent only by an explicit button.
    TextEdit {id:exportClipboard;visible:false;readOnly:true;textFormat:TextEdit.PlainText}
    Column {
        id:controls;width:pane.width;spacing:4
        GohuText {
            width:parent.width;text:"CONSUMER PALETTE // SAVED LOADOUT ONLY"
            color:Colors.cyan;font.pixelSize:10;wrapMode:Text.WordWrap;textFormat:Text.PlainText
        }
        Grid {
            id:grid;width:parent.width;spacing:3;columns:Math.max(1,Math.min(3,Math.floor(width/108)))
            Repeater {
                model:pane.targets
                delegate:ModeButton {
                    required property var modelData
                    objectName:"creationStationConsumerTarget_"+modelData.id
                    width:Math.max(1,(grid.width-(grid.columns-1)*grid.spacing)/grid.columns);height:25
                    textOnly:true;labelText:modelData.label;labelFontSize:9
                    selected:pane.targetFamily===modelData.id
                    onTriggered:pane.targetFamily=modelData.id
                }
            }
        }
        Row {
            width:parent.width;height:28;spacing:3
            ModeButton {
                objectName:"creationStationConsumerPreview"
                width:Math.max(1,(parent.width-2*parent.spacing)/3);height:parent.height
                textOnly:true;labelText:"Preview";labelFontSize:10;enabled:pane.available
                onTriggered:pane.request()
            }
            ModeButton {
                objectName:"creationStationConsumerCopyArtifact"
                width:Math.max(1,(parent.width-2*parent.spacing)/3);height:parent.height
                textOnly:true;labelText:"Copy Artifact";labelFontSize:9;enabled:!!pane.artifact
                onTriggered:pane.copyText(pane.artifact.text)
            }
            ModeButton {
                objectName:"creationStationConsumerCopyReceipt"
                width:Math.max(1,(parent.width-2*parent.spacing)/3);height:parent.height
                textOnly:true;labelText:"Copy Receipt";labelFontSize:9;enabled:pane.receiptCurrent
                onTriggered:pane.copyText(JSON.stringify(pane.receipt))
            }
        }
        GohuText {
            objectName:"creationStationConsumerStatus"
            width:parent.width;text:pane.owner?.busy?"READING EXACT RECEIPT":pane.owner?.notice||pane.notice
            color:Colors.orange;font.pixelSize:10;wrapMode:Text.WordWrap;textFormat:Text.PlainText
        }
        ModeButton {
            objectName:"creationStationConsumerArtifact"
            width:parent.width;height:visible?25:0;visible:!!pane.artifact
            textOnly:true;labelText:pane.artifact?pane.artifact.filename+" // "+(pane.artifactIndex+1)+"/"+pane.receipt.artifacts.length:""
            labelFontSize:9;enabled:(pane.receipt?.artifacts?.length??0)>1
            onTriggered:pane.artifactIndex=(pane.artifactIndex+1)%pane.receipt.artifacts.length
        }
    }
    NeonScrollPaneV2 {
        id:review
        anchors.top:controls.bottom;anchors.topMargin:4;anchors.bottom:parent.bottom
        anchors.left:parent.left;anchors.right:parent.right
        contentExtent:body.implicitHeight;contentGutter:18
        Column {
            id:body;width:Math.max(0,review.width-review.contentGutter);spacing:6
            GohuText {
                objectName:"creationStationConsumerReceipt"
                width:parent.width;color:Colors.white;font.pixelSize:10;wrapMode:Text.Wrap;textFormat:Text.PlainText
                text:{
                    if(!pane.receiptCurrent)return "Preview derives only supported semantic colors from the exact saved revision. Review role mappings and omissions before copying. No target is opened or applied.";
                    const r=pane.receipt;
                    return "SOURCE // "+r.sourceRef.id+" R"+r.sourceRef.revision+"\n"+r.sourceRef.sha256
                        +"\nTARGET // "+r.targetFamily+" // "+r.coverage+"\nNO APPLY AUTHORITY"
                        +"\n\nROLE MAPPINGS\n"+r.semanticMappings.map(m=>m.property+" ← "+m.role+" "+m.value).join("\n")
                        +"\n\nOMISSIONS\n"+r.omissions.join("\n")
                        +"\n\nPINNED SOURCES\n"+r.baseSources.map(s=>s.repository+" / "+s.revision+" / "+s.path+" / "+(s.blobSha??s.sha256)).join("\n");
                }
            }
            GohuText {
                objectName:"creationStationConsumerArtifactText"
                width:parent.width;visible:!!pane.artifact;color:Colors.cyan;font.pixelSize:10;wrapMode:Text.WrapAnywhere;textFormat:Text.PlainText
                text:pane.artifact?"ARTIFACT // "+pane.artifact.filename+"\nSHA-256 // "+pane.artifact.sha256+"\n\n"+pane.artifact.text:""
            }
        }
    }
}
