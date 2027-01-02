// Private disposable actual TimeW stored checkpoint readback only.
import QtQuick
import QtTest
import Quickshell
import Quickshell.Io
import "widgets"
ShellRoot {
    id: h
    property int phase:0
    property int ticks:0
    property int listRequests:0
    property int beforeRequests:0
    property bool entered:false
    TestEvent {id:pointer}
    TimeW {id:time;menuOpen:false;screen:Quickshell.screens[0]}
    Connections {
        target:time
        function onMachineStoreBusyChanged(){if(time.machineStoreBusy&&time.machineStoreAction==="list")h.listRequests++}
    }
    function find(item,test) {
        if(!item || !item.visible)return null;
        if(test(item))return item;
        for(const child of item.children??[]){const found=find(child,test);if(found)return found;}
        return null;
    }
    function button(panel,label) {return find(panel.contentItem,item=>item.label===label)}
    function click(item){return !!item && pointer.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    function reveal(item) {
        for(let ancestor=item?.parent;ancestor;ancestor=ancestor.parent){
            if(typeof ancestor.contentY==="number"&&ancestor.contentItem){
                const p=item.mapToItem(ancestor.contentItem,item.width/2,item.height/2);
                ancestor.contentY=Math.max(0,Math.min(ancestor.contentHeight-ancestor.height,p.y-ancestor.height/2));return;
            }
        }
    }
    function need(ok,message){if(!ok)throw Error(message);}
    Timer {
        id:timer;running:true;repeat:true;interval:250
        onTriggered: {
            if(h.entered)return;h.entered=true;
            try {
                if(++h.ticks>100)throw Error("deadline "+h.phase);
                switch(h.phase){
                case 0:
                    time.toggle();break;
                case 1: {
                    const mode=h.find(time.contentItem,i=>i.objectName==="timeMainMode_machine");
                    if(!mode)return;h.click(mode);break;
                }
                case 2: {
                    const stored=h.button(time,"STORED");
                    if(!stored || !stored.available)return;h.reveal(stored);break;
                }
                case 3:
                    h.click(h.button(time,"STORED"));break;
                case 4: {
                    if(time.machineStoreBusy || time.machineSaveBridgeBusy || !time.machineSavedItem)return;
                    h.need(time.machineStoredViewOpen&&time.machineSavedCheckpoints.length===1,"actual private checkpoint read");
                    const refresh=h.button(time,"REFRESH STORED");
                    h.need(refresh?.repeatArtwork&&h.find(refresh,i=>i.objectName==="resetOuroborosArtwork"),"actual Stored refresh renders C10");
                    h.beforeRequests=h.listRequests;h.reveal(refresh);break;
                }
                case 5:
                    h.click(h.button(time,"REFRESH STORED"));break;
                case 6:
                    if(time.machineStoreBusy || time.machineSaveBridgeBusy)return;
                    h.need(h.listRequests===h.beforeRequests+1&&time.machineSavedCheckpoints.length===1
                        && !time.machineAutoRestoreBusy&&!time.machineAutoRestoreResult,"actual Stored refresh exact read only");
                    const refresh=h.button(time,"REFRESH STORED");
                    time.machineV2ReviewBusy=true;h.need(!refresh.available,"active review blocks refresh");h.beforeRequests=h.listRequests;h.click(refresh);break;
                case 7:
                    h.need(h.listRequests===h.beforeRequests&&!time.machineAutoRestoreBusy&&!time.machineAutoRestoreResult,"guarded refresh cannot dispatch or restore");
                    time.machineV2ReviewBusy=false;
                    console.info("TIME_RERUN_NATIVE_PASS");timer.stop();Qt.callLater(()=>Qt.exit(0));return;
                }
                h.phase++;
            }catch(e){console.error("TIME_RERUN_FAIL",h.phase,String(e));timer.stop();Qt.callLater(()=>Qt.exit(1));}
            finally{h.entered=false;}
        }
    }
}
