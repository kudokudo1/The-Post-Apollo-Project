import QtQuick
import QtQuick.Window
import Quickshell
import "widgets" as Widgets
import "widgets/forest/ui2" as UI

// Actual Forest owner, existing preference helper, actual compact settings.
// CI-only disposable storage; no inventory refresh or audio/Runtime host.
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
    Window {
        width:540;height:440;visible:true
        UI.CherryCompactSurface {id:compact;anchors.fill:parent}
    }
    UI.CherryPreferenceBinding {
        id:mount
        owner:forest
        surfaceView:compact
        hostActive:true
        verifyRecipient:(o,v)=>o===forest&&v===compact&&v.visible&&v.surface==="SETTINGS"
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
                    fixture.check(compact.selectSurface("SETTINGS")&&compact.settingsPanel.ready,"actual mounted settings");
                    fixture.check(!compact.inputReady&&compact.allowedActions.length===0,"no conversation or audio grant");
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
                    fixture.check(!mount.request(prior.observation,prior.revision,"FORM","BIG"),"Forest edit invalidates old Cherry observation");
                    fixture.phase=1;
                    return;
                }
                if(fixture.phase===1){
                    if(!compact.settingsPanel.ready)return;
                    const c=compact.settingsPanel.capture();
                    fixture.check(compact.settingsPanel.request(c,"FORM","BIG"),"Cherry form routed to actual owner");
                    fixture.check(forest.currentPreferences.CHERRY.form==="BIG"&&forest.currentPreferences.MAPLE.reasoning===3,"same live Forest state");
                    fixture.phase=2;return;
                }
                if(fixture.phase===2){
                    if(!compact.settingsPanel.ready)return;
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
                    fixture.check(compact.selectSurface("CHAT"),"leave settings for read-only check");
                    const verify=(o,r,t)=>o===current&&r===current.revision&&t==="CHERRY"&&compact.surface==="CHAT";
                    fixture.check(forest.verifyCherrySpokenReplyPreference(current,current.revision,verify),"exact current choice outside SETTINGS");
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
                    fixture.check(compact.selectSurface("SETTINGS"),"return to settings");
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
