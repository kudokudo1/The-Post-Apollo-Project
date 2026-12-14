import QtQuick
import QtQuick.Window
import Quickshell
import "widgets" as Widgets
import "modules" as Modules
import "widgets/forest/ui2/SharedConversationOwner.js" as SharedOwner

// Actual Forest owner, existing preference helper, actual compact settings.
// CI-only disposable storage and deterministic inventory subprocess replies;
// no network, audio or Runtime host.
ShellRoot {
    id: fixture
    property bool restoring: Quickshell.env("CHERRY_PREFERENCE_RESTORE")==="1"
    property int phase:0
    property int ticks:0
    function check(ok,message){if(!ok)throw Error(message);}
    Widgets.ForestW {
        id:forest
        screen:Quickshell.screens[0]||null
        menuOpen:false
    }
    Modules.HyperVoice {
        id:cherry
        screen:forest.screen
        preferenceOwner:forest
    }
    property var compact:null
    property var owner:null
    property var observer:Object.freeze({id:"preference-ci-observer"})
    property int submits:0
    function prepareOwner(){
        const host={observe:e=>e===1,submit:()=>{fixture.submits++;return null;},
            attach:()=>false,stop:()=>false,withdraw:()=>true};
        owner=SharedOwner.createOwner(host,{ownerId:"preference-ci",sessionId:"preference-session",
            treeKey:"cherry",revision:1,model:"fixture:local"},
            v=>v===fixture.observer||v===fixture.compact,
            v=>v===fixture.compact?v.currentRevision():0);
        const sub=owner.client.subscribe(observer);
        const lease=owner.client.acquire(sub);
        return !!lease&&owner.start()&&owner.client.detach(sub);
    }
    function authorize(o,v,s){
        if(o!==owner||s!=="preference-session")return false;
        if(compact&&compact!==v)return false;
        compact=v;return true;
    }
    function attach(){
        return cherry.attachHeldPreviewOwner(owner,"preference-session",authorize,true);
    }
    function spoken(){
        return cherry.verifyHeldSpokenReplyPreference(owner,compact.viewLease,
            "preference-session",compact,1);
    }
    Timer {
        interval:100;repeat:true;running:true
        onTriggered:{
            try {
                if(++fixture.ticks>100)throw Error("bounded preference deadline");
                if(!forest.screen)return;
                const obs=forest.cherryPreferenceObservation;
                if(fixture.phase===0){
                    if(!obs||obs.actions.indexOf("FORM")<0)return;
                    fixture.check(cherry.toggle()&&cherry.requestVisiblePreviewMode(true),"open actual desktop MINI FOREST");
                    fixture.phase=10;return;
                }
                if(fixture.phase===10){
                    if(!cherry.heldPreviewMounted)return;
                    if(!obs||obs.actions.indexOf("FORM")<0)return;
                    fixture.check(fixture.prepareOwner()&&fixture.attach(),"observe actual desktop compact recipient");
                    fixture.check(!fixture.spoken(),"attachment alone grants no playback preference check");
                    compact.allowedActions=["TALK"];
                    fixture.check(fixture.spoken()===fixture.restoring,"actual desktop owner reads exact saved preference");
                    compact.allowedActions=[];
                    fixture.check(cherry.releaseHeldPreviewOwner(),"release held conversation before settings");
                    fixture.check(compact.setModelPopup(true)&&!forest.menuOpen&&!forest.modelPopupOpen,"independent mounted model popup");
                    fixture.phase=11;return;
                }
                if(fixture.phase===11){
                    if(!obs||!compact.settingsPanel.ready)return;
                    fixture.check(!forest.menuOpen&&!forest.modelPopupOpen
                        &&obs.inventoryStatus==="REACHABLE"&&obs.models.length===1
                        &&obs.models[0].name==="fixture:local"
                        &&compact.settingsPanel.modelNames.length===1
                        &&compact.settingsPanel.modelNames[0]==="fixture:local",
                        "first open obtains actual adapter inventory without opening Forest");
                    fixture.check(!compact.inputReady&&compact.allowedActions.length===0,"no conversation or audio grant");
                    fixture.check(compact.settingsModelEvidence&&compact.settingsModelEvidence.models[0].size_bytes===1024
                        &&compact.settingsModelScanAvailable,"actual shared B0 evidence and manual scan available");
                    forest.menuOpen=true;forest.modelPopupOpen=true;
                    fixture.phase=12;return;
                }
                if(fixture.phase===12){
                    if(!obs||!compact.settingsPanel.ready||!compact.settingsModelScanAvailable)return;
                    const full=forest.modelWorkspace,mini=compact.settingsPanel.modelWorkspace;
                    fixture.check(!!full&&!!mini&&full!==mini&&full.visible&&mini.visible,"two actual independent model workspace instances");
                    full.autoPreviewOpen=true;
                    fixture.check(!mini.autoPreviewOpen&&!mini.benchmarkReportsOpen,"full AUTO never changes Mini Forest");
                    mini.benchmarkReportsOpen=true;
                    fixture.check(full.autoPreviewOpen&&!full.benchmarkReportsOpen&&!mini.autoPreviewOpen,"mini BENCH never changes Forest");
                    forest.modelPopupOpen=false;forest.menuOpen=false;
                    fixture.check(!full.autoPreviewOpen&&mini.visible&&mini.benchmarkReportsOpen&&compact.modelPopupOpen,"closing full Forest leaves compact menu intact");
                    mini.benchmarkReportsOpen=false;
                    if(fixture.restoring){
                        fixture.check(obs.revision===1&&compact.settingsPanel.choice.form==="BIG"
                            &&compact.settingsPanel.choice.reasoning===2
                            &&compact.settingsPanel.spokenReplies===true
                            &&obs.trees.MAPLE.reasoning===3&&obs.actions.indexOf("SAVE")<0,
                            "fresh owner restored exact five-tree receipt");
                        console.info("CHERRY_NATIVE_PREFERENCE_RESTORE_PASS");stop();Qt.quit();return;
                    }
                    fixture.check(obs.revision===0&&obs.actions.indexOf("SAVE")<0,"no-write startup defaults");
                    const prior=compact.settingsPanel.capture();
                    // Existing Forest-side choice on a different Tree.
                    const levels=forest.selectedTreeReasoningSteps.slice();
                    levels[forest.preferenceKeys.indexOf("MAPLE")]=3;
                    forest.selectedTreeReasoningSteps=levels;
                    fixture.check(!compact.settingsPanel.request(prior,"FORM","BIG"),"Forest edit invalidates old Cherry observation");
                    fixture.phase=1;
                    return;
                }
                if(fixture.phase===1){
                    if(!compact.settingsPanel.ready)return;
                    const c=compact.settingsPanel.capture();
                    fixture.check(compact.settingsPanel.request(c,"SMALL","fixture:local"),"Cherry equipment routed to actual owner");
                    fixture.phase=15;return;
                }
                if(fixture.phase===15){
                    if(!compact.settingsPanel.ready)return;
                    fixture.check(forest.currentPreferences.CHERRY.small==="fixture:local"&&forest.currentPreferences.MAPLE.small==="","equipment remains Cherry-only");
                    fixture.check(compact.settingsPanel.request(compact.settingsPanel.capture(),"CLEAR_SMALL",null),"clear exact Cherry equipment");
                    fixture.phase=16;return;
                }
                if(fixture.phase===16){
                    if(!compact.settingsPanel.ready)return;
                    fixture.check(forest.currentPreferences.CHERRY.small===""&&forest.currentPreferences.MAPLE.small==="","clear only requested slot");
                    const c=compact.settingsPanel.capture();
                    fixture.check(compact.settingsPanel.request(c,"FORM","BIG"),"Cherry form routed to actual owner");
                    fixture.check(forest.currentPreferences.CHERRY.form==="BIG"&&forest.currentPreferences.MAPLE.reasoning===3,"same live Forest state");
                    fixture.phase=2;return;
                }
                if(fixture.phase===2){
                    if(!compact.settingsPanel.ready)return;
                    fixture.check(compact.setCoffeeExpanded(true)&&compact.preferenceScope==="COFFEE","Coffee expands in CHAT");
                    fixture.check(compact.settingsPanel.request(compact.settingsPanel.capture(),"REASONING",2),"Cherry reasoning routed");
                    fixture.phase=25;return;
                }
                if(fixture.phase===25){
                    if(!compact.settingsPanel.ready)return;
                    fixture.check(!compact.settingsPanel.spokenReplies,"default spoken replies off");
                    const before=forest.cherryPreferenceObservation;
                    fixture.check(!forest.verifyCherrySpokenReplyPreference(before,before.revision,()=>true),"off suppresses playback preference");
                    fixture.check(compact.settingsPanel.request(compact.settingsPanel.capture(),"SPOKEN_REPLIES",true),"explicit spoken preference routed");
                    fixture.check(!compact.inputReady&&compact.allowedActions.length===0,"preference is not audio grant");
                    fixture.phase=26;return;
                }
                if(fixture.phase===26){
                    if(!compact.settingsPanel.ready)return;
                    const current=forest.cherryPreferenceObservation;
                    fixture.check(compact.setCoffeeExpanded(false),"close Coffee for read-only check");
                    const verify=(o,r,t)=>o===current&&r===current.revision&&t==="CHERRY"&&compact.surface==="CHAT";
                    fixture.check(forest.verifyCherrySpokenReplyPreference(current,current.revision,verify),"exact current choice outside SETTINGS");
                    fixture.check(fixture.attach(),"attach held desktop view for preference check");
                    compact.allowedActions=["TALK"];
                    fixture.check(fixture.spoken(),"actual desktop verifier consumes current unsaved choice");
                    fixture.check(!forest.verifyCherrySpokenReplyPreference(JSON.parse(JSON.stringify(current)),current.revision,verify)
                        && !forest.verifyCherrySpokenReplyPreference(current,current.revision+1,verify)
                        && !forest.verifyCherrySpokenReplyPreference(current,current.revision,()=>false)
                        && !forest.verifyCherrySpokenReplyPreference(current,current.revision,()=>1)
                        && !forest.verifyCherrySpokenReplyPreference(current,current.revision,()=>{throw Error("revoked");}),
                        "copied stale denied nonboolean and throwing verifier refused");
                    fixture.check(!forest.verifyCherrySpokenReplyPreference(current,current.revision,()=>{
                        forest.cherrySpokenReplies=false;return true;
                    }),"reentrant preference revocation refused");
                    fixture.check(!forest.verifyCherrySpokenReplyPreference(current,current.revision,()=>true),"old observation refused");
                    fixture.check(!fixture.spoken(),"desktop preference check suppressed after revocation");
                    compact.allowedActions=[];
                    fixture.check(cherry.releaseHeldPreviewOwner()&&fixture.submits===0&&!cherry.tomographVoiceBusy,
                        "held checks never submit or start audio");
                    fixture.check(compact.setCoffeeExpanded(true),"return to Coffee");
                    fixture.phase=27;return;
                }
                if(fixture.phase===27){
                    if(!compact.settingsPanel.ready)return;
                    fixture.check(!compact.settingsPanel.spokenReplies,"revoked choice visible");
                    fixture.check(compact.settingsPanel.request(compact.settingsPanel.capture(),"SPOKEN_REPLIES",true),"explicitly restore chosen preference");
                    fixture.phase=3;return;
                }
                if(fixture.phase===3){
                    if(!compact.settingsPanel.ready)return;
                    fixture.check(forest.cherryPreferenceObservation.revision===0,"no implicit save");
                    fixture.check(compact.setModelPopup(true),"open MODELS for save");
                    fixture.phase=35;return;
                }
                if(fixture.phase===35){
                    if(!compact.settingsPanel.ready)return;
                    fixture.check(compact.settingsPanel.request(compact.settingsPanel.capture(),"SAVE",null),"explicit save routed");
                    fixture.phase=4;return;
                }
                if(fixture.phase===4){
                    if(!obs||obs.revision!==1||!compact.settingsPanel.ready)return;
                    fixture.check(obs.trees.CHERRY.form==="BIG"&&obs.trees.CHERRY.reasoning===2
                        &&obs.trees.CHERRY.spokenReplies===true
                        &&obs.trees.MAPLE.reasoning===3&&obs.actions.indexOf("SAVE")<0,"validated save receipt");
                    console.info("CHERRY_NATIVE_PREFERENCE_SAVE_PASS");stop();Qt.quit();
                }
            }catch(e){console.error("CHERRY_NATIVE_PREFERENCE_FAIL "+e.message);stop();Qt.exit(1);}
        }
    }
}
