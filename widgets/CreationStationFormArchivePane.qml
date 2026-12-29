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
    // At narrow vertical allocations keep a real list and let the existing
    // editor controls scroll, never overlay the list or preview.
    readonly property real sidebarToolsHeight: Math.min(112,Math.max(0,height-115))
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
    function saveForm() {
        if(!maySave)return false;
        return owner.save({operation:"save-form",displayName:title,draft:draft.currentFormDocument,
            sourceRef:draft.formSourceRef,expected:owner.snapshot.archiveReceipt});
    }
    SectionFrame {
        id:catalog
        objectName:"creationStationFormCatalogSection"
        width:pane.sidebar?pane.width:Math.floor(pane.width*.42)
        height:pane.sidebar?Math.max(0,pane.height-pane.sidebarToolsHeight-6):pane.height
        inset:5
        fillColor:Colors.black;fillOpacity:.4;borderColor:Colors.white;borderOpacity:.35
        GohuText {
            anchors.top:parent.top;anchors.left:parent.left;anchors.right:refresh.left;anchors.rightMargin:4
            elide:Text.ElideRight
            text:"FORMS // "+pane.saved.length;font.pixelSize:10;color:Colors.white
        }
        ModeButton {
            id:refresh;anchors.right:parent.right;anchors.top:parent.top
            width:65;height:24;textOnly:true;labelText:"Refresh";labelFontSize:10
            interactive:!!pane.owner&&!pane.owner.busy
            onTriggered:pane.owner.read()
        }
        ListView {
            id:list;objectName:"creationStationFormCatalogList"
            anchors.top:refresh.bottom;anchors.topMargin:3;anchors.bottom:parent.bottom
            anchors.left:parent.left;anchors.right:parent.right;anchors.rightMargin:listBar.reservedExtent+3
            model:pane.saved;clip:true;spacing:3
            boundsBehavior:Flickable.StopAtBounds
            delegate:ActionButton {
                required property var modelData
                objectName:"creationStationFormEntry_"+modelData.id
                width:list.width;height:28;label:modelData.name+" // R"+modelData.ref.revision
                labelTextFormatter:value=>String(value).replace(/&/g,"&amp;").replace(/</g,"&lt;").replace(/>/g,"&gt;")
                labelPixelSize:10;selected:pane.selectedEntry?.id===modelData.id
                acceptedButtons:Qt.LeftButton;keyboardActivationSignal:"leftClicked"
                activeFocusOnTab:visible&&enabled
                onLeftClicked:pane.selectionRequested(modelData.id)
                Keys.onReturnPressed:pane.selectionRequested(modelData.id)
                Keys.onSpacePressed:pane.selectionRequested(modelData.id)
            }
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
    Flickable {
        id:tools
        objectName:"creationStationFormCatalogTools"
        x:pane.sidebar?0:catalog.width+8
        y:pane.sidebar?catalog.height+6:0
        width:pane.sidebar?pane.width:Math.max(0,pane.width-x)
        height:pane.sidebar?pane.sidebarToolsHeight:pane.height
        contentWidth:width;contentHeight:editor.height;clip:interactive
        interactive:contentHeight>height;boundsBehavior:Flickable.StopAtBounds
        Column {
            id:editor;objectName:"creationStationFormCatalogToolEditor"
            width:Math.max(0,tools.width-toolsBar.reservedExtent-3);spacing:5
            GohuText {text:"FORM NAME // "+pane.draft.shapes.length+" / 6 SHAPES";font.pixelSize:10;color:Colors.white}
            Row {
                width:parent.width;spacing:5;height:32
                SurfaceFrame {
                    width:parent.width-51;height:32;fillColor:Colors.black;borderColor:Colors.cyan;borderWidth:1
                    PromptCompactInput {
                        objectName:"creationStationFormName";anchors.fill:parent;anchors.margins:5
                        text:pane.title;onTextEdited:pane.title=text
                        color:Colors.white;font.pixelSize:12;useNativeCaret:true;maximumLength:96
                        verticalAlignment:TextInput.AlignVCenter;accessibleName:"Form name"
                    }
                }
                SaveButton {
                    objectName:"creationStationFormSave";width:46;height:32
                    available:pane.maySave;enabled:pane.maySave;activeFocusOnTab:enabled
                    onSaveRequested:pane.saveForm()
                }
            }
            Grid {
                id:controlGrid
                width:parent.width;columns:pane.sidebar?2:1;spacing:5
                ActionButton {
                objectName:"creationStationFormLoad";width:(controlGrid.width-(controlGrid.columns-1)*controlGrid.spacing)/controlGrid.columns;height:27
                visible:!pane.sidebar||!pane.draft.formDirty
                label:pane.sidebar?"LOAD":"Load Selected Form";accentColor:Colors.cyan
                available:pane.ready&&!!pane.selectedEntry&&!pane.draft.formDirty
                enabled:available;acceptedButtons:Qt.LeftButton;keyboardActivationSignal:"leftClicked"
                activeFocusOnTab:visible&&enabled
                onLeftClicked:pane.openRequested(pane.selectedEntry.ref,"load")
            }
            ActionButton {
                objectName:"creationStationFormDiscardLoad";width:(controlGrid.width-(controlGrid.columns-1)*controlGrid.spacing)/controlGrid.columns;height:27
                visible:!pane.sidebar||pane.draft.formDirty
                label:pane.sidebar?"DISCARD & LOAD":"Discard Draft & Load";labelPixelSize:pane.sidebar?9:12;accentColor:Colors.orange
                available:pane.ready&&!!pane.selectedEntry&&pane.draft.formDirty
                enabled:available;acceptedButtons:Qt.LeftButton;keyboardActivationSignal:"leftClicked"
                activeFocusOnTab:visible&&enabled
                onLeftClicked:pane.openRequested(pane.selectedEntry.ref,"discard-load")
            }
            ActionButton {
                objectName:"creationStationFormCombine";width:(controlGrid.width-(controlGrid.columns-1)*controlGrid.spacing)/controlGrid.columns;height:27
                label:pane.sidebar?"COMBINE":"Add / Combine Selected";accentColor:Colors.blue
                available:pane.ready&&!!pane.selectedEntry&&pane.draft.shapes.length<6
                enabled:available;acceptedButtons:Qt.LeftButton;keyboardActivationSignal:"leftClicked"
                activeFocusOnTab:visible&&enabled
                onLeftClicked:pane.openRequested(pane.selectedEntry.ref,"combine")
            }
            ActionButton {
                objectName:"creationStationFormBlank";width:(controlGrid.width-(controlGrid.columns-1)*controlGrid.spacing)/controlGrid.columns;height:27
                label:pane.sidebar?(pane.draft.formDirty?"DISCARD & NEW":"NEW BLANK"):
                    (pane.draft.formDirty?"Discard Draft & New Blank":"New Blank Form")
                labelPixelSize:pane.sidebar?9:12
                accentColor:Colors.orange;available:!!pane.owner&&!pane.owner.busy
                enabled:available;acceptedButtons:Qt.LeftButton;keyboardActivationSignal:"leftClicked"
                activeFocusOnTab:visible&&enabled
                onLeftClicked:pane.draft.newBlankForm()
            }
            }
            GohuText {
                objectName:"creationStationFormStatus";width:parent.width;wrapMode:Text.Wrap
                text:pane.owner?.busy?"WORKING...":!pane.ready?"ARCHIVE UNAVAILABLE":
                    !pane.draft.currentFormDocument?"UNSUPPORTED FORM // SAVE REFUSED":
                    pane.collision?"NAME EXISTS // SELECT ANOTHER NAME":
                    (pane.draft.formDirty?"UNSAVED FORM":pane.revise?"SAVE FORM REVISION":"SAVE FORM AS")
                    +" // "+(pane.draft.formNotice||pane.owner.notice||"SHAPE + POSITIVE + NEGATIVE + FORMAT")
                color:Colors.cyan;font.pixelSize:10
            }
        }
    }
    NeonScrollBar {
        id:toolsBar
        objectName:"creationStationFormToolsScrollbar"
        flickable:tools
        mountingParent:pane
        geometryMode:"viewport"
        x:tools.x+tools.width-toolsBar.crossExtent-toolsBar.rightInset
        y:tools.y
        height:tools.height
    }
}
