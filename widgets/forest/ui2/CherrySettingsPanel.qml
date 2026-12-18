import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../../../components" as Shared
import "../.." as ForestWidgets
import "../../../services/forest/ForestPreferencePolicy.js" as Preferences
import "../../../services/forest/ForestModelFormPolicy.js" as Forms
import "../../../services/forest/ForestInventoryPolicy.js" as InventoryPolicy
import "../../../services/forest/ForestResidencyPolicy.js" as ResidencyPolicy

// Presentation only. Use the one existing Forest preference owner/store.
// No private settings file, inventory scan, model load or audio start here.
Item {
    id:root
    property bool coffeeExpanded:false
    // Optional visual mount only. Preference custody remains in this panel.
    property Item reasoningRailHost:null
    signal reasoningExpansionRequested(bool expanded)
    property bool reasoningScopeActive:false
    property string engineSurface:""
    onEngineSurfaceChanged: voiceEngineGeneration++
    readonly property var modelWorkspace:modelMenu
    property bool modelMenuVisible:true
    property bool generalSettingsVisible:true
    onModelMenuVisibleChanged: {
        if(scroll)scroll.contentY=0;
        // The shared workspace resets its own list and submenus on close.
    }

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
    property var modelEvidence:null
    property bool modelScanAvailable:false
    signal modelScanRequested(string name)
    property bool spokenReplies:false
    property var allowedActions:[]
    // Independent audio-owner observation, not Forest model preferences.
    property var voiceEngineObservation:null
    property var voiceEngineSelector:null
    property double voiceEngineGeneration:0
    readonly property bool voiceEngineKnown: !!voiceEngineObservation
        && ["espeak","piper","kokoro"].indexOf(voiceEngineObservation.engine)>=0
        && typeof voiceEngineObservation.selectable==="boolean"
    readonly property bool voiceEngineReady: visible&&(engineSurface==="CHAT"||engineSurface==="VOICE")&&voiceEngineKnown
        && voiceEngineObservation.selectable===true&&typeof voiceEngineSelector==="function"
    onVisibleChanged: voiceEngineGeneration++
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
            ||c.selector!==voiceEngineSelector||["espeak","piper","kokoro"].indexOf(engine)<0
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
        }else if(action==="CLEAR_SMALL"||action==="CLEAR_BIG"){if(value!==null)return false;}
        else if(action==="SPOKEN_REPLIES"){if(typeof value!=="boolean")return false;}
        else if(action==="SAVE"||action==="LOAD"){if(value!==null)return false;}
        else return false;
        preferenceRequested(c.observation,c.revision,action,value);return true;
    }
    // The workspace consumes the same shape as the original full Forest.
    // These are display projections, never direct access to its service objects.
    QtObject {
        id: compactInventory
        readonly property string status:root.modelEvidence?root.modelEvidence.inventoryStatus:root.inventoryStatus
        readonly property bool scanning:!!root.modelEvidence&&root.modelEvidence.inventoryScanning
        readonly property var models:root.modelEvidence?root.modelEvidence.models:root.models
        readonly property int modelCount:models.length
    }
    QtObject {
        id: compactResidency
        readonly property string status:root.modelEvidence?root.modelEvidence.residencyStatus:"NOT_CHECKED"
        readonly property bool scanning:!!root.modelEvidence&&root.modelEvidence.residencyScanning
        readonly property string lastObservedLocalTime:root.modelEvidence?root.modelEvidence.lastObservedLocalTime:""
        readonly property var records:root.modelEvidence?root.modelEvidence.records:[]
        readonly property var models:root.modelEvidence?root.modelEvidence.residentModels:[]
    }
    QtObject {
        id: compactPreferences
        readonly property bool busy:!root.ready
        readonly property var committed:root.observation
    }
    QtObject {
        id: compactModelOwner
        readonly property bool menuOpen:root.visible
        readonly property bool visible:root.visible
        readonly property bool modelPopupOpen:root.modelMenuVisible
        readonly property bool fixtureOnly:false
        readonly property int selectedTreeIndex:0
        readonly property var selectedTreeEquipment:root.choice?[root.choice]:[]
        readonly property var selectedTreeReasoningSteps:root.choice?[root.choice.reasoning]:[]
        readonly property var selectedEquipment:root.choice
        readonly property string selectedModelForm:root.choice?root.choice.form:""
        readonly property string selectedLocalModel:Forms.selectedModel(selectedEquipment,compactInventory.status,compactInventory.models)
        readonly property var modelDiskComparison:InventoryPolicy.diskComparison(compactInventory.status,compactInventory.models)
        readonly property var selectedModelProfile:ResidencyPolicy.modelProfile(compactResidency.status,compactResidency.records,selectedLocalModel)
        readonly property string lastScannedModel:root.modelEvidence?root.modelEvidence.lastScannedModel:""
        readonly property string lastModelScanResult:root.modelEvidence?root.modelEvidence.lastModelScanResult:""
        readonly property var activeTree:({identityColor:Shared.Colors.white,
            gradientAccentColor:"#EE76B2",gradientTopRight:false,
            spiritualIdleGlowColor:Shared.Colors.magenta,iconIdleGlowColor:Shared.Colors.magenta})
        function chooseModelForm(form){return root.request(root.capture(),"FORM",form);}
        function clearLocalModel(slot){
            return ["small","big"].indexOf(slot)>=0&&root.request(root.capture(),"CLEAR_"+slot.toUpperCase(),null);
        }
        function scanModel(name){
            if(root.modelScanAvailable&&root.modelMenuVisible&&Forms.installed(compactInventory.status,compactInventory.models,name))
                root.modelScanRequested(name);
        }
    }
    Flickable {
        id:scroll
        anchors.fill:parent
        contentWidth:width
        contentHeight:root.generalSettingsVisible?settings.implicitHeight:height
        interactive:root.generalSettingsVisible
        boundsBehavior:Flickable.StopAtBounds
        clip:true
        ColumnLayout {
            id:settings
            width:scroll.width
            spacing:6
            ForestWidgets.ForestModelWorkspace {
                id:modelMenu
                owner:compactModelOwner
                localInventory:compactInventory
                modelResidency:compactResidency
                preferenceStore:compactPreferences
                inventoryObjectName:"cherrySharedInventory"
                equipmentObjectName:"cherryModelEquipmentSlots"
                formAllowed:root.ready&&root.allowedActions.indexOf("FORM")>=0
                equipSmallAllowed:root.ready&&root.allowedActions.indexOf("SMALL")>=0
                equipBigAllowed:root.ready&&root.allowedActions.indexOf("BIG")>=0
                clearOffered:root.allowedActions.indexOf("CLEAR_SMALL")>=0&&root.allowedActions.indexOf("CLEAR_BIG")>=0
                clearAllowed:root.ready&&clearOffered
                individualScanAllowed:root.modelScanAvailable
                capturePreferenceContext:()=>root.capture()
                commitPreferenceContext:(c,a,v)=>root.request(c,a,v)
                preferenceEpoch:root.observation
                objectName:"cherrySharedModelMenu"
                visible:root.modelMenuVisible
                Layout.fillWidth:true
                Layout.preferredHeight:root.generalSettingsVisible?Math.min(360,Math.max(120,scroll.height)):scroll.height
                closeEnabled:root.modelMenuCloseEnabled
                preferenceLabel:!root.ready?"OFF"
                    :root.allowedActions.indexOf("LOAD")>=0?"LOAD"
                    :root.allowedActions.indexOf("SAVE")>=0?"SAVE":"HELD"
                preferenceColor:root.ready&&root.allowedActions.indexOf("SAVE")>=0?Shared.Colors.yellow:Shared.Colors.cyan
                preferenceEnabled:root.ready&&["LOAD","SAVE"].indexOf(preferenceLabel)>=0
                preferenceAccessibleName:"Load or save acknowledged Forest model preferences"
                scanLabel:compactInventory.scanning||compactResidency.scanning?"...":root.modelScanAvailable?"SCAN ALL":"SCAN OFF"
                scanEnabled:root.modelScanAvailable
                onScanRequested:if(root.modelMenuVisible&&root.modelScanAvailable)root.modelScanRequested("")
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
        selectionEnabled:root.reasoningScopeActive&&root.ready&&root.allowedActions.indexOf("REASONING")>=0
        selectedReasoningStep:root.choice?root.choice.reasoning:0
        interactionMode:"preview-release"
        onExpandedRequested:expanded=>root.reasoningExpansionRequested(expanded)
        onChooseTreeReasoningStep:step=>{
            if(root.reasoningScopeActive)root.request(root.capture(),"REASONING",step);
        }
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
