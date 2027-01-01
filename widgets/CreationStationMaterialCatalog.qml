import QtQuick
import "../components"

// Built-in source references and procedural starting recipes are immutable.
// Choosing one explicitly copies its parameters into the current draft.
SectionFrame {
    id: catalog
    objectName:"creationStationMaterialCatalog"
    required property var draft
    Component.onDestruction:if(draft)draft.endHistoryGesture?.()
    property var owner:null
    signal openRequested(var ref,string action)
    readonly property bool durable:!!owner
    readonly property bool ready:durable&&!owner.busy&&!!owner.snapshot&&["ready","empty"].includes(owner.snapshot.userStatus)
    readonly property var saved:owner?.snapshot?.assets?.[draft.materialDomain]??[]
    readonly property var rows:durable?[
        ...(draft.materialNew?[{id:"draft:material",name:"New Material // Draft",kind:"draft"}]:[]),
        ...saved.map(e=>Object.assign({},e,{id:"asset:"+e.id,entryId:e.id})),
        ...draft.presets.map(p=>({id:"factory:"+p.id,presetId:p.id,name:p.label,kind:"factory",source:p.source}))
    ]:draft.presets
    readonly property var selected:rows.find(r=>r.id===draft.materialCatalogId)??null
    function key(v){return String(v).normalize("NFKC").trim().toLowerCase()}
    readonly property bool validName:draft.materialName.trim().length>0&&draft.materialName.length<=96&&!/[\x00-\x1f\x7f-\x9f\u2028\u2029]/.test(draft.materialName)
    readonly property bool revise:!!draft.materialSourceRef&&draft.materialName===draft.materialSourceName
    readonly property bool collision:draft.presets.some(p=>key(p.label)===key(draft.materialName))
        ||saved.some(e=>key(e.name)===key(draft.materialName)&&!(revise&&e.id===draft.materialSourceRef.id))
    readonly property bool canSave:ready&&validName&&!collision&&!draft.playing&&!draft.importedTexture&&!!draft.currentMaterialDocument
    property bool combineArmed:false
    function choose(row){
        if(!durable)return draft.loadPreset(row.id);
        if(!ready)return false;
        draft.materialCatalogId=row.id;
        if(combineArmed){combineArmed=false;return combineSelected();}
        if(row.kind==="draft")return true;
        if(draft.materialDirty||draft.playing){draft.materialNotice="UNSAVED DRAFT // LOAD REFUSED";return false;}
        return loadSelected();
    }
    function loadSelected(){
        if(!ready||!selected||selected.kind==="draft"||draft.materialDirty||draft.playing)return false;
        if(selected.kind==="factory"){
            if(!draft.materialSourceRef&&!draft.materialNew&&draft.originPresetId===selected.presetId&&draft.selectedPresetId===selected.presetId)return true;
            return draft.loadFactoryMaterial(selected.presetId);
        }
        if(draft.materialSourceRef?.sha256===selected.ref.sha256)return true;
        openRequested(selected.ref,"load");return true;
    }
    function combineSelected(){
        if(!ready||!selected||selected.kind==="draft"||draft.playing||draft.importedTexture||draft.layers.length>=draft.maxLayers)return false;
        if(selected.kind==="factory")return draft.combineFactory(selected.presetId);
        openRequested(selected.ref,"combine");return true;
    }
    function saveMaterial(){
        if(!canSave)return false;
        return owner.save({operation:"save-asset",domain:draft.materialDomain,displayName:draft.materialName,
            draft:draft.currentMaterialDocument,sourceRef:draft.materialSourceRef,expected:owner.snapshot.archiveReceipt});
    }
    function saveAs(){draft.renameMaterial("");nameField.forceActiveFocus();}
    function revealSelected(){
        if(!durable)return;
        const index=rows.findIndex(r=>r.id===draft.materialCatalogId);
        if(index>=0)catalogList.positionViewAtIndex(index,ListView.Contain);
    }
    Timer {id:revealTimer;interval:0;repeat:false;onTriggered:catalog.revealSelected()}
    Connections {target:catalog.draft;function onMaterialCatalogIdChanged(){if(catalog.durable)revealTimer.restart()}}
    onRowsChanged:if(durable)revealTimer.restart()
    property bool verticalCatalog:true
    // One actual 24px row plus title, source, padding and independent
    // horizontal rail clearance. The narrow preview owns this height.
    implicitHeight: verticalCatalog?245:2*inset+title.height+sourceLabel.height+5+24+catalogRail.reservedExtent+2+(durable?nameRow.height+saveAsButton.height+catalogActions.height+9:0)
    inset:5;fillColor:Colors.black;fillOpacity:.4
    borderColor:Colors.white;borderOpacity:.35;borderWidth:1
    GohuText {
        id:title
        anchors.top:parent.top;anchors.left:parent.left;anchors.right:materialHistory.left;anchors.rightMargin:3
        height:materialHistory.height;verticalAlignment:Text.AlignVCenter
        text:catalog.durable?"MATERIALS // "+catalog.saved.length:"MATERIAL CATALOG // COPY"
        color:Colors.white;font.pixelSize:9
        elide:Text.ElideRight
    }
    CreationStationEditorHistoryButtons {
        id:materialHistory;owner:catalog.draft;namePrefix:"creationStationMaterialHistory"
        anchors.top:parent.top;anchors.right:parent.right;height:20
    }
    GohuText {
        id:sourceLabel
        objectName:"creationStationMaterialCatalogSource"
        anchors.bottom:parent.bottom;anchors.left:parent.left;anchors.right:parent.right
        height:catalog.durable?(catalog.verticalCatalog?42:20):(catalog.verticalCatalog?35:10)
        text:catalog.durable?(catalog.combineArmed?"CHOOSE MATERIAL TO ADD":catalog.owner.busy?"WORKING...":!catalog.ready?"ARCHIVE UNAVAILABLE":
            catalog.draft.importedTexture?"IMPORT PREVIEW // SAVE REFUSED":catalog.draft.playing?"PAUSE MOTION TO SAVE":
            catalog.collision?"NAME EXISTS // CHOOSE ANOTHER":(catalog.draft.materialDirty?"UNSAVED // ":catalog.revise?"REVISION // ":"SAVE AS // ")+
            (catalog.draft.materialNotice||catalog.owner.notice||catalog.draft.originPreset?.source||"EDITABLE RECIPE"))
            :catalog.draft.originPreset ? (catalog.draft.selectedPresetId===""?"EDITED COPY // ":"SOURCE // ")+catalog.draft.originPreset.source : "EDITABLE RECIPE"
        color:Colors.cyan;font.pixelSize:8
        wrapMode:catalog.verticalCatalog?Text.WordWrap:Text.NoWrap
        elide:Text.ElideRight
    }
    Row {
        id:nameRow
        visible:catalog.durable
        anchors.top:title.bottom;anchors.topMargin:2
        anchors.left:parent.left;anchors.right:parent.right
        height:visible?28:0;spacing:3
        SurfaceFrame {
            width:Math.max(1,parent.width-40);height:parent.height
            fillColor:Colors.black;borderColor:Colors.cyan;borderWidth:1
            PromptCompactInput {
                id:nameField;objectName:"creationStationMaterialName"
                anchors.fill:parent;anchors.margins:3
                text:catalog.draft.materialName
                onActiveFocusChanged:{if(activeFocus)catalog.draft.beginHistoryGesture();else catalog.draft.endHistoryGesture()}
                onTextEdited:catalog.draft.renameMaterial(text,true)
                color:Colors.white;font.pixelSize:10;useNativeCaret:false;maximumLength:96
                verticalAlignment:TextInput.AlignVCenter;accessibleName:"Material name"
            }
        }
        SaveButton {
            objectName:"creationStationMaterialSave"
            saved:verifiedArchive(catalog.owner,catalog.draft.materialSourceRef,catalog.saved,catalog.ready&&catalog.revise&&!catalog.draft.materialDirty&&!catalog.draft.playing&&!catalog.draft.importedTexture)
            width:37;height:parent.height;available:catalog.canSave;enabled:available;activeFocusOnTab:enabled
            onSaveRequested:catalog.saveMaterial()
        }
    }
    ModeButton {
        id:saveAsButton;objectName:"creationStationMaterialSaveAs"
        visible:catalog.durable
        anchors.top:nameRow.bottom;anchors.topMargin:visible?2:0
        anchors.left:parent.left;anchors.right:parent.right
        height:visible?20:0;textOnly:true;labelText:"Save As";labelFontSize:9
        customArtwork:true;Accessible.name:labelText
        SaveActionContent{anchors.fill:parent;caption:saveAsButton.labelText;captionPixelSize:9;lightFace:Qt.colorEqual(saveAsButton.color,Colors.yellow);captionColor:lightFace?Colors.black:Colors.white;maximumCardHeight:15;maximumCardWidth:12}

        enabled:catalog.ready&&!catalog.draft.playing&&!catalog.draft.importedTexture
        activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
        onTriggered:catalog.saveAs();Keys.onReturnPressed:catalog.saveAs();Keys.onSpacePressed:catalog.saveAs()
    }
    CreationStationCatalogActions {
        id:catalogActions
        objectName:"creationStationMaterialCatalogActions"
        visible:catalog.durable
        anchors.left:parent.left;anchors.right:parent.right
        anchors.bottom:sourceLabel.top;anchors.bottomMargin:visible?2:0
        height:visible?43:0
        actionPrefix:"creationStationMaterial";fitLongCaptions:true
        addCaption:catalog.combineArmed?"Cancel":"Add"
        newAvailable:catalog.ready&&!catalog.draft.materialDirty&&!catalog.draft.playing
        addAvailable:catalog.ready&&!!catalog.selected&&catalog.selected.kind!=="draft"&&!catalog.draft.playing&&!catalog.draft.importedTexture&&catalog.draft.layers.length<catalog.draft.maxLayers
        discardAvailable:catalog.ready&&catalog.draft.materialDirty&&!catalog.draft.playing
        loadAvailable:catalog.ready&&!!catalog.selected&&catalog.selected.kind!=="draft"&&!catalog.draft.materialDirty&&!catalog.draft.playing
        onNewRequested:{catalog.combineArmed=false;catalog.draft.newMaterial()}
        onAddRequested:{if(catalog.combineArmed)catalog.combineArmed=false;else if(catalog.draft.materialDirty)catalog.combineSelected();else catalog.combineArmed=true}
        onDiscardRequested:{catalog.combineArmed=false;catalog.draft.discardMaterial()}
        onLoadRequested:{catalog.combineArmed=false;catalog.loadSelected()}
    }
    Item {
        id:listHost
        objectName:"creationStationMaterialCatalogViewportHost"
        anchors.top:catalog.durable?saveAsButton.bottom:title.bottom;anchors.topMargin:2
        anchors.bottom:catalog.durable?catalogActions.top:sourceLabel.top;anchors.bottomMargin:3
        anchors.left:parent.left;anchors.right:parent.right
    ListView {
        id:catalogList
        objectName:"creationStationMaterialCatalogScroll"
        anchors.fill:parent
        anchors.rightMargin:catalog.verticalCatalog?catalogRail.reservedExtent+2:0
        anchors.bottomMargin:catalog.verticalCatalog?0:catalogRail.reservedExtent+2
        orientation:catalog.verticalCatalog?ListView.Vertical:ListView.Horizontal
        boundsBehavior:Flickable.StopAtBounds
        clip:true;spacing:2
        model:catalog.rows
        function reveal(index){positionViewAtIndex(index,ListView.Contain)}
        delegate:ModeButton {
            required property int index
            required property var modelData
            objectName:catalog.durable?(modelData.kind==="factory"?"creationStationTexturePreset_"+modelData.presetId:modelData.kind==="draft"?"creationStationMaterialDraftRow":"creationStationMaterialEntry_"+modelData.entryId):"creationStationTexturePreset_"+modelData.id
            width:catalog.verticalCatalog?catalogList.width:Math.max(108,Math.min(150,catalogList.width*.42))
            height:24;textOnly:true;bordered:false;labelFontSize:10
            labelText:catalog.durable?(modelData.kind==="asset"?modelData.name+" // R"+modelData.ref.revision:(modelData.name??modelData.label??"")):(modelData.label??modelData.name??"")
            selected:catalog.durable?catalog.draft.materialCatalogId===modelData.id:catalog.draft.selectedPresetId===modelData.id
            Accessible.name:catalog.durable?"Select "+labelText:"Copy "+modelData.label+" // "+modelData.source
            activeFocusOnTab:visible&&enabled
            keyboardActive:activeFocus;keyboardSelected:activeFocus
            onActiveFocusChanged:if(activeFocus)catalogList.reveal(index)
            Keys.onReturnPressed:catalog.choose(modelData)
            Keys.onSpacePressed:catalog.choose(modelData)
            onTriggered:{forceActiveFocus();catalog.choose(modelData)}
            onWheel:wheel=>catalogRail.handleWheel(wheel)
        }
        MouseArea {
            x:catalogList.contentX;y:catalogList.contentY
            width:catalogList.width;height:catalogList.height;z:10
            acceptedButtons:Qt.NoButton;scrollGestureEnabled:true
            enabled:!catalog.verticalCatalog&&catalogRail.scrollable
            onWheel:wheel=>catalogRail.handleWheel(wheel)
        }
    }
    NeonScrollBar {
        id:catalogRail
        flickable:catalogList
        objectName:"creationStationMaterialCatalogScrollbar"
        orientation:catalog.verticalCatalog?Qt.Vertical:Qt.Horizontal
        horizontalWheelMode:"convert"
        geometryMode:"box";geometryHost:listHost
        handleStyle:catalog.verticalCatalog?"star":"bar"
        barAreaWidth:6;barHandleWidth:5;railWidth:2
        railColor:Colors.cyan;handleColor:Colors.magenta
        visible:scrollable
    }
    }
}
