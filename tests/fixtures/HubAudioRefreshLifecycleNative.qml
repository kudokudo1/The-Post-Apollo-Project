import QtQuick
import QtQuick.Window
import QtTest
import Quickshell
import "services/audio" as Audio
import "services/hub" as Hub
import "widgets/hub" as Views
ShellRoot {
    Audio.ApplicationAudioService {id:owner}
    Hub.ApolloHubAudioStreamGate {id:gate;audioOwner:owner}
    Window {
        id:witness;width:370;height:270;visible:true
        Views.ApolloHubAudioStreams {id:view;anchors.fill:parent;streamGate:gate}
        TestEvent{id:pointer}
        property int phase:0
        property int ticks:0
        property int step:0
        property int admitted:0
        property var originalInputs:null
        property int mutations:0
        readonly property var outcomes:["success","failure","failure","success","failure","failure","failure","success"]
        readonly property var generations:[1,1,1,2,2,2,2,3]
        Connections {target:owner;function onMutationIssued(kind,indexes,value){witness.mutations++}}
        function find(p,name,seen=[]) {
            if(!p||seen.includes(p))return null;seen.push(p);if(p.objectName===name)return p;
            for(const c of p.children??[]){const result=find(c,name,seen);if(result)return result;}return null;
        }
        function check(value,message){if(!value)throw Error(message)}
        Timer {
            interval:120;repeat:true;running:true
            onTriggered:try {
                if (++witness.ticks>160) throw Error("fixture timeout step "+witness.step+" phase "+witness.phase);
                const key=witness.find(view,"hubAudioRefreshStreams");
                const art=key?witness.find(key,"repeatLoadingOuroborosArtwork"):null;
                if (!key||!art)return;
                if(witness.phase===0){
                    witness.check(art.phase==="idle"&&art.filledTailCount===0,"initial hollow owner receipt");
                    witness.phase=1;return;
                }
                if(witness.phase===1){
                    witness.originalInputs=owner.sinkInputs;
                    witness.check(pointer.mouseClick(key,key.width/2,key.height/2,Qt.LeftButton,Qt.NoModifier,0),"actual refresh pointer");
                    witness.check(gate.busy&&owner.loading&&art.phase==="running"&&art.filledTailCount===0&&!key.available,"admitted exact loading owner");
                    witness.check(!owner.refresh()&&!gate.refresh(),"duplicate read refused");
                    witness.admitted=owner.discoverySerial;witness.phase=2;return;
                }
                if(witness.phase===2){
                    if(gate.busy) {
                        witness.check(art.phase==="running"&&art.filledTailCount===0&&owner.discoverySerial===witness.admitted,"no fabricated progress or extra scan");
                        return;
                    }
                    const outcome=witness.outcomes[witness.step];
                    witness.check(gate.refreshLifecycle.phase===outcome&&art.phase===outcome,"exact settled receipt "+witness.step+" got "+gate.refreshLifecycle.phase+" error "+owner.errorText);
                    witness.check(owner.observationGeneration===witness.generations[witness.step],"unsettled/invalid output advanced generation");
                    witness.check(art.filledTailCount===(outcome==="success"?6:0)&&!art.animationActive,"terminal visual agrees with receipt");
                    if(outcome==="failure")witness.check(owner.sinkInputs===witness.originalInputs&&owner.errorText,"failed read overwrote prior evidence");
                    else witness.check(!owner.errorText,"valid [] or exact rows failed");
                    witness.check(witness.mutations===0,"read created audio mutation");
                    if(++witness.step===witness.outcomes.length){console.info("HUB_AUDIO_REFRESH_LIFECYCLE_PASS");Qt.exit(0);return;}
                    witness.phase=1;
                }
            }catch(e){console.error("HUB_AUDIO_REFRESH_LIFECYCLE_FAIL",String(e),e.stack);Qt.exit(1);}
        }
    }
}
