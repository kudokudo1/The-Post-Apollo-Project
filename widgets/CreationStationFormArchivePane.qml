import QtQuick
import "../components"

Item {
    id:pane
    objectName:"creationStationFormArchivePane"
    required property var owner
    required property var draft
    signal openRequested(var ref,string action)
    property string title:draft.formSourceName
    property string selectedId:""
    property bool sidebar:false
    signal selectionRequested(string id)
    Connections {
        target:pane.draft
        function onFormSourceNameChanged(){pane.title=pane.draft.formSourceName;}
    }
    readonly property var saved:owner?.snapshot?.forms??[]
    readonly property var selectedEntry:saved.find(entry=>entry.id===selectedId) ?? saved[0] ?? null
    readonly property bool ready:!!owner && !owner.busy && !!owner.snapshot && ["ready","empty"].includes(owner.snapshot.userStatus)
    readonly property bool validName:title.trim().length>0&&title.length<=96&&!/[\x00-\x1f\x7f-\x9f\u2028\u2029]/.test(title)
    readonly property bool revise:!!draft.formSourceRef&&title===draft.formSourceName
    function key(v){return String(v).normalize("NFKC").trim().toLowerCase();}
    readonly property bool collision:saved.some(e=>key(e.name)===key(title)&&!(revise&&e.id===draft.formSourceRef.id))
    readonly property bool maySave:ready&&!!draft.currentFormDocument&&validName&&!collision
    property bool combineArmed:false
    function choose(entry){
        if(!entry||!ready)return false;
        selectionRequested(entry.id);
        if(combineArmed){
            combineArmed=false;
            if(draft.shapes.length<6)openRequested(entry.ref,"combine");
            return true;
        }
        if(draft.formDirty||title!==draft.formSourceName){
            draft.formNotice="UNSAVED FORM // LOAD REFUSED";return false;
        }
        if(draft.formSourceRef?.sha256===entry.ref.sha256)return true;
        openRequested(entry.ref,"load");return true;
    }
    function saveForm() {
        if(!maySave)return false;
        return owner.save({operation:"save-form",displayName:title,draft:draft.currentFormDocument,
            sourceRef:draft.formSourceRef,expected:owner.snapshot.archiveReceipt});
    }
    SectionFrame {
        id:catalog
        objectName:"creationStationFormCatalogSection"
        width:pane.width
        height:pane.height
        inset:5
        fillColor:Colors.black;fillOpacity:.4;borderColor:Colors.white;borderOpacity:.35
        GohuText {
            anchors.top:parent.top;anchors.left:parent.left;anchors.right:formHistory.visible?formHistory.left:refresh.left;anchors.rightMargin:4
            elide:Text.ElideRight
            text:"FORMS // "+pane.saved.length;font.pixelSize:10;color:Colors.white
        }
        CreationStationEditorHistoryButtons {
            id:formHistory;namePrefix:"creationStationFormHistory";owner:pane.draft
            visible:!pane.sidebar;anchors.right:refresh.left;anchors.rightMargin:3;anchors.top:parent.top;height:24
        }
        ModeButton {
            id:refresh;anchors.right:parent.right;anchors.top:parent.top
            width:65;height:24;textOnly:true;resetArtwork: true; repeatLifecycle: pane.owner?.readLifecycle ?? null; labelText:"Refresh";labelFontSize:10
            interactive:!!pane.owner&&!pane.owner.busy
            onTriggered:pane.owner.read()
        }
        GohuText {
            id:nameLabel
            anchors.top:refresh.bottom;anchors.topMargin:2
            anchors.left:parent.left;anchors.right:parent.right
            height:12;elide:Text.ElideRight
            text:"FORM NAME // "+pane.draft.shapes.length+" / 6 SHAPES"
            font.pixelSize:10;color:Colors.white
        }
        Row {
            id:nameRow
            objectName:"creationStationFormNameRow"
            anchors.top:nameLabel.bottom;anchors.topMargin:2
            anchors.left:parent.left;anchors.right:parent.right
            spacing:5;height:28
            SurfaceFrame {
                width:parent.width-51;height:parent.height
                fillColor:Colors.black;borderColor:Colors.cyan;borderWidth:1
                PromptCompactInput {
                    objectName:"creationStationFormName";anchors.fill:parent;anchors.margins:4
                    text:pane.title;onTextEdited:pane.title=text
                    color:Colors.white;font.pixelSize:12;useNativeCaret:false;maximumLength:96
                    verticalAlignment:TextInput.AlignVCenter;accessibleName:"Form name"
                }
            }
            SaveButton {
                objectName:"creationStationFormSave";width:46;height:parent.height
                saved:verifiedArchive(pane.owner,pane.draft.formSourceRef,pane.saved,pane.ready&&pane.revise&&!pane.draft.formDirty)
                available:pane.maySave;enabled:pane.maySave;activeFocusOnTab:enabled
                onSaveRequested:pane.saveForm()
            }
        }
        ListView {
            id:list;objectName:"creationStationFormCatalogList"
            anchors.top:nameRow.bottom;anchors.topMargin:3
            anchors.bottom:catalogActions.top;anchors.bottomMargin:2
            anchors.left:parent.left;anchors.right:parent.right;anchors.rightMargin:listBar.reservedExtent+3
            model:pane.saved;clip:true;spacing:2
            boundsBehavior:Flickable.StopAtBounds
            delegate:ModeButton {
                required property int index
                required property var modelData
                objectName:"creationStationFormEntry_"+modelData.id
                width:list.width;height:24
                textOnly:true;bordered:false;labelFontSize:10
                labelText:modelData.name+" // R"+modelData.ref.revision
                selected:pane.selectedEntry?.id===modelData.id
                activeFocusOnTab:visible&&enabled
                keyboardActive:activeFocus;keyboardSelected:activeFocus
                Accessible.name:modelData.name+" // Revision "+modelData.ref.revision
                onActiveFocusChanged:if(activeFocus)list.positionViewAtIndex(index,ListView.Contain)
                onTriggered:pane.choose(modelData)
                Keys.onReturnPressed:pane.choose(modelData)
                Keys.onSpacePressed:pane.choose(modelData)
                onWheel:wheel=>listBar.handleWheel(wheel)
            }
        }
        CreationStationCatalogActions {
            id:catalogActions
            objectName:"creationStationFormCatalogActions"
            anchors.left:parent.left;anchors.right:parent.right
            anchors.bottom:catalogStatus.top;anchors.bottomMargin:2
            // Use two rows for the longer Form verbs even at short heights.
            fitLongCaptions:true
            actionPrefix:"creationStationForm"
            newObjectName:"creationStationFormBlank"
            addObjectName:"creationStationFormCombine"
            discardObjectName:"creationStationFormDiscardLoad"
            loadObjectName:"creationStationFormLoad"
            newCaption:pane.draft.formDirty?"Discard & New":"New Blank"
            addCaption:pane.combineArmed?"Cancel":"Combine"
            discardCaption:"Discard & Load"
            // Preserve explicit dirty-refusal, and do not change which
            // operation owns loading, combining, or creating a blank.
            newAvailable:!!pane.owner&&!pane.owner.busy
            addAvailable:pane.ready&&!!pane.selectedEntry&&pane.draft.shapes.length<6
            discardAvailable:pane.ready&&!!pane.selectedEntry&&(pane.draft.formDirty||pane.title!==pane.draft.formSourceName)
            loadAvailable:pane.ready&&!!pane.selectedEntry&&!pane.draft.formDirty&&pane.title===pane.draft.formSourceName
            onNewRequested:{pane.combineArmed=false;pane.draft.newBlankForm()}
            onAddRequested:{if(pane.combineArmed)pane.combineArmed=false;else if(pane.draft.formDirty&&pane.selectedEntry.id!==pane.draft.formSourceRef?.id)pane.openRequested(pane.selectedEntry.ref,"combine");else pane.combineArmed=true}
            onDiscardRequested:{pane.combineArmed=false;pane.openRequested(pane.selectedEntry.ref,"discard-load")}
            onLoadRequested:{pane.combineArmed=false;pane.choose(pane.selectedEntry)}
        }
        GohuText {
            id:catalogStatus
            objectName:"creationStationFormStatus"
            anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom
            height:24;wrapMode:Text.Wrap;maximumLineCount:2;elide:Text.ElideRight
            text:pane.combineArmed?"CHOOSE FORM TO COMBINE":pane.owner?.busy?"WORKING...":!pane.ready?"ARCHIVE UNAVAILABLE":
                !pane.draft.currentFormDocument?"UNSUPPORTED FORM // SAVE REFUSED":
                pane.collision?"NAME EXISTS // SELECT ANOTHER NAME":
                (pane.draft.formDirty?"UNSAVED FORM":pane.revise?"SAVE FORM REVISION":"SAVE FORM AS")
                +" // "+(pane.draft.formNotice||pane.owner.notice||"SHAPE + POSITIVE + NEGATIVE + FORMAT")
            color:Colors.cyan;font.pixelSize:10
            Accessible.name:text
        }
        NeonScrollBar {
            id:listBar
            objectName:"creationStationFormCatalogScrollbar"
            flickable:list
            // Mount the hit layer outside the catalog chassis paint while
            // preserving the exact catalog-host bounds and reserved gutter.
            mountingParent:pane
            preserveDragOffset:true
            accountForContentOrigin:true
            protectHandleDragFromAncestor:true
            // Consumer-owned rail reservation, exact viewport bounds. Do not
            // let reparenting reinterpret the SectionFrame inset.
            geometryMode:"viewport"
            x:catalog.x+catalog.leftInset+list.x+list.width+3
            y:catalog.y+catalog.topInset+list.y
            height:list.height
        }
    }
}
