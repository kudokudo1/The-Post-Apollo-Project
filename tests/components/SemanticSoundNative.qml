import QtQuick
import Quickshell
import qs.services.sounds

ShellRoot {
    id: root
    property string first: ""
    property string second: ""
    property var observed: []
    function check(ok,message) { if (!ok) throw Error(message); }
    Connections {
        target: SemanticSoundService
        function onReceipt(id,event,state) {
            root.observed=root.observed.concat([{id:id,event:event,state:state}]);
        }
    }
    Timer {
        running: true; repeat:true; interval:100
        property int phase:0; property int ticks:0
        onTriggered: try {
            root.check(++ticks<35,"bounded service timed out");
            const sound=SemanticSoundService;
            if (phase===0) {
                root.check(!sound.profile.enabled && !sound.backendPresent && !sound.busy,"disabled means no backend");
                root.check(sound.request("press")==="" && sound.lastAdmission==="DISABLED","normal feedback disabled");
                root.check(sound.preview("success")==="" && sound.lastAdmission==="UNSUPPORTED_EVENT","no false success cue");
                root.first=sound.preview("press");
                root.check(!!root.first && sound.busy && sound.lastOutcome==="REQUESTED","explicit preview request only");
                root.check(sound.preview("hover")==="" && sound.lastAdmission==="BUSY","no overlap");
                const muted={version:1,enabled:false,muted:false,gain:.3,categories:{"interface-feedback":{muted:true,gain:1}}};
                root.check(sound.replaceProfile(muted),"profile validated");
                root.check(!sound.busy && root.observed.some(r=>r.id===root.first && r.state==="CANCELLED"),"mute cancels before backend load");
                root.check(sound.preview("hover")==="" && sound.lastAdmission==="MUTED","category mute overrides explicit preview");
                phase++;
            } else if (phase===1 && ticks>=5) {
                root.check(!sound.backendPresent,"cancelled preview never loaded");
                const enabled={version:1,enabled:true,muted:false,gain:.2,categories:{"interface-feedback":{muted:false,gain:.5}}};
                root.check(sound.replaceProfile(enabled),"deliberate test enable");
                root.second=sound.request("hover");
                root.check(!!root.second && sound.lastOutcome==="REQUESTED","normal request now admitted");
                phase++;
            } else if (phase===2 && !sound.busy) {
                const rows=root.observed.filter(r=>r.id===root.second);
                const end=rows[rows.length-1]?.state;
                root.check(["BACKEND_ENDED","BACKEND_UNAVAILABLE","BACKEND_TIMEOUT"].includes(end),"honest terminal backend state");
                if (end==="BACKEND_ENDED") root.check(rows.some(r=>r.state==="BACKEND_STARTED"),"end requires backend start witness");
                console.info("SEMANTIC_SOUND_NATIVE_RECEIPT",end);
                root.check(sound.replaceProfile({version:1,enabled:false,muted:false,gain:.18,categories:{"interface-feedback":{muted:false,gain:1}}}),"disable feedback");
                phase++;
            } else if (phase===3 && !sound.backendPresent) {
                root.check(!sound.busy && !sound.profile.enabled,"backend reclaimed when disabled");
                console.info("SEMANTIC_SOUND_NATIVE_PASS");
                Qt.quit();
            }
        } catch(error) { console.error("SEMANTIC_SOUND_NATIVE_FAIL",error); Qt.exit(1); }
    }
}
