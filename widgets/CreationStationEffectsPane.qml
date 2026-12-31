import QtQuick
import "../components"
import "../modules" as Modules
import "CreationStationAnimationRecipe.js" as MotionRecipe
import "../services/sounds/SemanticSoundPolicy.js" as SoundPolicy

// Local source inspection only. Real bounded components are previewed in a
// private specimen; choosing an event does not attach an effect to an owner.
Item {
    id: pane
    objectName: "creationStationMagickEffectsSections"
    property var wearDraft:null
    property var lightDraft:null
    property var materialDraft:null
    property var canvasDraft:null
    property var animationDraft:null
    property var effectsDraft:null
    signal effectsStudioRequested()
    signal effectsOpenRequested(var ref,string action)
    readonly property var savedEffects:archiveOwner?.snapshot?.assets?.["authoring-effects"]??[]
    readonly property var selectedEffects:savedEffects.find(e=>"effects-asset:"+e.id===selectedSourceId)??null
    readonly property bool effectsNameValid:!!effectsDraft&&effectsDraft.displayName.trim().length>0&&effectsDraft.displayName.length<=96&&!/[\x00-\x1f\x7f-\x9f\u2028\u2029]/.test(effectsDraft.displayName)
    readonly property bool effectsRevise:!!effectsDraft?.sourceRef&&effectsDraft.displayName===effectsDraft.sourceName
    readonly property bool effectsCollision:!!effectsDraft&&(["Effects Studio","Distortion Studio","Chassis halo","Text hash","Prism border","Prism text","Apollo Hub glint"].some(n=>nameKey(n)===nameKey(effectsDraft.displayName))||savedEffects.some(e=>nameKey(e.name)===nameKey(effectsDraft.displayName)&&!(effectsRevise&&e.id===effectsDraft.sourceRef.id)))
    readonly property bool maySaveEffects:archiveReady&&effectsStudioActive&&effectsNameValid&&!effectsCollision&&!effectsDraft?.playing&&!!effectsDraft?.currentDocument
    function saveEffects(){if(!maySaveEffects)return false;return archiveOwner.save({operation:"save-asset",domain:"authoring-effects",displayName:effectsDraft.displayName,draft:effectsDraft.currentDocument,sourceRef:effectsDraft.sourceRef,expected:archiveOwner.snapshot.archiveReceipt});}
    Connections {target:pane.effectsDraft;function onSourceRefChanged(){if(pane.effectsStudioActive){const id=pane.effectsDraft.sourceRef?"effects-asset:"+pane.effectsDraft.sourceRef.id:"effects-studio";pane.previewSelections=Object.assign({},pane.previewSelections,{[pane.previewKey]:id});}}}
    readonly property bool effectsStudioActive:["animation","sound","glow","glitter","wear","distortion"].includes(selectedModeId)&&(selectedSourceId==="manifest-fx"||selectedSourceId==="effects-studio"||selectedSourceId.startsWith("effects-asset:"))
    readonly property bool largeStudio:studioActive||effectsStudioActive
    readonly property var undoOwner:animationAuthoringActive?animationDraft:effectsStudioActive?effectsDraft:selectedModeId==="wear"?wearDraft:selectedModeId==="interaction"?interactionLoader.item:null
    onUndoOwnerChanged:if(nameHistoryOwner&&nameHistoryOwner!==undoOwner){nameHistoryOwner.endHistoryGesture();nameHistoryOwner=null;}
    property var nameHistoryOwner:null
    Component.onDestruction:if(nameHistoryOwner)nameHistoryOwner.endHistoryGesture()
    property var archiveOwner:null
    signal animationStudioRequested()
    signal animationOpenRequested(var ref,string action)
    readonly property bool sourceAnimationActive:selectedModeId==="animation"&&(selectedSourceId.startsWith("sway-")||selectedSourceId==="weather-motion")
    readonly property bool animationAuthoringActive:selectedModeId==="animation"&&(selectedSourceId==="studio"||selectedSourceId.startsWith("animation-asset:")||selectedSourceId.startsWith("starter:"))
    readonly property bool studioActive:animationAuthoringActive||sourceAnimationActive
    readonly property var savedAnimations:archiveOwner?.snapshot?.assets?.["authoring-animation"]??[]
    readonly property var selectedAnimation:savedAnimations.find(e=>"animation-asset:"+e.id===selectedSourceId)??null
    readonly property bool archiveReady:!!archiveOwner&&!archiveOwner.busy&&!!archiveOwner.snapshot&&["ready","empty"].includes(archiveOwner.snapshot.userStatus)
    function nameKey(v){return String(v).normalize("NFKC").trim().toLowerCase()}
    readonly property bool nameValid:!!animationDraft&&animationDraft.displayName.trim().length>0&&animationDraft.displayName.length<=96&&!/[\x00-\x1f\x7f-\x9f\u2028\u2029]/.test(animationDraft.displayName)
    readonly property bool revise:!!animationDraft?.sourceRef&&animationDraft.displayName===animationDraft.sourceName
    readonly property bool nameCollision:!!animationDraft&&(["Animation Studio","SwayPX Default","SwayPX CRT","SwayPX Inherit","Weather module motion"].some(n=>nameKey(n)===nameKey(animationDraft.displayName))||savedAnimations.some(e=>nameKey(e.name)===nameKey(animationDraft.displayName)&&!(revise&&e.id===animationDraft.sourceRef.id)))
    readonly property bool maySave:archiveReady&&animationAuthoringActive&&nameValid&&!nameCollision&&!animationDraft?.playing&&!!animationDraft?.currentDocument
    function saveAnimation(){if(!maySave)return false;return archiveOwner.save({operation:"save-asset",domain:"authoring-animation",displayName:animationDraft.displayName,draft:animationDraft.currentDocument,sourceRef:animationDraft.sourceRef,expected:archiveOwner.snapshot.archiveReceipt});}
    Connections {
        target:pane.animationDraft
        function onSourceRefChanged(){
            if(pane.animationAuthoringActive){
                const id=pane.animationDraft.sourceRef?"animation-asset:"+pane.animationDraft.sourceRef.id:"studio";
                pane.previewSelections=Object.assign({},pane.previewSelections,{[pane.previewKey]:id});
            }
        }
    }
    required property var modes
    required property string selectedModeId
    signal modeRequested(string modeId)
    required property var effectEvents
    required property string selectedEffectEventId
    signal effectEventRequested(string eventId)

    readonly property var baseSources: selectedModeId==="animation" ? [
        {id:"studio",name:"Animation Studio",source:"Local keyframe draft",detail:"Author bounded motion tracks; not assigned to events"}
    ].concat(savedEffects.map(e=>({id:"effects-asset:"+e.id,name:e.name+" // R"+e.ref.revision,source:"Saved Effects composition",detail:"Named local layer recipe"}))).concat(MotionRecipe.beginnerPresets.map(p=>({id:"starter:"+p.id,name:p.title,source:"Editable beginner motion",detail:p.detail}))).concat(savedAnimations.map(e=>({id:"animation-asset:"+e.id,name:e.name+" // R"+e.ref.revision,source:"Saved Animation",detail:"Direct clean load of exact revision"}))).concat([
        {id:"sway-default",name:"SwayPX Default",source:"SwayPX animation manager / transaction",detail:"Native cubic pop-in/out or geometry motion"},
        {id:"sway-crt",name:"SwayPX CRT",source:"SwayPX transaction / Post Apollo config",detail:"Native CRT Open/Close; Move/Resize use normal geometry"},
        {id:"sway-inherit",name:"SwayPX Inherit",source:"SwayPX global default / event style",detail:"Inherit global Default; not a separate native curve"},
        {id:"weather-motion",name:"Weather module motion",source:"Weather.qml",detail:"Actual 300ms thermometer transition; data event, not window event"}
    ]) : selectedModeId==="sound" ? [
        {id:"sound-hover",name:"Interface Hover",source:"H7 interface-hover.wav",detail:"Original local PCM 40ms // Hover only; no event assignment"},
        {id:"sound-press",name:"Interface Press",source:"H7 interface-press.wav",detail:"Original local PCM 72ms // Press only; no event assignment"}
        ,{id:"effects-studio",name:"Effects Studio",source:"Local composed effects",detail:"Author and audition sound cues on shared timeline"}
    ].concat(savedEffects.map(e=>({id:"effects-asset:"+e.id,name:e.name+" // R"+e.ref.revision,source:"Saved Effects",detail:"Exact named effect layers; clock remains local"}))) : selectedModeId==="glow" ? [
        {id:"chassis",name:"Chassis halo",source:"WindowPanelFrame / VisualLanguage",detail:"Steady close + wide chassis lighting"},
        {id:"hash",name:"Text hash",source:"TextHashGlow / VisualLanguage",detail:"Intentional undersampled glyph glow"},
        {id:"prism-border",name:"Prism border",source:"PrismBorderGlow",detail:"Shared spectral perimeter"},
        {id:"prism-text",name:"Prism text",source:"PrismTextGlow",detail:"Shared spectral glyph halo"},
        {id:"effects-studio",name:"Effects Studio",source:"Local composed effects",detail:"Author glow, flash and glints with local or linked animation preview"}
    ].concat(savedEffects.map(e=>({id:"effects-asset:"+e.id,name:e.name+" // R"+e.ref.revision,source:"Saved Effects",detail:"Exact named effect layers; clock remains local"}))) : selectedModeId==="glitter" ? [
        {id:"hub-glint",name:"Apollo Hub glint",source:"ApolloHub H6",detail:"Actual Open ornament pulse // 110 + 300 ms"},
        {id:"effects-studio",name:"Effects Studio",source:"Local composed effects",detail:"Same composed effects draft; independent local preview"}
    ].concat(savedEffects.map(e=>({id:"effects-asset:"+e.id,name:e.name+" // R"+e.ref.revision,source:"Saved Effects",detail:"Exact named effect layers; clock remains local"}))) : selectedModeId==="wear" ? [{id:"wear-study",name:"Wear Study",source:"Local deterministic material study",detail:"Manual exposure and recovery"},{id:"effects-studio",name:"Effects Studio",source:"Local composed effects",detail:"Timeline wear exposure and recovery"}].concat(savedEffects.map(e=>({id:"effects-asset:"+e.id,name:e.name+" // R"+e.ref.revision,source:"Saved Effects",detail:"Exact named effect layers; clock remains local"}))) : selectedModeId==="distortion" ? [
        {id:"effects-studio",name:"Distortion Studio",source:"Shared Effects composition",detail:"Static, radial ripple, black hole, burst and Manifest; actual local UV warp"}
    ].concat(savedEffects.map(e=>({id:"effects-asset:"+e.id,name:e.name+" // R"+e.ref.revision,source:"Saved Effects composition",detail:"Exact named layer recipe and optional shared motion"}))) : []
    readonly property var sources:["animation","sound","glow","glitter","wear","distortion"].includes(selectedModeId)?
        baseSources.concat([{id:"manifest-fx",name:"Manifest FX",source:"Editable motion + actual timed layers",detail:"Glow, warp, flash, glitter, light, cue and wear on shared clock"}]):baseSources
    property var previewSelections:({})
    readonly property string previewKey:selectedModeId+"/"+selectedEffectEventId
    onPreviewKeyChanged:if(sampleLoader.item?.resetPreview)sampleLoader.item.resetPreview()
    readonly property string selectedSourceId:previewSelections[previewKey]??(selectedModeId==="distortion"?(effectsDraft?.sourceRef?"effects-asset:"+effectsDraft.sourceRef.id:"effects-studio"):"")
    readonly property var selectedSource:sources.find(row=>row.id===selectedSourceId)||null
    property string pendingDirectAnimationId:""
    property string pendingStarterId:""
    property bool pendingManifest:false
    onAnimationDraftChanged:{
        if(animationDraft&&pendingDirectAnimationId===selectedSourceId)tryDirectAnimation();
        if(animationDraft&&pendingStarterId===selectedSourceId)tryStarter();
        if(pendingManifest)tryManifest();
    }
    function tryStarter(){
        const id=pendingStarterId;if(!animationDraft||!id||id!==selectedSourceId)return false;
        pendingStarterId="";
        return animationDraft.loadStarter(id.slice(8));
    }
    function tryDirectAnimation(){
        const id=pendingDirectAnimationId,d=animationDraft;
        if(!id||!d||selectedSourceId!==id)return false;
        pendingDirectAnimationId="";
        const entry=savedAnimations.find(e=>"animation-asset:"+e.id===id);
        if(!entry||!archiveReady)return false;
        d.catalogTarget=id;
        if(d.dirty||d.playing||d.displayName!==d.sourceName){
            d.notice="UNSAVED DRAFT // LOAD REFUSED";return false;
        }
        if(d.sourceRef?.sha256!==entry.ref.sha256)animationOpenRequested(entry.ref,"load");
        return true;
    }
    function tryManifest(){
        if(!pendingManifest||!animationDraft||!effectsDraft||selectedSourceId!=="manifest-fx")return false;
        pendingManifest=false;
        return effectsDraft.loadManifest();
    }
    property string pendingDirectEffectsId:""
    onEffectsDraftChanged:{if(effectsDraft&&effectsStudioActive)effectsDraft.select(selectedModeId);if(effectsDraft&&pendingDirectEffectsId===selectedSourceId)tryDirectEffects();if(pendingManifest)tryManifest()}
    function tryDirectEffects(){
        const id=pendingDirectEffectsId,d=effectsDraft;
        if(!id||!d||selectedSourceId!==id)return false;
        pendingDirectEffectsId="";const entry=savedEffects.find(e=>"effects-asset:"+e.id===id);
        if(!entry||!archiveReady)return false;
        d.catalogTarget=id;
        if(d.dirty||d.playing){d.notice="UNSAVED EFFECTS // LOAD REFUSED";return false;}
        if(d.sourceRef?.sha256!==entry.ref.sha256)effectsOpenRequested(entry.ref,"load");return true;
    }
    function chooseSource(id) {
        if(!sources.some(row=>row.id===id))return false;
        if(id==="manifest-fx"&&((animationDraft&&(animationDraft.dirty||animationDraft.playing))||(effectsDraft&&(effectsDraft.dirty||effectsDraft.playing)))){
            if(effectsDraft)effectsDraft.notice="FINISH CURRENT MOTION / EFFECTS BEFORE STARTER";
            if(animationDraft)animationDraft.notice="FINISH CURRENT MOTION / EFFECTS BEFORE STARTER";
            return false;
        }
        pendingManifest=id==="manifest-fx";
        if(id.startsWith("starter:")&&animationDraft&&(animationDraft.dirty||animationDraft.playing)){
            animationDraft.notice="UNSAVED ANIMATION // STARTER LOAD REFUSED";return false;
        }
        pendingStarterId=id.startsWith("starter:")?id:"";
        pendingDirectAnimationId=id.startsWith("animation-asset:")?id:"";
        pendingDirectEffectsId=id.startsWith("effects-asset:")?id:"";
        previewSelections=Object.assign({},previewSelections,{[previewKey]:id});
        if(selectedModeId==="animation")animationStudioRequested();
        if(id==="manifest-fx"||id==="effects-studio"||id.startsWith("effects-asset:"))effectsStudioRequested();
        if(effectsDraft&&effectsStudioActive){effectsDraft.catalogTarget=id;effectsDraft.select(selectedModeId);}
        if(pendingManifest&&animationDraft&&effectsDraft)return tryManifest();
        if(pendingDirectEffectsId&&effectsDraft)return tryDirectEffects();
        if(selectedModeId==="animation"&&animationDraft)animationDraft.catalogTarget=id;
        if(pendingDirectAnimationId&&animationDraft)return tryDirectAnimation();
        if(pendingStarterId&&animationDraft)return tryStarter();
        return true;
    }
    function studioEntry(){if(selectedModeId==="animation")return chooseSource("studio");if(selectedModeId==="wear"&&effectsStudioActive)return chooseSource("wear-study");return chooseSource("effects-studio");}
    function copySourceAnimation(){if(!sourceAnimationActive||!animationDraft?.copyFactory(selectedSourceId,selectedEffectEventId))return false;return chooseSource("studio");}
    readonly property string importNotice:selectedModeId==="sound"
        ?"H7 bundled tones only. No custom local audio import reader."
        :"Declarative effect-profile reader not admitted. No executable QML import."
    readonly property bool importAvailable:false

    Flickable {
        id: rail
        objectName: "creationStationEffectModeRail"
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right:studioButton.visible?studioButton.left:parent.right;anchors.rightMargin:studioButton.visible?3:0
        height: Math.min(28, pane.height)
        contentWidth: Math.max(width, pane.modes.length*78 + row.spacing*(pane.modes.length-1))
        contentHeight: height
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.HorizontalFlick
        interactive: contentWidth > width
        clip: interactive
        // The selected/focused final category must remain actionable after
        // shrinking the chassis, even if its focus never changes.
        function revealCurrentMode(){
            const index=pane.modes.findIndex(mode=>mode.id===pane.selectedModeId);
            if(index<0||!pane.modes.length||contentWidth<=width)return;
            const buttonWidth=(contentWidth-row.spacing*(pane.modes.length-1))/pane.modes.length;
            const left=index*(buttonWidth+row.spacing),right=left+buttonWidth;
            if(left<contentX)contentX=Math.max(0,left);
            else if(right>contentX+width)contentX=Math.max(0,Math.min(contentWidth-width,right-width));
        }
        Timer {id:revealModeAfterResize;interval:0;onTriggered:rail.revealCurrentMode()}
        onWidthChanged:revealModeAfterResize.restart()
        onContentWidthChanged:revealModeAfterResize.restart()
        Row {
            id: row
            width: rail.contentWidth
            height: rail.height
            spacing: 5
            Repeater {
                model: pane.modes
                ModeButton {
                    required property var modelData
                    objectName: "creationStationEffectMode_" + modelData.id
                    width: (row.width-row.spacing*(pane.modes.length-1))/pane.modes.length
                    height: rail.height
                    textOnly: true
                    labelText: modelData.label
                    labelFontSize: 10
                    bordered: false
                    selected: pane.selectedModeId === modelData.id
                    activeFocusOnTab: visible && enabled
                    keyboardActive: activeFocus
                    keyboardSelected: activeFocus
                    Accessible.name: modelData.label
                    function revealSelectedMode() {
                        if (x < rail.contentX) rail.contentX = x;
                        else if (x + width > rail.contentX + rail.width)
                            rail.contentX = x + width - rail.width;
                    }
                    onActiveFocusChanged:if(activeFocus)revealSelectedMode()
                    onSelectedChanged:if(selected)revealSelectedMode()
                    Keys.onReturnPressed: pane.modeRequested(modelData.id)
                    Keys.onSpacePressed: pane.modeRequested(modelData.id)
                    onTriggered: pane.modeRequested(modelData.id)
                }
            }
        }
    }
    ModeButton {
        id:studioButton;objectName:"creationStationFxStudioEntry";visible:pane.selectedModeId!=="interaction"&&pane.selectedModeId!=="light"
        anchors.top:parent.top;anchors.right:parent.right;width:62;height:rail.height
        textOnly:true;labelFontSize:10;labelText:pane.selectedModeId==="wear"&&pane.effectsStudioActive?"STUDY":"STUDIO"
        selected:pane.largeStudio;onTriggered:pane.studioEntry()
    }
    CreationStationEffectEventsRail {
        id:eventRail
        anchors.bottom:parent.bottom;anchors.left:parent.left;anchors.right:parent.right
        visible:pane.selectedModeId!=="interaction"&&pane.selectedModeId!=="light"
        height:visible?Math.min(22,Math.max(0,pane.height-rail.height-12)):0
        events:pane.effectEvents
        selectedEventId:pane.selectedEffectEventId
        onEventRequested:eventId=>pane.effectEventRequested(eventId)
    }
    property bool interactionRequested:false
    function focusCurrentLayer(){
        if(effectsStudioActive&&effectsDraft)effectsDraft.select(selectedModeId);
    }
    Timer {id:layerFocus;interval:0;onTriggered:pane.focusCurrentLayer()}
    onSelectedModeIdChanged:{
        if(selectedModeId==="interaction")interactionRequested=true;
        if(selectedModeId==="distortion")effectsStudioRequested();
        layerFocus.restart();
    }
    Component.onCompleted:{
        if(selectedModeId==="distortion"){effectsStudioRequested();layerFocus.restart();}
    }
    Item {
        objectName: "creationStationEffectSection_" + pane.selectedModeId
        anchors.top: rail.bottom
        anchors.topMargin: Math.min(8,Math.max(0,pane.height-rail.height-eventRail.height))
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: eventRail.top
        anchors.bottomMargin:Math.min(4,Math.max(0,pane.height-rail.height-eventRail.height-anchors.topMargin))
        Item {
            id:editor
            objectName:"creationStationEffectContent_"+pane.selectedModeId
            anchors.fill:parent
            readonly property string modeId:pane.selectedModeId
            readonly property string eventId:pane.selectedEffectEventId
            Loader {
                anchors.fill:parent
                active:pane.selectedModeId==="light"&&!!pane.lightDraft
                sourceComponent:CreationStationLightPane {
                    draft:pane.lightDraft;materialDraft:pane.materialDraft;canvasDraft:pane.canvasDraft
                }
            }
            Loader {
                anchors.fill:parent
                active:pane.selectedModeId==="wear"&&!pane.effectsStudioActive&&!!pane.wearDraft
                sourceComponent:CreationStationWearPane {
                    draft:pane.wearDraft;eventId:pane.selectedEffectEventId
                }
            }
            Item {
                anchors.fill:parent;visible:pane.selectedModeId==="interaction"
                Flickable {
                    id:interactionWork;objectName:"creationStationInteractionWorkspace"
                    anchors.fill:parent;anchors.rightMargin:interactionV.reservedExtent+3;anchors.bottomMargin:interactionH.reservedExtent+3
                    contentWidth:Math.max(width,510);contentHeight:Math.max(height,interactionLoader.item?.implicitHeight??345)
                    clip:true;boundsBehavior:Flickable.StopAtBounds;flickableDirection:Flickable.AutoFlickDirection
                    Loader {
                        id:interactionLoader;width:interactionWork.contentWidth;height:interactionWork.contentHeight
                        active:pane.interactionRequested||pane.selectedModeId==="interaction"
                        sourceComponent:CreationStationInteractionPane {}
                    }
                }
                NeonScrollBar {
                    id:interactionV;objectName:"creationStationInteractionVerticalScrollbar";flickable:interactionWork;geometryMode:"viewport"
                    x:interactionWork.x+interactionWork.width+3;y:interactionWork.y;height:interactionWork.height
                    visible:scrollable;preserveDragOffset:true;accountForContentOrigin:true;protectHandleDragFromAncestor:true;handleStyle:"star"
                }
                NeonScrollBar {
                    id:interactionH;objectName:"creationStationInteractionHorizontalScrollbar";flickable:interactionWork;orientation:Qt.Horizontal;geometryMode:"viewport"
                    x:interactionWork.x;y:interactionWork.y+interactionWork.height+3;width:interactionWork.width
                    visible:scrollable;preserveDragOffset:true;accountForContentOrigin:true;protectHandleDragFromAncestor:true
                }
            }
            Flickable {
                visible:pane.selectedModeId!=="interaction"&&pane.selectedModeId!=="light"&&(pane.selectedModeId!=="wear"||pane.effectsStudioActive)
                id:work
                objectName:"creationStationFxWorkspace"
                anchors.fill:parent
                anchors.rightMargin:pane.largeStudio?studioVertical.reservedExtent+3:0
                anchors.bottomMargin:pane.largeStudio?studioHorizontal.reservedExtent+3:0
                Connections {target:pane;function onLargeStudioChanged(){work.contentX=0;work.contentY=0}}
                contentWidth:Math.max(width,pane.largeStudio?840:520)
                contentHeight:Math.max(height,pane.effectsStudioActive?560:pane.largeStudio?444:108)
                clip:true;interactive:contentWidth>width||contentHeight>height
                boundsBehavior:Flickable.StopAtBounds
                flickableDirection:Flickable.AutoFlickDirection
                Row {
                    width:work.contentWidth;height:work.contentHeight;spacing:10
                    SectionFrame {
                        id:sourceCatalog
                        objectName:"creationStationFxCatalog"
                        width:Math.min(205,Math.max(155,Math.floor(parent.width*.25)))
                        height:parent.height;inset:3
                        fillColor:Colors.black;fillOpacity:.45
                        borderColor:Colors.white;borderOpacity:.35;borderWidth:1
                        GohuText {
                            id:sourceTitle
                            width:Math.max(0,parent.width-(fxHistory.visible?fxHistory.width+3:0));height:20
                            text:"CATALOG // "+pane.sources.length;elide:Text.ElideRight
                            font.pixelSize:9;color:Colors.white
                        }
                        CreationStationEditorHistoryButtons {
                            id:fxHistory;owner:pane.undoOwner;visible:!!pane.undoOwner;namePrefix:"creationStationFxHistory"
                            anchors.top:parent.top;anchors.right:parent.right;height:20
                        }
                        Row {
                            id:animationNameRow
                            objectName:pane.effectsStudioActive?"creationStationEffectsNameRow":"creationStationAnimationNameRow"
                            visible:pane.animationAuthoringActive&&!!pane.animationDraft||pane.effectsStudioActive&&!!pane.effectsDraft
                            anchors.top:sourceTitle.bottom;anchors.topMargin:2
                            anchors.left:parent.left;anchors.right:parent.right
                            height:visible?28:0;spacing:4
                            SurfaceFrame {
                                width:Math.max(0,parent.width-50);height:parent.height
                                fillColor:Colors.black;borderColor:Colors.cyan
                                PromptCompactInput {
                                    objectName:pane.effectsStudioActive?"creationStationEffectsName":"creationStationAnimationName"
                                    anchors.fill:parent;anchors.margins:4
                                    text:(pane.effectsStudioActive?pane.effectsDraft?.displayName:pane.animationDraft?.displayName)??""
                                    onActiveFocusChanged:{
                                        if(activeFocus&&pane.undoOwner){pane.nameHistoryOwner=pane.undoOwner;pane.nameHistoryOwner.beginHistoryGesture();}
                                        else if(pane.nameHistoryOwner){pane.nameHistoryOwner.endHistoryGesture();pane.nameHistoryOwner=null;}
                                    }
                                    onTextEdited:if(pane.undoOwner)pane.undoOwner.rename(text)
                                    color:Colors.white;font.pixelSize:11;useNativeCaret:false;maximumLength:96
                                    accessibleName:pane.effectsStudioActive?"Effects name":"Animation name"
                                }
                            }
                            SaveButton {
                                objectName:pane.effectsStudioActive?"creationStationEffectsSave":"creationStationAnimationSave"
                                saved:pane.effectsStudioActive?verifiedArchive(pane.archiveOwner,pane.effectsDraft?.sourceRef,pane.savedEffects,pane.archiveReady&&pane.effectsRevise&&!pane.effectsDraft?.dirty&&!pane.effectsDraft?.playing):verifiedArchive(pane.archiveOwner,pane.animationDraft?.sourceRef,pane.savedAnimations,pane.archiveReady&&pane.revise&&!pane.animationDraft?.dirty&&!pane.animationDraft?.playing)
                                width:46;height:parent.height;available:pane.effectsStudioActive?pane.maySaveEffects:pane.maySave;enabled:available
                                onSaveRequested:if(pane.effectsStudioActive)pane.saveEffects();else pane.saveAnimation()
                            }
                        }
                        GohuText {
                            anchors.top:sourceTitle.bottom;anchors.topMargin:2
                            anchors.left:parent.left;anchors.right:parent.right
                            visible:pane.sources.length===0
                            text:"NO VERIFIED REUSABLE "+pane.selectedModeId.toUpperCase()+" SOURCE YET"
                            color:Colors.cyan;font.pixelSize:9;wrapMode:Text.WordWrap
                        }
                        ListView {
                            id:sourceList
                            objectName:"creationStationFxCatalogList"
                            anchors.top:animationNameRow.visible?animationNameRow.bottom:sourceTitle.bottom;anchors.topMargin:2
                            anchors.left:parent.left;anchors.right:parent.right
                            anchors.rightMargin:sourceRail.reservedExtent+3
                            anchors.bottom:animationActions.visible?animationActions.top:parent.bottom
                            anchors.bottomMargin:animationActions.visible?2:0
                            model:pane.sources;clip:true;spacing:2
                            boundsBehavior:Flickable.StopAtBounds
                            delegate:CreationStationKeyboardModeButton {
                                required property var modelData
                                required property int index
                                objectName:"creationStationFxSource_"+modelData.id
                                width:sourceList.width;height:24
                                textOnly:true;bordered:false;labelFontSize:10
                                labelText:modelData.name
                                selected:pane.selectedSourceId===modelData.id
                                Accessible.name:modelData.name
                                activeFocusOnTab:visible&&enabled
                                onActiveFocusChanged:if(activeFocus)sourceList.positionViewAtIndex(index,ListView.Contain)
                                onTriggered:pane.chooseSource(modelData.id)
                                Keys.onReturnPressed:pane.chooseSource(modelData.id)
                                Keys.onSpacePressed:pane.chooseSource(modelData.id)
                                onWheel:wheel=>sourceRail.handleWheel(wheel)
                            }
                        }
                        CreationStationCatalogActions {
                            id:animationActions
                            objectName:pane.effectsStudioActive?"creationStationEffectsCatalogActions":"creationStationAnimationCatalogActions"
                            visible:pane.animationAuthoringActive||pane.effectsStudioActive;anchors.left:parent.left;anchors.right:parent.right
                            anchors.bottom:animationStatus.top;anchors.bottomMargin:2
                            actionPrefix:pane.effectsStudioActive?"creationStationEffectsCatalog":"creationStationAnimationCatalog"
                            fitLongCaptions:true
                            newCaption:(pane.effectsStudioActive?pane.effectsDraft?.dirty:pane.animationDraft?.dirty)?"Discard & New":"New"
                            addCaption:"Combine"
                            discardCaption:"Discard & Load"
                            newAvailable:!!(pane.effectsStudioActive?pane.effectsDraft:pane.animationDraft)&&!pane.archiveOwner?.busy
                            addAvailable:false
                            discardAvailable:pane.effectsStudioActive?(pane.archiveReady&&!!pane.selectedEffects&&!!pane.effectsDraft?.dirty&&!pane.effectsDraft?.playing):pane.archiveReady&&!!pane.selectedAnimation&&(pane.animationDraft?.dirty||pane.animationDraft?.displayName!==pane.animationDraft?.sourceName)&&!pane.animationDraft?.playing
                            loadAvailable:pane.effectsStudioActive?(pane.archiveReady&&!!pane.selectedEffects&&!pane.effectsDraft?.dirty&&!pane.effectsDraft?.playing):pane.archiveReady&&!!pane.selectedAnimation&&!pane.animationDraft?.dirty&&!pane.animationDraft?.playing&&pane.animationDraft?.displayName===pane.animationDraft?.sourceName
                            onNewRequested:{if(pane.effectsStudioActive){pane.effectsDraft.newDraft();pane.chooseSource("effects-studio")}else {pane.animationDraft.newDraft();pane.chooseSource("studio")}}
                            onDiscardRequested:if(pane.effectsStudioActive)pane.effectsOpenRequested(pane.selectedEffects.ref,"discard-load");else pane.animationOpenRequested(pane.selectedAnimation.ref,"discard-load")
                            onLoadRequested:if(pane.effectsStudioActive)pane.chooseSource("effects-asset:"+pane.selectedEffects.id);else pane.chooseSource("animation-asset:"+pane.selectedAnimation.id)
                        }
                        GohuText {
                            id:animationStatus
                            visible:pane.animationAuthoringActive||pane.effectsStudioActive
                            anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom
                            height:visible?23:0;wrapMode:Text.Wrap;maximumLineCount:2;elide:Text.ElideRight
                            text:pane.archiveOwner?.busy?"WORKING…":!pane.archiveReady?"ARCHIVE UNAVAILABLE":(pane.effectsStudioActive?pane.effectsCollision:pane.nameCollision)?"NAME EXISTS":(pane.effectsStudioActive?pane.effectsDraft?.notice:pane.animationDraft?.notice)??"LOCAL DRAFT"
                            color:Colors.cyan;font.pixelSize:9
                        }
                        NeonScrollBar {
                            id:sourceRail
                            objectName:"creationStationFxCatalogScrollbar"
                            flickable:sourceList;geometryMode:"viewport"
                            mountingParent:sourceCatalog
                            x:sourceCatalog.leftInset+sourceList.x+sourceList.width+3
                            y:sourceCatalog.topInset+sourceList.y;height:sourceList.height
                            preserveDragOffset:true;accountForContentOrigin:true;protectHandleDragFromAncestor:true
                            handleStyle:"star";railColor:Colors.cyan;handleColor:Colors.magenta
                            visible:scrollable
                        }
                    }
                    SectionFrame {
                        id:previewSection
                        objectName:"creationStationFxPreview"
                        width:parent.width-sourceCatalog.width-importSection.width-2*parent.spacing
                        height:parent.height;inset:5
                        fillColor:Colors.black;fillOpacity:.4;borderColor:Colors.white;borderOpacity:.35
                        Loader {
                            anchors.fill:parent
                            active:pane.studioActive&&!!pane.animationDraft
                            sourceComponent:CreationStationAnimationStudio {draft:pane.animationDraft;sourceId:pane.sourceAnimationActive?pane.selectedSourceId:"";eventId:pane.selectedEffectEventId;onCopyRequested:pane.copySourceAnimation()}
                        }
                        Loader {
                            anchors.fill:parent
                            active:pane.effectsStudioActive&&!!pane.effectsDraft
                            sourceComponent:CreationStationEffectsStudio {draft:pane.effectsDraft;eventId:pane.selectedEffectEventId}
                        }
                        GohuText {
                            id:previewTitle
                            visible:!pane.largeStudio
                            width:parent.width;height:13
                            text:"SOURCE PREVIEW // "+pane.selectedEffectEventId.toUpperCase()
                            font.pixelSize:9;color:Colors.white;elide:Text.ElideRight
                        }
                        GohuText {
                            id:sourceName
                            visible:!pane.largeStudio
                            anchors.top:previewTitle.bottom;anchors.topMargin:1
                            width:parent.width;height:12
                            text:pane.selectedSource?.source??"CHOOSE A VERIFIED SOURCE"
                            color:Colors.cyan;font.pixelSize:9;elide:Text.ElideRight
                        }
                        Item {
                            id:specimen
                            visible:!pane.largeStudio
                            anchors.top:sourceName.bottom;anchors.bottom:caption.top
                            anchors.left:parent.left;anchors.right:parent.right
                            Loader {
                                id:sampleLoader
                                anchors.fill:parent
                                sourceComponent:pane.selectedSourceId.startsWith("sound-")?soundSample:
                                    pane.selectedSourceId==="chassis"?chassisSample:
                                    pane.selectedSourceId==="hash"?hashSample:
                                    pane.selectedSourceId==="prism-border"?prismBorderSample:
                                    pane.selectedSourceId==="prism-text"?prismTextSample:
                                    pane.selectedSourceId==="hub-glint"?hubSample:null
                            }
                            Component {
                                id:soundSample
                                Item {
                                    readonly property string tone:pane.selectedSourceId==="sound-hover"?"hover":"press"
                                    readonly property var nativePolicy:SoundPolicy.events[tone]
                                    function resetPreview(){audition.active=false}
                                    Loader {
                                        id:audition;active:false;source:"CreationStationFxSoundPreview.qml"
                                        property string requestedTone:""
                                        onLoaded:if(requestedTone){item.audition(requestedTone);requestedTone=""}
                                    }
                                    GohuText {
                                        anchors.left:parent.left;anchors.verticalCenter:parent.verticalCenter
                                        width:Math.max(0,parent.width-play.width-4)
                                        text:audition.item?.outcome??("H7 // "+(parent.tone==="hover"?"40":"72")+"ms")
                                        font.pixelSize:9;color:Colors.white;elide:Text.ElideRight
                                    }
                                    ActionButton {
                                        id:play
                                        objectName:"creationStationFxSoundPlay"
                                        anchors.right:parent.right;anchors.verticalCenter:parent.verticalCenter
                                        width:60;height:22;label:"AUDITION";labelPixelSize:8
                                        onTriggered:{
                                            if(audition.item)audition.item.audition(parent.tone);
                                            else {audition.requestedTone=parent.tone;audition.active=true;}
                                        }
                                    }
                                }
                            }
                            Component {
                                id:chassisSample
                                Item {
                                    WindowPanelFrame {
                                        objectName:"creationStationFxChassisSpecimen"
                                        anchors.centerIn:parent
                                        width:Math.min(110,Math.max(0,parent.width-28));height:Math.min(35,Math.max(0,parent.height-12))
                                        fillColor:Colors.black;borderColor:Colors.cyan
                                        closeGlowSpread:VisualLanguage.chassisCloseSpread;closeGlowOpacity:VisualLanguage.chassisCloseOpacity
                                        wideGlowSpread:VisualLanguage.chassisWideSpread;wideGlowOpacity:VisualLanguage.chassisWideOpacity
                                    }
                                }
                            }
                            Component {
                                id:hashSample
                                Item {
                                    GohuText {
                                        id:hashLabel
                                        anchors.centerIn:parent
                                        text:"APOLLO //";color:Colors.white;font.pixelSize:16
                                    }
                                    TextHashGlow {
                                        objectName:"creationStationFxHashSpecimen"
                                        safeSource:hashLabel
                                        foregroundColor:hashLabel.color
                                    }
                                }
                            }
                            Component {
                                id:prismBorderSample
                                Item {
                                    Rectangle {
                                        anchors.centerIn:parent
                                        width:Math.min(110,Math.max(0,parent.width-28));height:Math.min(35,Math.max(0,parent.height-12))
                                        color:Colors.black;border.color:Colors.white
                                        PrismBorderGlow {objectName:"creationStationFxPrismBorderSpecimen";anchors.fill:parent}
                                    }
                                }
                            }
                            Component {
                                id:prismTextSample
                                Item {
                                    GohuText {
                                        id:prismLabel
                                        anchors.centerIn:parent
                                        text:"PRISM //";color:Colors.white;font.pixelSize:16
                                    }
                                    PrismTextGlow {objectName:"creationStationFxPrismTextSpecimen";labelItem:prismLabel}
                                }
                            }
                            Component {
                                id:hubSample
                                Item {
                                    function resetPreview(){localHub.menuOpen=false;localHub.stopOrnamentGlint()}
                                    Modules.ApolloHub {
                                        id:localHub
                                        objectName:"creationStationFxHubSpecimen"
                                        anchors.centerIn:parent
                                        width:implicitWidth;height:implicitHeight
                                        scale:Math.max(0,Math.min(1,parent.width/width,parent.height/height))
                                        // This unconnected specimen owns only its local menu flag.
                                        onToggleRequested:menuOpen=!menuOpen
                                    }
                                }
                            }
                        }
                        GohuText {
                            id:caption
                            visible:!pane.largeStudio
                            anchors.bottom:parent.bottom
                            width:parent.width;height:23
                            wrapMode:Text.Wrap;maximumLineCount:2;elide:Text.ElideRight
                            text:(pane.selectedSource?.detail??"NO EFFECT ASSIGNMENT")+" // PREVIEW ONLY"
                            font.pixelSize:9;color:Colors.cyan
                        }
                    }
                    SectionFrame {
                        id:importSection
                        objectName:"creationStationFxImport"
                        width:155;height:parent.height;inset:5
                        fillColor:Colors.black;fillOpacity:.4;borderColor:Colors.white;borderOpacity:.35
                        GohuText {
                            id:importTitle
                            width:parent.width;height:13
                            text:"IMPORT // "+pane.selectedModeId.toUpperCase()
                            font.pixelSize:9;color:Colors.white;elide:Text.ElideRight
                        }
                        GohuText {
                            objectName:"creationStationFxImportStatus"
                            anchors.top:importTitle.bottom;anchors.topMargin:3
                            anchors.left:parent.left;anchors.right:parent.right
                            text:pane.sourceAnimationActive?"SOURCE // Preview in Animation Studio. Source recipe preserved; edit copy only when exactly representable.":pane.effectsStudioActive?"NAMED EFFECTS // Save exact layer recipe and linked motion; sound arm is session-only. "+pane.importNotice:pane.studioActive?"CUSTOM ANIMATION // named Save/Load only; Combine requires explicit timeline semantics. "+pane.importNotice:pane.importNotice
                            color:Colors.cyan;font.pixelSize:10;wrapMode:Text.WordWrap
                        }
                    }
                }
            }

            NeonScrollBar {
                id:studioVertical
                objectName:"creationStationAnimationVerticalScrollbar"
                flickable:work;geometryMode:"viewport"
                x:work.x+work.width+3;y:work.y;height:work.height
                visible:pane.largeStudio&&scrollable
                preserveDragOffset:true;protectHandleDragFromAncestor:true
                accountForContentOrigin:true;handleStyle:"star"
            }
            NeonScrollBar {
                id:studioHorizontal
                objectName:"creationStationAnimationHorizontalScrollbar"
                flickable:work;orientation:Qt.Horizontal;geometryMode:"viewport"
                x:work.x;y:work.y+work.height+3;width:work.width
                visible:pane.largeStudio&&scrollable
                preserveDragOffset:true;protectHandleDragFromAncestor:true
                accountForContentOrigin:true;handleStyle:"bar"
            }
        }
    }
}
