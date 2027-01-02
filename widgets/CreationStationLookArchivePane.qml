import QtQuick
import "../components"

Item {
    id:pane
    objectName:"creationStationLookArchivePane"
    required property var owner
    required property var draft
    required property var sourceRef
    required property string sourceName
    required property string blockedReason
    property string notice:""
    property bool dirty:false
    property string loadNotice:""
    signal loadRequested(var entry)
    property string presetName:sourceName
    property string selectedId:""
    onSourceNameChanged: presetName=sourceName
    readonly property var saved:owner?.snapshot?.looks ?? []
    readonly property var selectedEntry:saved.find(entry=>entry.id===selectedId)
    readonly property bool ready:!!owner && !owner.busy && !!owner.snapshot &&
        ["ready","empty"].includes(owner.snapshot.userStatus)
    readonly property bool compatible:!!draft && !blockedReason
    function nameKey(value) {return String(value).normalize("NFKC").trim().toLowerCase();}
    readonly property bool validName:presetName.trim().length>0 && presetName.length<=96 &&
        !/[\x00-\x1f\x7f-\x9f\u2028\u2029]/.test(presetName)
    readonly property bool sameSource:!!sourceRef && presetName===sourceName
    readonly property bool collision:saved.some(entry=>
        nameKey(entry.name)===nameKey(presetName) && !(sameSource&&entry.kind==="look"&&entry.id===sourceRef.id))
    readonly property bool maySave:ready&&compatible&&validName&&!collision
    function choose(entry){
        if(!entry||!ready)return false;
        selectedId=entry.id;
        if(dirty||presetName!==sourceName){loadNotice="UNSAVED DRAFT // LOAD REFUSED";return false;}
        // Native ListView delegate modelData is a model wrapper; resolve
        // the exact catalog row (same authority as the prior Load button).
        const verified=saved.find(candidate=>candidate.id===selectedId);
        if(!verified)return false;
        if(sourceRef?.sha256===verified.ref.sha256)return true;
        loadNotice="";loadRequested(verified);return true;
    }
    function requestSave() {
        if(!maySave)return false;
        return owner.save({operation:"save-look",displayName:presetName,draft:draft,
            sourceRef:sourceRef,expected:owner.snapshot.archiveReceipt});
    }
    Item {
        id:left
        width:Math.floor(parent.width*.45);height:parent.height
        GohuText {
            id:heading;anchors.top:parent.top;anchors.left:parent.left
            text:"LOOK ARCHIVE // "+pane.saved.length;font.pixelSize:10;color:Colors.white
        }
        ModeButton {
            id:refresh;anchors.top:parent.top;anchors.right:parent.right
            width:65;height:21;textOnly:true;resetArtwork: true; repeatLifecycle: pane.owner?.readLifecycle ?? null; labelText:"Refresh";labelFontSize:10
            enabled:!!pane.owner&&!pane.owner.busy
            onTriggered:pane.owner.read()
        }
        ListView {
            id:list;anchors.top:refresh.bottom;anchors.bottom:parent.bottom
            anchors.left:parent.left;anchors.right:parent.right;anchors.rightMargin:6
            model:pane.saved;clip:true;spacing:3
            boundsBehavior:Flickable.StopAtBounds
            delegate:ActionButton {
                required property var modelData
                objectName:"creationStationLookArchiveEntry_"+modelData.id
                width:list.width;height:27
                label:modelData.name+" // R"+modelData.ref.revision
                labelTextFormatter:value=>String(value).replace(/&/g,"&amp;").replace(/</g,"&lt;").replace(/>/g,"&gt;")
                labelPixelSize:10;accentColor:Colors.blue
                selected:pane.selectedId===modelData.id
                acceptedButtons:Qt.LeftButton
                keyboardActivationSignal:"leftClicked"
                activeFocusOnTab:visible&&enabled
                onLeftClicked:pane.choose(modelData)
                Keys.onReturnPressed:pane.choose(modelData)
                Keys.onSpacePressed:pane.choose(modelData)
            }
        }
    }
    Item {
        anchors.left:left.right;anchors.leftMargin:8;anchors.right:parent.right
        anchors.top:parent.top;anchors.bottom:parent.bottom
        GohuText {
            id:title;anchors.top:parent.top;anchors.left:parent.left
            text:"WIDGET LOOK NAME";font.pixelSize:10;color:Colors.white
        }
        SaveButton {
            id:save;objectName:"creationStationLookArchiveSave"
            saved:verifiedArchive(pane.owner,pane.sourceRef,pane.saved,pane.ready&&pane.compatible&&pane.sameSource&&!pane.dirty)
            anchors.top:title.bottom;anchors.topMargin:4;anchors.right:parent.right
            width:46;height:32
            available:pane.maySave;enabled:pane.maySave
            activeFocusOnTab:enabled
            onSaveRequested:pane.requestSave()
        }
        SurfaceFrame {
            anchors.top:save.top;anchors.left:parent.left;anchors.right:save.left
            anchors.rightMargin:5;height:save.height
            fillColor:Colors.black;borderColor:Colors.cyan;borderWidth:1
            PromptCompactInput {
                objectName:"creationStationLookArchiveName"
                anchors.fill:parent;anchors.margins:5
                text:pane.presetName;onTextEdited:pane.presetName=text
                color:Colors.white;font.pixelSize:12;useNativeCaret:false
                maximumLength:96;verticalAlignment:TextInput.AlignVCenter;accessibleName:"Widget look name"
            }
        }
        ActionButton {
            id:load;objectName:"creationStationLookArchiveLoad"
            anchors.top:save.bottom;anchors.topMargin:5;anchors.left:parent.left;anchors.right:parent.right
            height:27;label:pane.dirty||pane.presetName!==pane.sourceName?"Discard & Load Look":"Load Selected Look";accentColor:Colors.cyan
            enabled:pane.ready&&!!pane.selectedEntry
            acceptedButtons:Qt.LeftButton;keyboardActivationSignal:"leftClicked"
            activeFocusOnTab:visible&&enabled
            onLeftClicked:{pane.loadNotice="";pane.loadRequested(pane.selectedEntry)}
            Keys.onReturnPressed:if(enabled){pane.loadNotice="";pane.loadRequested(pane.selectedEntry)}
        }
        GohuText {
            objectName:"creationStationLookArchiveStatus"
            anchors.top:load.bottom;anchors.topMargin:4;anchors.left:parent.left;anchors.right:parent.right
            color:Colors.cyan;font.pixelSize:10;wrapMode:Text.Wrap
            text:pane.loadNotice|| (pane.owner?.busy?"WORKING...":!pane.ready?"ARCHIVE UNAVAILABLE // "+(pane.owner?.snapshot?.archiveReason??"READ NOT READY"):
                pane.blockedReason?pane.blockedReason:pane.collision?"NAME EXISTS":
                (pane.sameSource?"SAVE LOOK REVISION":pane.owner?.snapshot?.archiveReason==="BOOTSTRAP_PENDING"?"RESUME FIRST LOOK SAVE":"SAVE LOOK AS")+" // "+(pane.owner?.notice||pane.notice))
        }
    }
}
