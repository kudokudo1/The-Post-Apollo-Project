import QtQuick
import QtQuick.Window
import Quickshell
import "widgets/forest/ui2" as UI

// Actual compact panel and actual recipient adapter. The endpoint is a
// deterministic held fixture, not ForestW storage or a provider.
ShellRoot {
    id: fixture
    property bool failed:false
    property bool hostAllowed:true
    property int writes:0
    property int loads:0
    property int saves:0
    property int scans:0
    property int manualScans:0
    property int clears:0
    property int spokenChanges:0
    property var trees: ({
        CHERRY:{small:"",big:"",form:"AUTO",reasoning:0,spokenReplies:false},
        MAPLE:{small:"",big:"",form:"AUTO",reasoning:3},
        BRISTLECONE_PINE:{small:"",big:"",form:"AUTO",reasoning:0},
        CEDAR:{small:"",big:"",form:"AUTO",reasoning:0},
        MACINTOSH:{small:"",big:"",form:"AUTO",reasoning:0}
    })
    function check(ok,msg) {
        if(!ok){failed=true;console.error("CHERRY_PREFERENCE_BINDING_FAIL "+msg);}
    }
    function snapshot(revision,actions) {
        return Object.freeze({revision:revision,trees:JSON.parse(JSON.stringify(trees)),
            inventoryStatus:"REACHABLE",models:[{name:"fixture:model"}],actions:actions});
    }
    QtObject {
        id: endpoint
        property var cherryPreferenceObservation:null
        readonly property var cherryModelEvidence:Object.freeze({inventoryStatus:"REACHABLE",inventoryScanning:false,models:[{name:"fixture:model",size_bytes:1024}],residencyStatus:"OBSERVED",residencyScanning:false,lastObservedLocalTime:"fixture",residentModels:["fixture:model"],records:[{model:"fixture:model",size_bytes_reported:1024,vram_bytes_reported:512,context_length_reported:2048}],lastScannedModel:"",lastModelScanResult:""})
        function requestCherryModelScan(name,verify) { if(!verify()||["","fixture:model"].indexOf(name)<0)return false;fixture.manualScans++;return true; }
        function refreshLocalModelEvidence() { fixture.scans++; return true; }
        function verifyCherryPreference(obs,revision,tree,action,verify) {
            return !!obs && obs===cherryPreferenceObservation && obs.revision===revision
                && tree==="CHERRY" && obs.actions.indexOf(action)>=0
                && verify(obs,revision,tree,action)===true;
        }
        function requestCherryPreference(obs,revision,action,value,verify) {
            if(!verifyCherryPreference(obs,revision,"CHERRY",action,verify))return false;
            if(action==="LOAD" && value===null) {
                fixture.loads++;
                cherryPreferenceObservation=fixture.snapshot(2,["FORM","REASONING","SMALL"]);
                return true;
            }
            if(action==="FORM" && value==="BIG") {
                const next=JSON.parse(JSON.stringify(fixture.trees));
                next.CHERRY.form=value;fixture.trees=next;fixture.writes++;
                cherryPreferenceObservation=fixture.snapshot(2,["FORM","SAVE"]);
                return true;
            }
            if(action==="CLEAR_SMALL" && value===null){
                const next=JSON.parse(JSON.stringify(fixture.trees));next.CHERRY.small="";fixture.trees=next;fixture.clears++;
                cherryPreferenceObservation=fixture.snapshot(2,["FORM","REASONING","SMALL","CLEAR_SMALL","CLEAR_BIG"]);return true;
            }
            if(action==="SPOKEN_REPLIES" && typeof value==="boolean") {
                const next=JSON.parse(JSON.stringify(fixture.trees));
                next.CHERRY.spokenReplies=value;fixture.trees=next;fixture.spokenChanges++;
                cherryPreferenceObservation=fixture.snapshot(3,["FORM","SPOKEN_REPLIES"]);
                return true;
            }
            if(action==="SAVE" && value===null) {
                fixture.saves++;
                cherryPreferenceObservation=null;
                return true;
            }
            return false;
        }
    }
    Window {
        width:540;height:440;visible:true
        UI.CherryCompactSurface {id:compact;anchors.fill:parent}
    }
    UI.CherryPreferenceBinding {
        id:mount
        owner:endpoint
        surfaceView:compact
        hostActive:fixture.hostAllowed
        verifyRecipient:(o,v)=>o===endpoint&&v===compact&&fixture.hostAllowed
    }
    Timer {
        interval:200;running:true;repeat:false
        onTriggered:{
            endpoint.cherryPreferenceObservation=fixture.snapshot(0,["LOAD"]);
            fixture.check(!compact.settingsObservation&&!compact.settingsPanel.capture()&&fixture.scans===0,"outside settings held; no scan");
            const originalParent=compact.settingsPanel.parent;
            fixture.check(compact.setModelPopup(true)&&compact.surface==="CHAT"&&compact.preferenceScope==="MODELS"&&compact.settingsPanel.ready,"explicit model popup observed");
            fixture.check(fixture.scans===1&&compact.settingsPanel.parent===originalParent,"first open scans once without moving settings panel");
            const unloaded=compact.settingsPanel.capture();
            fixture.check(!compact.settingsPanel.request(unloaded,"FORM","BIG"),"unloaded edit refused");
            fixture.check(compact.settingsPanel.request(unloaded,"LOAD",null)&&fixture.loads===1,"explicit load routed");
            const before=compact.settingsPanel.capture();
            fixture.check(before&&before.revision===2&&!mount.request(unloaded.observation,0,"LOAD",null),"old ticket refused");
            fixture.check(!compact.settingsAllowedActions.includes("REASONING")
                &&!mount.verify(before.observation,2,"CHERRY","REASONING")
                &&!compact.settingsPanel.request(before,"REASONING",3),"popup scope cannot request reasoning");
            fixture.check(compact.setModelPopup(false)&&compact.surface==="CHAT"&&!compact.settingsObservation
                &&!mount.request(before.observation,2,"FORM","BIG"),"close retires popup recipient");
            fixture.check(compact.setModelPopup(true)&&compact.settingsPanel.ready
                &&compact.settingsPanel.capture().observation!==before.observation,"reopen issues fresh ticket");
            fixture.check(fixture.scans===2&&compact.settingsPanel.parent===originalParent,"reopen refreshes independently");
            fixture.check(compact.settingsModelEvidence===endpoint.cherryModelEvidence&&compact.settingsModelScanAvailable,"shared read-only evidence exposed to exact recipient");
            fixture.check(mount.requestModelScan("fixture:model")&&mount.requestModelScan("")&&!mount.requestModelScan("unknown")&&fixture.manualScans===2,"manual and individual read-only scans");
            const reopened=compact.settingsPanel.capture();
            fixture.check(compact.selectSurface("VOICE")&&!compact.settingsModelEvidence&&!compact.settingsModelScanAvailable&&!mount.requestModelScan("")&&!compact.modelPopupOpen&&!compact.settingsObservation
                &&!mount.request(reopened.observation,2,"FORM","BIG"),"mode change retires popup ticket");
            fixture.check(compact.selectSurface("SETTINGS")&&!compact.settingsPanel.ready&&!compact.preferenceScope,"empty settings has no preference scope");
            fixture.check(compact.selectSurface("CHAT")&&compact.setCoffeeExpanded(true)&&compact.settingsPanel.ready
                &&compact.preferenceScope==="COFFEE"&&compact.settingsAllowedActions.includes("REASONING")
                &&!compact.settingsAllowedActions.includes("FORM"),"independent Coffee scope");
            fixture.check(fixture.scans===2,"voice, settings and coffee never scan");
            const coffee=compact.settingsPanel.capture();
            fixture.check(!mount.request(coffee.observation,2,"FORM","BIG")&&compact.setModelPopup(true)
                &&!compact.coffeeExpanded&&!mount.request(coffee.observation,2,"REASONING",3),"model popup retires Coffee ticket");
            fixture.check(compact.settingsPanel.ready,"model popup obtains fresh ticket");
            fixture.check(fixture.scans===3,"one refresh on third popup opening");
            const after=compact.settingsPanel.capture();
            fixture.check(after&&after.observation!==before.observation
                && !mount.request(before.observation,2,"FORM","BIG"),"same owner snapshot cannot replay old recipient");
            fixture.check(compact.settingsPanel.request(after,"FORM","BIG")&&fixture.writes===1
                && compact.settingsPanel.choice.form==="BIG"&&fixture.trees.MAPLE.reasoning===3,"shared edit reflected without save");
            fixture.check(fixture.saves===0&&!mount.request(after.observation,2,"FORM","BIG"),"no autosave and stale edit refused");
            const dirty=compact.settingsPanel.capture();
            fixture.hostAllowed=false;
            fixture.check(!compact.settingsPanel.ready&&!mount.request(dirty.observation,2,"SAVE",null),"host revocation retires recipient");
            fixture.hostAllowed=true;
            fixture.check(fixture.scans===3,"host changes and observation updates do not repeat scan");
            const fresh=compact.settingsPanel.capture();
            fixture.check(fresh&&fresh.observation!==dirty.observation,"fresh scope after revocation");
            fixture.check(compact.settingsPanel.request(fresh,"SAVE",null)&&fixture.saves===1
                && !compact.settingsPanel.ready,"explicit save and busy observation retirement");
            endpoint.cherryPreferenceObservation=fixture.snapshot(3,["FORM","SPOKEN_REPLIES"]);
            fixture.check(compact.settingsPanel.ready&&!compact.settingsPanel.request(compact.settingsPanel.capture(),"SPOKEN_REPLIES",true)
                && !mount.verify(compact.settingsObservation,3,"CHERRY","SPOKEN_REPLIES")
                && !compact.inputReady&&compact.allowedActions.length===0,"no audio grant");
            const modelTicket=compact.settingsPanel.capture();
            fixture.check(compact.setVoicePopup(true)&&!compact.modelPopupOpen
                &&compact.preferenceScope==="VOICE"&&compact.settingsPanel.ready
                &&compact.settingsAllowedActions.length===1&&compact.settingsAllowedActions[0]==="SPOKEN_REPLIES"
                &&fixture.scans===3&&fixture.spokenChanges===0
                &&!mount.request(modelTicket.observation,3,"FORM","BIG"),"voice menu isolates scope and never scans or writes on open");
            const voiceTicket=compact.settingsPanel.capture();
            fixture.check(compact.settingsPanel.request(voiceTicket,"SPOKEN_REPLIES",true)
                &&fixture.spokenChanges===1&&compact.settingsPanel.spokenReplies
                &&!compact.inputReady&&compact.allowedActions.length===0,"voice setting is not audio grant");
            fixture.check(compact.selectSurface("VOICE")&&!compact.voicePopupOpen&&!compact.settingsObservation
                &&!mount.request(voiceTicket.observation,3,"SPOKEN_REPLIES",false),"surface change retires voice ticket");
            fixture.check(compact.setVoicePopup(true)&&compact.settingsPanel.spokenReplies
                &&compact.settingsPanel.request(compact.settingsPanel.capture(),"SPOKEN_REPLIES",false)
                &&fixture.spokenChanges===2&&fixture.scans===3,"VOICE uses the same preference owner");
            compact.visible=false;
            fixture.check(!compact.settingsObservation&&!compact.settingsPanel.ready&&!compact.voicePopupOpen,"hidden recipient retired");
            if(!fixture.failed)console.info("CHERRY_PREFERENCE_BINDING_PASS");
            Qt.quit();
        }
    }
}
