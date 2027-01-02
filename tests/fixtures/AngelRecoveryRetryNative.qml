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
    property bool blockReady:false
    property string retryPhases:""
    property string diskPhases:""
    Connections { target:fixture.seeded ? AngelObservationsStore.recoveryDiskLifecycle : null;function onPhaseChanged(){fixture.diskPhases += ":" + AngelObservationsStore.recoveryDiskLifecycle.phase} }
    Connections { target:fixture.seeded ? AngelObservationsStore.noteRetryLifecycle : null; function onPhaseChanged(){fixture.retryPhases += ":" + AngelObservationsStore.noteRetryLifecycle.phase} }
    Process { id:blockWrite; onExited:(code,status)=>{ if(code!==0||status!==0){console.error("ANGEL_RETRY_NATIVE_FAIL block fixture");Qt.exit(1);}else fixture.blockReady=true; } }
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
        running:["recoverable","already-saved","conflict","write-failure","disk-missing"].includes(fixture.mode)
        command:["/usr/bin/python3","-I","-B","-c","import json,os,sys,pathlib\np=pathlib.Path(sys.argv[1]).resolve(); x=pathlib.Path(os.environ['XDG_DATA_HOME']).resolve(); assert p==x or x in p.parents\np.mkdir(parents=True,exist_ok=True)\nmode=sys.argv[2]; before='Fixture original note'; after='Fixture recovered note'; note=before if mode in ('recoverable','write-failure','disk-missing') else after if mode=='already-saved' else 'Fixture external edit'\nrow=dict(id='a1',digits='347',observedAtMs=1793802120002,displayTime='3:47 PM',zoneId='UTC',utcOffsetMinutes=0,displayCalibrationMs=0,captureMode='manual',errMarked=False,note=note)\n(p/'angel-observations-v1.json').write_text(json.dumps(dict(version=1,nextId=2,observations=[row]))+'\\n')\n(p/'angel-note-draft-v1.json').write_text(json.dumps(dict(version=1,draft=dict(id='a1',digits='347',observedAtMs=1793802120002,stagedAtMs=1793802120003,before=before,after=after)))+'\\n')\n(p/'fixture-original-journal.json').write_bytes((p/'angel-observations-v1.json').read_bytes()); (p/'fixture-original-draft.json').write_bytes((p/'angel-note-draft-v1.json').read_bytes())",Quickshell.dataDir,fixture.mode]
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
                    fixture.need(store.noteDraftDisposition===((fixture.mode==="write-failure"||fixture.mode==="disk-missing")?"recoverable":fixture.mode)&&store.total===1,"exact durable fixture")
                    const retry=fixture.mode==="recoverable"||fixture.mode==="write-failure"||fixture.mode==="disk-missing"
                    fixture.need(button.retryArtwork===retry&&!!fixture.find(button,"repeatLoadingOuroborosArtwork")===retry
                        && store.noteRetryLifecycle.phase==="idle",
                        "lifecycle C10 only genuine recoverable Retry")
                    fixture.need(button.label===(fixture.mode==="already-saved"?"CLEAR":"RETRY")&&button.showLabel===!retry,
                        "CLEAR and conflict retain text")
                    fixture.need(!store.recoveryDiskChecked&&!button.available,"initial load not a fresh disk check")
                    const original=store.observations[0].note
                    pointer.mouseClick(button,button.width/2,button.height/2,Qt.LeftButton,Qt.NoModifier,0)
                    fixture.need(store.writePhase===""&&store.draftState==="ready"&&store.observations[0].note===original,
                        "pre-check pointer cannot write or clear")
                    fixture.need(store.recoveryDiskLifecycle.phase==="idle"&&fixture.find(check,"repeatLoadingOuroborosArtwork")?.phase==="idle","initial load does not indicate verified check")
                    if(fixture.mode==="disk-missing"&&!fixture.blockReady){
                        if(!blockWrite.running)blockWrite.exec(["/usr/bin/python3","-I","-B","-c","import os,pathlib,sys; p=pathlib.Path(sys.argv[1]).resolve(); root=pathlib.Path(os.environ['XDG_DATA_HOME']).resolve(); assert root in p.parents and p.name=='angel-observations-v1.json' and p.is_file(); p.rename(p.with_name('fixture-blocked-original-journal.json'))",store.storagePath]);
                        return;
                    }
                    fixture.need(pointer.mouseClick(check,check.width/2,check.height/2,Qt.LeftButton,Qt.NoModifier,0),"actual CHECK DISK pointer")
                    fixture.need(fixture.diskPhases.includes(":running"),"actual Check Disk request begins read lifecycle")
                    if(store.recoveryDiskLifecycle.phase==="running"){
                        fixture.need(!check.available&&!store.recoveryDiskChecked,"in-flight fresh check does not arm writer")
                        pointer.mouseClick(check,check.width/2,check.height/2,Qt.LeftButton,Qt.NoModifier,0)
                        fixture.need(store.recoveryDiskLifecycle.generation===1,"duplicate check refused")
                    }
                    fixture.phase++;return
                }
                if(fixture.phase===1){
                    if(store.recoveryCheckPending)return;
                    if(fixture.mode==="disk-missing"){
                        fixture.need(store.recoveryDiskLifecycle.phase==="failure"&&!store.recoveryDiskChecked&&!button.available
                            &&store.noteDraft.id==="a1"&&store.writePhase==="", "missing actual journal refuses fresh check authority; draft intact")
                        console.info("ANGEL_RETRY_NATIVE_PASS",fixture.mode);Qt.exit(0);return
                    }
                    if(store.storageState!=="ready"||!store.recoveryDiskChecked)return
                    fixture.need(store.recoveryDiskLifecycle.phase==="success"&&fixture.find(check,"repeatLoadingOuroborosArtwork")?.filledTailCount===6,"actual validated FileView check receipt only")
                    if(fixture.mode==="conflict"){
                        fixture.need(!button.available&&!button.retryArtwork&&button.showLabel,"conflicting draft still blocked")
                        pointer.mouseClick(button,button.width/2,button.height/2,Qt.LeftButton,Qt.NoModifier,0)
                        fixture.need(store.writePhase===""&&store.draftState==="ready"&&store.observations[0].note==="Fixture external edit",
                            "conflict remains untouched")
                        console.info("ANGEL_RETRY_NATIVE_PASS",fixture.mode);Qt.exit(0);return
                    }
                    fixture.need(button.available,"explicit fresh disk check admits exact existing action")
                    if(fixture.mode==="write-failure"&&!fixture.blockReady){
                        if(!blockWrite.running)blockWrite.exec(["/usr/bin/python3","-I","-B","-c","import os,pathlib,sys; p=pathlib.Path(sys.argv[1]).resolve(); root=pathlib.Path(os.environ['XDG_DATA_HOME']).resolve(); assert root in p.parents and p.name=='angel-observations-v1.json' and p.is_file(); p.rename(p.with_name('fixture-blocked-original-journal.json')); p.mkdir()",store.storagePath]);
                        return;
                    }
                    fixture.need(pointer.mouseClick(button,button.width/2,button.height/2,Qt.LeftButton,Qt.NoModifier,0),"actual authorized pointer")
                    if(fixture.mode==="recoverable"||fixture.mode==="write-failure") {
                        fixture.need(fixture.retryPhases.includes(":running"),"actual accepted exact retry armed lifecycle");
                        if(store.noteRetryLifecycle.phase==="running")fixture.need(fixture.find(button,"repeatLoadingOuroborosArtwork")?.phase==="running"&&!button.available,"actual running artwork and duplicate lock");
                    } else fixture.need(store.noteRetryLifecycle.phase==="idle","CLEAR is not retry lifecycle");
                    fixture.phase++;return
                }
                if(fixture.mode==="write-failure"){
                    if(store.noteRetryLifecycle.phase!=="failure")return;
                    fixture.need(store.writePhase===""&&store.draftState==="ready"&&store.observations[0].note==="Fixture original note"
                        &&store.noteDraft.id==="a1"&&button.retryArtwork&&!button.available
                        &&fixture.find(button,"repeatLoadingOuroborosArtwork")?.phase==="failure",
                        "real failed atomic write preserves exact draft and last confirmed note");
                    console.info("ANGEL_RETRY_NATIVE_PASS",fixture.mode);Qt.exit(0);return;
                }
                if(store.draftState!=="empty"||store.writePhase!=="")return
                fixture.need(store.total===1&&store.observations[0].id==="a1"&&store.observations[0].note==="Fixture recovered note",
                    "same observation note, draft cleared only after exact owner receipt")
                fixture.need(store.noteRetryLifecycle.phase===(fixture.mode==="recoverable"?"success":"idle"),"only exact retry durable receipt completes lifecycle");
                console.info("ANGEL_RETRY_NATIVE_PASS",fixture.mode);Qt.exit(0)
            }catch(e){console.error("ANGEL_RETRY_NATIVE_FAIL",e,e.stack);Qt.exit(1)}
        }
    }
}
