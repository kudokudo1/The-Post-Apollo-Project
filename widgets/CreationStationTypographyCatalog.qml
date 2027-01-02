import QtQuick
import "../components"

Item {
    id:pane
    objectName:"creationStationTypographyCatalog"
    required property var owner
    required property var session
    property string title:session.sourceName
    property string selectedId:session.sourceRef?.id??""
    readonly property var saved:owner?.snapshot?.assets?.[session.domain]??[]
    readonly property var selectedEntry:saved.find(e=>e.id===selectedId)??saved[0]??null
    readonly property bool ready:!!owner&&!owner.busy&&!!owner.snapshot&&["ready","empty"].includes(owner.snapshot.userStatus)
    readonly property bool validName:title.trim().length>0&&title.length<=96&&!/[\x00-\x1f\x7f-\x9f\u2028\u2029]/.test(title)
    readonly property bool revise:!!session.sourceRef&&title===session.sourceName
    function key(v){return String(v).normalize("NFKC").trim().toLowerCase();}
    readonly property bool collision:saved.some(e=>key(e.name)===key(title)&&!(revise&&e.id===session.sourceRef.id))
    readonly property bool maySave:ready&&!session.bound&&!!session.document&&validName&&!collision&&!session.pending
    Connections {
        target:pane.session
        function onSourceNameChanged(){pane.title=pane.session.sourceName;}
        function onSourceRefChanged(){if(pane.session.sourceRef)pane.selectedId=pane.session.sourceRef.id;}
    }
    function choose(entry){
        if(!entry||!ready||session.bound||session.pending)return false;
        selectedId=entry.id;
        if(session.dirty||title!==session.sourceName){session.notice="UNSAVED DRAFT // LOAD REFUSED";return false;}
        if(session.sourceRef?.sha256===entry.ref.sha256)return true;
        return session.open(owner,entry.ref,"load");
    }
    function save() {
        if(!maySave)return false;
        return owner.save({operation:"save-asset",domain:session.domain,displayName:title,
            draft:session.document,sourceRef:session.sourceRef,expected:owner.snapshot.archiveReceipt});
    }
    Row {
        id:header;anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right;height:visible?20:0;visible:pane.height>=120;spacing:3
        GohuText {width:Math.max(0,parent.width-63);height:parent.height;text:"TYPOGRAPHY // "+pane.saved.length;
            color:Colors.white;font.pixelSize:9;elide:Text.ElideRight;verticalAlignment:Text.AlignVCenter}
        ModeButton {width:60;height:20;textOnly:true;resetArtwork: true; repeatLifecycle: pane.owner?.readLifecycle ?? null; labelText:"Refresh";labelFontSize:9
            interactive:!!pane.owner&&!pane.owner.busy;onTriggered:pane.owner.read()}
    }
    Row {
        id:nameRow;anchors.top:header.bottom;anchors.topMargin:2;anchors.left:parent.left;anchors.right:parent.right;spacing:3;height:25
        SurfaceFrame {
            width:Math.max(0,parent.width-43);height:parent.height;fillColor:Colors.black;borderColor:Colors.cyan;borderWidth:1
            PromptCompactInput {objectName:"creationStationTypographyName";anchors.fill:parent;anchors.margins:3
                text:pane.title;onTextEdited:pane.title=text;color:Colors.white;font.pixelSize:11;maximumLength:96
                useNativeCaret:false;verticalAlignment:TextInput.AlignVCenter;accessibleName:"Typography name"}
        }
        SaveButton {objectName:"creationStationTypographySave";width:40;height:25;available:pane.maySave;enabled:available
            saved:verifiedArchive(pane.owner,pane.session.sourceRef,pane.saved,pane.ready&&pane.revise&&!pane.session.dirty&&!pane.session.pending&&!pane.session.bound)
            activeFocusOnTab:enabled;onSaveRequested:pane.save()}
    }
    ListView {
        id:list;objectName:"creationStationTypographyList"
        anchors.top:nameRow.bottom;anchors.topMargin:2;anchors.left:parent.left;anchors.right:parent.right
        anchors.rightMargin:rail.reservedExtent+3;anchors.bottom:actions.top;anchors.bottomMargin:2
        model:pane.saved;clip:true;spacing:2;boundsBehavior:Flickable.StopAtBounds
        delegate:ModeButton {
            required property var modelData
            required property int index
            objectName:"creationStationTypographyEntry_"+modelData.id
            width:list.width;height:24;textOnly:true;bordered:false;labelFontSize:10
            labelText:modelData.name+" // R"+modelData.ref.revision
            selected:pane.selectedEntry?.id===modelData.id
            activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
            onTriggered:pane.choose(modelData)
            Keys.onReturnPressed:pane.choose(modelData)
            Keys.onSpacePressed:pane.choose(modelData)
            onActiveFocusChanged:if(activeFocus)list.positionViewAtIndex(index,ListView.Contain)
            onWheel:wheel=>rail.handleWheel(wheel)
        }
    }
    CreationStationCatalogActions {
        id:actions;anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:status.top;anchors.bottomMargin:2
        actionPrefix:"creationStationTypography";compact:true
        newCaption:pane.session.dirty?"Discard & New":"New";addCaption:"Save As"
        discardCaption:"Discard";loadCaption:"Load"
        newAvailable:!pane.session.bound&&!pane.owner?.busy&&!pane.session.pending
        addAvailable:pane.maySave&&!!pane.session.sourceRef&&!pane.revise
        discardAvailable:pane.ready&&!!pane.selectedEntry&&(pane.session.dirty||pane.title!==pane.session.sourceName)&&!pane.session.pending
        loadAvailable:pane.ready&&!!pane.selectedEntry&&!pane.session.dirty&&pane.title===pane.session.sourceName&&!pane.session.pending
        onNewRequested:pane.session.newPreset()
        onAddRequested:pane.save()
        onDiscardRequested:pane.session.open(pane.owner,pane.selectedEntry.ref,"discard-load")
        onLoadRequested:pane.choose(pane.selectedEntry)
    }
    GohuText {
        id:status;objectName:"creationStationTypographyStatus"
        anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom
        height:pane.height<120?12:22;wrapMode:Text.Wrap;maximumLineCount:pane.height<120?1:2;elide:Text.ElideRight
        text:pane.owner?.busy?"WORKING...":!pane.ready?"ARCHIVE UNAVAILABLE":
            pane.session.bound?"BOUND LOOK // SAVE THROUGH LOADOUT":
            !pane.session.document?"IMPORTED / UNAVAILABLE FONT // PREVIEW ONLY":
            pane.collision?"NAME EXISTS":(pane.session.dirty?"UNSAVED":pane.revise?"SAVE REVISION":"SAVE AS")
                +" // "+(pane.owner.notice&&!pane.owner.notice.startsWith("SAVED //")?pane.owner.notice:pane.session.notice||pane.owner.notice||"NOT ACTIVE")
        color:Colors.cyan;font.pixelSize:9;Accessible.name:text
    }
    NeonScrollBar {
        id:rail;flickable:list;geometryMode:"viewport";mountingParent:pane
        x:list.x+list.width+3;y:list.y;height:list.height
        preserveDragOffset:true;protectHandleDragFromAncestor:true;accountForContentOrigin:true
        visible:scrollable
    }
}
