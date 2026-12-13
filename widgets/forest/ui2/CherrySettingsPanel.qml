import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../../../components" as Shared
import "../.." as ForestWidgets
import "../../../services/forest/ForestPreferencePolicy.js" as Preferences
import "../../../services/forest/ForestModelFormPolicy.js" as Forms

// Presentation only. Use the one existing Forest preference owner/store.
// No private settings file, inventory scan, model load or audio start here.
Item {
    id:root
    property bool coffeeExpanded:false
    // Optional visual mount only. Preference custody remains in this panel.
    property Item reasoningRailHost:null
    signal reasoningSettingsRequested()
    property bool modelMenuVisible:true
    property bool generalSettingsVisible:true
    onModelMenuVisibleChanged: if(scroll)scroll.contentY=0
    onGeneralSettingsVisibleChanged: { if(!generalSettingsVisible)coffeeExpanded=false; }
    property bool modelMenuCloseEnabled:false
    signal modelMenuCloseRequested()
    property double presentationEpoch:0
    property var observation:null
    property bool observationCurrent:false
    property var verifyObservation:null
    property var trees:null
    property double revision:-1
    property string inventoryStatus:"NOT_CHECKED"
    property var models:[]
    property bool spokenReplies:false
    property var allowedActions:[]
    // Independent audio-owner observation, not Forest model preferences.
    property var voiceEngineObservation:null
    property var voiceEngineSelector:null
    property double voiceEngineGeneration:0
    readonly property bool voiceEngineKnown: !!voiceEngineObservation
        && ["espeak","piper"].indexOf(voiceEngineObservation.engine)>=0
        && typeof voiceEngineObservation.selectable==="boolean"
    readonly property bool voiceEngineReady: visible&&generalSettingsVisible&&voiceEngineKnown
        && voiceEngineObservation.selectable===true&&typeof voiceEngineSelector==="function"
    onVisibleChanged: { voiceEngineGeneration++; if(!visible)coffeeExpanded=false; }
    onVoiceEngineObservationChanged: voiceEngineGeneration++
    onVoiceEngineSelectorChanged: voiceEngineGeneration++
    function captureVoiceEngine(){
        if(!voiceEngineReady)return null;
        return Object.freeze({observation:voiceEngineObservation,generation:voiceEngineGeneration,
            engine:voiceEngineObservation.engine,selector:voiceEngineSelector});
    }
    function requestVoiceEngine(c,engine){
        if(!c||!voiceEngineReady||c.generation!==voiceEngineGeneration
            ||c.observation!==voiceEngineObservation||c.engine!==voiceEngineObservation.engine
            ||c.selector!==voiceEngineSelector||["espeak","piper"].indexOf(engine)<0
            ||engine===c.engine)return false;
        try{return c.selector(c.observation,engine)===true;}catch(_){return false;}
    }
    readonly property var checkedTrees:Preferences.normalizeTrees(trees)
    readonly property var choice:checkedTrees?checkedTrees.CHERRY:null
    readonly property bool ready:visible&&observationCurrent&&!!observation&&!!choice
        &&Number.isSafeInteger(revision)&&revision>=0
    readonly property var modelNames:inventoryStatus==="REACHABLE"&&Array.isArray(models)&&models.length<=512
        ? models.filter(row=>row&&Forms.installed(inventoryStatus,models,row.name)).map(row=>row.name):[]
    // Describe the current owner's offered actions, not inferred success.
    readonly property string persistenceNotice: !ready ? "SETTINGS NOT CURRENT"
        : allowedActions.indexOf("LOAD")>=0 ? "LOAD REQUIRED // READ EXISTING PREFERENCES"
        : allowedActions.indexOf("SAVE")>=0 ? "REV "+revision+" // SAVE AVAILABLE"
        : "REV "+revision+" // NO SAVE OFFERED"
    readonly property string inventoryNotice: !ready ? ""
        : inventoryStatus!=="REACHABLE" ? "MODEL INVENTORY UNAVAILABLE // FOREST: SCAN ALL"
        : modelNames.length===0 ? "NO INSTALLED MODELS IN CURRENT INVENTORY"
        : modelNames.length+" INSTALLED MODEL"+(modelNames.length===1?"":"S")+" // FOREST INVENTORY"
    signal preferenceRequested(var observation,double revision,string action,var value)
    function capture(){
        if(!ready)return null;
        return Object.freeze({observation:observation,revision:revision,epoch:presentationEpoch,tree:JSON.stringify(choice),
            spoken:spokenReplies});
    }
    function request(c,action,value){
        if(!c||!ready||c.epoch!==presentationEpoch||c.observation!==observation||c.revision!==revision
            ||c.tree!==JSON.stringify(choice)||c.spoken!==spokenReplies
            ||allowedActions.indexOf(action)<0||typeof verifyObservation!=="function")return false;
        let ok=false;
        try{ok=verifyObservation(c.observation,c.revision,"CHERRY",action)===true;}catch(_){}
        if(!ok||!ready||c.epoch!==presentationEpoch||allowedActions.indexOf(action)<0||c.observation!==observation||c.revision!==revision
            ||c.tree!==JSON.stringify(choice)||c.spoken!==spokenReplies)return false;
        if(action==="FORM"){if(!Forms.validForm(value))return false;}
        else if(action==="REASONING"){if(!Number.isInteger(value)||value<0||value>3)return false;}
        else if(action==="SMALL"||action==="BIG"){
            if(!Forms.installed(inventoryStatus,models,value))return false;
        }else if(action==="SPOKEN_REPLIES"){if(typeof value!=="boolean")return false;}
        else if(action==="SAVE"||action==="LOAD"){if(value!==null)return false;}
        else return false;
        preferenceRequested(c.observation,c.revision,action,value);return true;
    }
    Flickable {
        id:scroll
        anchors.fill:parent
        contentWidth:width
        contentHeight:settings.implicitHeight
        clip:true
        ColumnLayout {
            id:settings
            width:scroll.width
            spacing:6
            ForestWidgets.ForestModelMenu {
                id:modelMenu
                objectName:"cherrySharedModelMenu"
                visible:root.modelMenuVisible
                Layout.fillWidth:true
                Layout.preferredHeight:headerItem.height+modelControls.implicitHeight+14
                closeEnabled:root.modelMenuCloseEnabled
                preferenceLabel:!root.ready?"OFF"
                    :root.allowedActions.indexOf("LOAD")>=0?"LOAD"
                    :root.allowedActions.indexOf("SAVE")>=0?"SAVE":"HELD"
                preferenceColor:root.ready&&root.allowedActions.indexOf("SAVE")>=0?Shared.Colors.yellow:Shared.Colors.cyan
                preferenceEnabled:root.ready&&["LOAD","SAVE"].indexOf(preferenceLabel)>=0
                preferenceAccessibleName:"Load or save acknowledged Forest model preferences"
                scanLabel:"SCAN OFF"
                scanEnabled:false
                property var capturedPreference:null
                property string capturedAction:""
                onPreferencePressed:{
                    capturedPreference=root.capture();
                    capturedAction=preferenceLabel;
                }
                onPreferenceCanceled:{capturedPreference=null;capturedAction="";}
                onPreferenceRequested:{
                    root.request(capturedPreference,capturedAction,null);
                    capturedPreference=null;capturedAction="";
                }
                onCloseRequested:root.modelMenuCloseRequested()
                onVisibleChanged:if(!visible){capturedPreference=null;capturedAction="";}
                ColumnLayout {
                    id:modelControls
                    anchors.top:modelMenu.headerItem.bottom
                    anchors.topMargin:7
                    anchors.left:parent.left
                    anchors.right:parent.right
                    anchors.leftMargin:7
                    anchors.rightMargin:7
                    spacing:6
                    Shared.GohuText {
                        Layout.fillWidth:true
                        text:root.ready?"CHERRY // MODEL PREFERENCES":"SETTINGS OWNER OFFLINE"
                        color:root.ready?Shared.Colors.cyan:Shared.Colors.orange
                        wrapMode:Text.WordWrap
                    }
                    Shared.GohuText {
                        objectName:"cherryPreferenceStatus"
                        Layout.fillWidth:true
                        text:root.persistenceNotice
                        color:root.ready&&root.allowedActions.indexOf("SAVE")>=0?Shared.Colors.orange:Shared.Colors.cyan
                        wrapMode:Text.WordWrap
                    }
                    Shared.GohuText {
                        objectName:"cherryInventoryStatus"
                        Layout.fillWidth:true
                        visible:root.ready
                        text:root.inventoryNotice
                        color:root.inventoryStatus==="REACHABLE"&&root.modelNames.length>0?Shared.Colors.cyan:Shared.Colors.orange
                        wrapMode:Text.WordWrap
                    }
                    Shared.ForestModelEquipmentSlots {
                        objectName:"cherryModelEquipmentSlots"
                        Layout.fillWidth:true
                        Layout.preferredHeight:37
                        equipment:root.choice
                        smallLabel:root.choice?Forms.slotLabel(root.choice,"small",root.inventoryStatus,root.models):"HELD"
                        bigLabel:root.choice?Forms.slotLabel(root.choice,"big",root.inventoryStatus,root.models):"HELD"
                        // The compact preference owner does not offer clear-slot authority.
                    }
                    ListView {
                        id:inventoryList
                        objectName:"cherrySharedInventory"
                        Layout.fillWidth:true
                        Layout.preferredHeight:Math.min(260,contentHeight)
                        visible:root.modelNames.length>0
                        model:root.modelNames
                        spacing:5
                        clip:true
                        boundsBehavior:Flickable.StopAtBounds
                        delegate:Shared.ForestModelInventoryCard {
                            id:entry
                            required property string modelData
                            modelName:modelData
                            width:inventoryList.width
                            selectedModelName:root.choice?Forms.selectedModel(root.choice,root.inventoryStatus,root.models):""
                            equipment:root.choice
                            // Compact owner does not expose P0 metrics or scanning.
                            canEquipSmall:root.ready&&root.allowedActions.indexOf("SMALL")>=0
                            canEquipBig:root.ready&&root.allowedActions.indexOf("BIG")>=0
                            captureContext:()=>root.capture()
                            onEquipRequested:(slot,name,context)=>root.request(context,slot.toUpperCase(),name)
                            Connections {
                                target:root
                                function onObservationChanged(){entry.invalidateGestures();}
                                function onObservationCurrentChanged(){entry.invalidateGestures();}
                                function onRevisionChanged(){entry.invalidateGestures();}
                                function onPresentationEpochChanged(){entry.invalidateGestures();}
                                function onTreesChanged(){entry.invalidateGestures();}
                                function onSpokenRepliesChanged(){entry.invalidateGestures();}
                                function onAllowedActionsChanged(){entry.invalidateGestures();}
                                function onVerifyObservationChanged(){entry.invalidateGestures();}
                                function onModelsChanged(){entry.invalidateGestures();}
                                function onInventoryStatusChanged(){entry.invalidateGestures();}
                                function onVisibleChanged(){entry.invalidateGestures();}
                            }
                        }
                    }
                    Shared.GohuText {text:"MODEL FORM";color:Shared.Colors.magenta}
                    Shared.ForestModelFormRow {
                        id:formRow
                        Layout.fillWidth:true
                        Layout.preferredHeight:20
                        selectedForm:root.choice?root.choice.form:""
                        targetKey:root.ready&&root.allowedActions.indexOf("FORM")>=0?"cherry-model-form":""
                        captureContext:()=>root.capture()
                        commitContext:(captured,form)=>root.request(captured,"FORM",form)
                        Connections {
                            target:root
                            function onObservationChanged(){formRow.invalidateGestures();}
                            function onObservationCurrentChanged(){formRow.invalidateGestures();}
                            function onRevisionChanged(){formRow.invalidateGestures();}
                            function onPresentationEpochChanged(){formRow.invalidateGestures();}
                            function onTreesChanged(){formRow.invalidateGestures();}
                            function onSpokenRepliesChanged(){formRow.invalidateGestures();}
                            function onAllowedActionsChanged(){formRow.invalidateGestures();}
                            function onVerifyObservationChanged(){formRow.invalidateGestures();}
                            function onVisibleChanged(){formRow.invalidateGestures();}
                        }
                    }
                }
            }
            Shared.GohuText {
                visible:root.generalSettingsVisible&&!root.reasoningRailHost
                text:"REASONING";color:Shared.Colors.magenta
            }
            Item {
                id:internalReasoningHost
                visible:root.generalSettingsVisible&&!root.reasoningRailHost
                Layout.alignment:Qt.AlignRight
                Layout.preferredWidth:46
                Layout.preferredHeight:220
            }
            Shared.ActionButton {
                property var captured:null
                Layout.fillWidth:true
                Layout.preferredHeight:32
                visible:root.generalSettingsVisible
                label:"SPOKEN REPLIES // "+(root.spokenReplies?"ON":"OFF")
                accentColor:Shared.Colors.magenta
                available:root.ready&&root.allowedActions.indexOf("SPOKEN_REPLIES")>=0
                onPressStateChanged:p=>{if(p)captured=root.capture();}
                onLeftClicked:{root.request(captured,"SPOKEN_REPLIES",!root.spokenReplies);captured=null;}
            }
            Flow {
                Layout.fillWidth:true
                spacing:4
                visible:root.generalSettingsVisible
                // One acknowledged engine toggle beside the other footer actions.
                Shared.ActionButton {
                    objectName:"cherryVoiceEngineToggle"
                    property var captured:null
                    width:136
                    height:30
                    label:!root.voiceEngineKnown?"VOICE // OFFLINE"
                        :root.voiceEngineObservation.engine==="piper"?"PIPER // FORTUNE":"ESPEAK NG"
                    accentColor:Shared.Colors.cyan
                    available:root.voiceEngineReady
                    Accessible.name:"Switch local voice engine"
                    Accessible.description:!root.voiceEngineKnown?"Voice owner unavailable"
                        :!root.voiceEngineReady?"Voice engine locked":"Current session only; switch to the other engine"
                    onPressStateChanged:p=>{if(p)captured=root.captureVoiceEngine();}
                    onLeftClicked:{
                        if(captured)root.requestVoiceEngine(captured,captured.engine==="piper"?"espeak":"piper");
                        captured=null;
                    }
                }

            }
            Shared.GohuText {
                Layout.fillWidth:true
                visible:root.generalSettingsVisible
                text:"PREFERENCES ONLY // NO MODEL OR AUDIO ACTIVATION"
                color:Shared.Colors.orange
                wrapMode:Text.WordWrap
            }
        }
    }
    ForestWidgets.ForestReasoningRail {
        id:coffeeRail
        objectName:"cherryReasoningRail"
        parent:root.reasoningRailHost || internalReasoningHost
        anchors.fill:parent
        menuOpen:root.reasoningRailHost ? root.reasoningRailHost.visible : root.visible
        reasoningRailExpanded:root.coffeeExpanded
        selectionEnabled:root.generalSettingsVisible&&root.ready&&root.allowedActions.indexOf("REASONING")>=0
        selectedReasoningStep:root.choice?root.choice.reasoning:0
        interactionMode:"preview-release"
        onExpandedRequested:expanded=>{
            if(expanded&&(!root.visible||!root.generalSettingsVisible)){
                root.reasoningSettingsRequested();
                if(!root.visible||!root.generalSettingsVisible)return;
            }
            root.coffeeExpanded=expanded;
        }
        onChooseTreeReasoningStep:step=>root.request(root.capture(),"REASONING",step)
        Connections {
            target:root
            function onObservationChanged(){coffeeRail.invalidateReasoningGesture();}
            function onObservationCurrentChanged(){coffeeRail.invalidateReasoningGesture();}
            function onRevisionChanged(){coffeeRail.invalidateReasoningGesture();}
            function onPresentationEpochChanged(){coffeeRail.invalidateReasoningGesture();}
            function onTreesChanged(){coffeeRail.invalidateReasoningGesture();}
            function onSpokenRepliesChanged(){coffeeRail.invalidateReasoningGesture();}
            function onAllowedActionsChanged(){coffeeRail.invalidateReasoningGesture();}
            function onVerifyObservationChanged(){coffeeRail.invalidateReasoningGesture();}
            function onVisibleChanged(){coffeeRail.invalidateReasoningGesture();}
        }
    }
}
