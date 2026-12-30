import QtQuick
import Quickshell
import qs.components as Shared
import qs.services.sounds as Sounds
ShellRoot {
    id: root
    property int phase:0
    property int ticks:0
    property string requestId:""
    property var receipts:[]
    function check(ok,why) { if (!ok) throw Error(why); }
    // Real shared ActionButton owner and same FX adapter, no substitute player.
    Component {
        id: buttonFactory
        Shared.ActionButton {
            width:150;height:50;label:"SOUND WITNESS";eventFx:fx
            property alias adapter:fx
            Shared.ActionButtonEventFx {
                id:fx;target:parentButton;targetId:"sound-fixture"
                soundOwner:Sounds.SemanticSoundService
            }
            id:parentButton
        }
    }
    property var button:null
    Connections {
        target:Sounds.SemanticSoundService
        function onReceipt(id,event,state) { root.receipts=root.receipts.concat([{id:id,event:event,state:state}]); }
    }
    Timer {
        interval:100;repeat:true;running:true
        onTriggered: try {
            root.check(++root.ticks<32,"bounded timeout");
            const sound=Sounds.SemanticSoundService;
            if (root.phase===0) {
                root.button=buttonFactory.createObject(null);
                const fx=root.button.adapter;
                root.check(!sound.profile.enabled&&!sound.backendPresent,"default disabled");
                root.button.hoverEntered();
                root.check(!sound.busy && fx.lastSoundAdmission==="NOT REQUESTED","unapplied inactive");
                root.check(fx.apply({version:1,target:{scope:"action-button",id:"sound-fixture"},
                    effects:[{event:"hover",effect:"sound",recipe:{kind:"semantic-interface-feedback"}},
                        {event:"press",effect:"sound",recipe:{kind:"semantic-interface-feedback"}}]}),"explicit owner apply");
                // Signal emission isolates the existing native owner route.
                // Actual pointer press/hover independently exercised by QTest.
                root.button.hoverEntered();
                root.check(fx.lastSoundAdmission==="DISABLED"&&!sound.backendPresent,"disabled normal request respected");
                root.check(sound.replaceProfile({version:1,enabled:true,muted:false,gain:.2,
                    categories:{"interface-feedback":{muted:false,gain:1}}}),"explicit fixture enable");
                root.button.pressStateChanged(true);
                root.requestId=fx.lastSoundRequest;
                root.check(!!root.requestId&&sound.busy&&fx.lastSoundAdmission==="ACCEPTED","existing H7 request admitted");
                root.button.pressStateChanged(false);
                root.phase++;
            } else if(root.phase===1&&!sound.busy) {
                const end=root.receipts.filter(r=>r.id===root.requestId);
                root.check(end.length>0&&end.every(r=>r.event==="press"),"actual press receipt");
                const terminal=end[end.length-1].state;
                root.check(["BACKEND_ENDED","BACKEND_UNAVAILABLE","BACKEND_TIMEOUT"].includes(terminal),"honest output state");
                root.button.adapter.clear();
                root.button.hoverEntered();
                root.check(!sound.busy&&root.button.adapter.lastSoundAdmission==="NOT REQUESTED","clear no dispatch");
                console.info("EVENT_EFFECT_SOUND_NATIVE_PASS",terminal);
                Qt.quit();
            }
        } catch(error) { console.error("EVENT_EFFECT_SOUND_NATIVE_FAIL",error);Qt.exit(1); }
    }
}
