import QtQuick
import QtTest
import Quickshell
import Quickshell.Io
import qs.services.time
import "widgets"

// Exact native journal/draft owner, but all storage is seeded into a
// disposable, network-isolated XDG tree before mounting the actual pane.
ShellRoot {
    id:fixture
    readonly property string mode:Quickshell.env("PA_ANGEL_RECOVERY_TEST")
    property bool seeded:false
    property int phase:0
    property int ticks:0
    TestEvent{id:pointer}
    function need(ok,msg){if(!ok)throw Error(msg)}
    function find(item,name){
        if(!item)return null
        if(item.objectName===name)return item
        for(const child of item.children??[]){const found=find(child,name);if(found)return found}
        return null
    }
    Process {
        id:seed
        running:["recoverable","already-saved","conflict"].includes(fixture.mode)
        command:["/usr/bin/python3","-I","-B","-c","import json,os,sys,pathlib\np=pathlib.Path(sys.argv[1]).resolve(); x=pathlib.Path(os.environ['XDG_DATA_HOME']).resolve(); assert p==x or x in p.parents\np.mkdir(parents=True,exist_ok=True)\nmode=sys.argv[2]; before='Fixture original note'; after='Fixture recovered note'; note=before if mode=='recoverable' else after if mode=='already-saved' else 'Fixture external edit'\nrow=dict(id='a1',digits='347',observedAtMs=1793802120002,displayTime='3:47 PM',zoneId='UTC',utcOffsetMinutes=0,displayCalibrationMs=0,captureMode='manual',errMarked=False,note=note)\n(p/'angel-observations-v1.json').write_text(json.dumps(dict(version=1,nextId=2,observations=[row]))+'\\n')\n(p/'angel-note-draft-v1.json').write_text(json.dumps(dict(version=1,draft=dict(id='a1',digits='347',observedAtMs=1793802120002,stagedAtMs=1793802120003,before=before,after=after)))+'\\n')\n(p/'fixture-original-journal.json').write_bytes((p/'angel-observations-v1.json').read_bytes()); (p/'fixture-original-draft.json').write_bytes((p/'angel-note-draft-v1.json').read_bytes())",Quickshell.dataDir,fixture.mode]
        onExited:(code,status)=>{
            if(code!==0||status!==0){console.error("ANGEL_RETRY_NATIVE_FAIL seed");Qt.exit(1);return}
            fixture.seeded=true
        }
    }
    Window {
        width:420;height:720;visible:fixture.seeded
        Loader{id:scene;anchors.fill:parent;active:fixture.seeded;sourceComponent:AngelPane{currentEpochMs:Date.now()}}
    }
    Timer {
        interval:150;repeat:true;running:true
        onTriggered:{
            try{
                fixture.need(++fixture.ticks<60,"timeout "+fixture.phase)
                if(!fixture.seeded||!scene.item)return
                const button=fixture.find(scene.item,"angelRecoveryRetryButton")
                const check=fixture.find(scene.item,"angelRecoveryCheckDisk")
                if(!button||!check||(fixture.phase<2&&!button.visible))return
                const store=AngelObservationsStore
                if(fixture.phase===0){
                    if(store.storageState!=="ready"||store.draftState!=="ready")return
                    fixture.need(store.noteDraftDisposition===fixture.mode&&store.total===1,"exact durable fixture")
                    const retry=fixture.mode==="recoverable"
                    fixture.need(button.retryArtwork===retry&&!!fixture.find(button,"resetOuroborosArtwork")===retry,
                        "C10 only genuine recoverable Retry")
                    fixture.need(button.label===(fixture.mode==="already-saved"?"CLEAR":"RETRY")&&button.showLabel===!retry,
                        "CLEAR and conflict retain text")
                    fixture.need(!store.recoveryDiskChecked&&!button.available,"initial load not a fresh disk check")
                    const original=store.observations[0].note
                    pointer.mouseClick(button,button.width/2,button.height/2,Qt.LeftButton,Qt.NoModifier,0)
                    fixture.need(store.writePhase===""&&store.draftState==="ready"&&store.observations[0].note===original,
                        "pre-check pointer cannot write or clear")
                    fixture.need(pointer.mouseClick(check,check.width/2,check.height/2,Qt.LeftButton,Qt.NoModifier,0),"actual CHECK DISK pointer")
                    fixture.phase++;return
                }
                if(fixture.phase===1){
                    if(store.storageState!=="ready"||!store.recoveryDiskChecked)return
                    if(fixture.mode==="conflict"){
                        fixture.need(!button.available&&!button.retryArtwork&&button.showLabel,"conflicting draft still blocked")
                        pointer.mouseClick(button,button.width/2,button.height/2,Qt.LeftButton,Qt.NoModifier,0)
                        fixture.need(store.writePhase===""&&store.draftState==="ready"&&store.observations[0].note==="Fixture external edit",
                            "conflict remains untouched")
                        console.info("ANGEL_RETRY_NATIVE_PASS",fixture.mode);Qt.exit(0);return
                    }
                    fixture.need(button.available,"explicit fresh disk check admits exact existing action")
                    fixture.need(pointer.mouseClick(button,button.width/2,button.height/2,Qt.LeftButton,Qt.NoModifier,0),"actual authorized pointer")
                    fixture.phase++;return
                }
                if(store.draftState!=="empty"||store.writePhase!=="")return
                fixture.need(store.total===1&&store.observations[0].id==="a1"&&store.observations[0].note==="Fixture recovered note",
                    "same observation note, draft cleared only after exact owner receipt")
                console.info("ANGEL_RETRY_NATIVE_PASS",fixture.mode);Qt.exit(0)
            }catch(e){console.error("ANGEL_RETRY_NATIVE_FAIL",e,e.stack);Qt.exit(1)}
        }
    }
}
