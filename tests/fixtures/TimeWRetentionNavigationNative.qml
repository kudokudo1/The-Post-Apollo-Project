// Private actual TimeW, synthetic receipts only. No restore or external launch.
import QtQuick
import QtTest
import Quickshell
import "widgets"

ShellRoot {
    id: h
    property int phase:0
    property int ticks:0
    property int delay:0
    property var activeIds:[]
    property var activeLabels:[]
    property var trashIds:[]
    property var stalePreview:null
    TestEvent {id:pointer}
    TimeW {id:panel;menuOpen:false;screen:Quickshell.screens[0];keyboardActive:true}
    function find(item,predicate) {
        if(!item || !item.visible)return null;
        if(predicate(item))return item;
        for(const kid of item.children??[]){const hit=find(kid,predicate);if(hit)return hit;}
        return null;
    }
    function get(name){return find(panel.contentItem,i=>i.objectName===name);}
    function button(label){return find(panel.contentItem,i=>i.label===label&&i.available===true&&i.width>0&&i.height>0);}
    function click(item,which=Qt.LeftButton) {
        if(!item)return false;
        for(let p=item.parent;p;p=p.parent){
            if(typeof p.contentY==="number"&&p.contentItem){
                const pt=item.mapToItem(p.contentItem,item.width/2,item.height/2);
                p.contentY=Math.max(0,Math.min(p.contentHeight-p.height,pt.y-p.height/2));break;
            }
        }
        return pointer.mouseClick(item,item.width/2,item.height/2,which,Qt.NoModifier,0);
    }
    function ready(){return panel.machineRetentionReady&&!panel.machineStoreBusy&&!panel.machineSaveBridgeBusy;}
    function readReady(){return ready()&&panel.machineNotesEditable;}
    function ck(ok,msg){if(!ok)throw Error(msg);}
    function selected(id,index,count,trash=false){
        ck(panel.machineTrashView===trash&&panel.machineSavedCheckpoints.length===count
           &&panel.machineSavedIndex===index&&panel.machineRetentionItem?.id===id,
           "wrong exact next selection / count");
        if(!trash){
            ck(panel.machineSavedItem?.id===id&&panel.machineNotesLoaded?.checkpoint_id===id,
               "stale or missing selected note");
            ck(panel.machineNotesLoaded.note==="NOTE "+panel.machineSavedItem.label,
               "note belongs to a different mark");
        }else ck(panel.machineSavedItem===null&&panel.machineNotesLoaded===null,
                 "active note leaked into Trash");
    }
    function advance(){h.phase++;h.delay=0;}
    Timer {
        interval:180;repeat:true;running:true
        onTriggered:try {
            if(++h.ticks>245)throw Error("deadline "+h.phase);
            ck(!panel.machineAutoRestoreBusy,"unexpected restore");
            const burn=get("machineCheckpointBurn"),trashBurn=get("machineTrashBurn"),
                trash=get("machineCheckpointTrash"),scope=get("machineCheckpointTrashView");
            switch(h.phase){
            case 0:panel.toggle();advance();return;
            case 1:if(!click(get("timeMainMode_machine")))return;advance();return;
            case 2:if(!click(button("STORED")))return;advance();return;
            case 3:
                if(!readReady())return;
                ck(panel.machineSavedCheckpoints.length===5,"five separate synthetic active Marks");
                activeIds=panel.machineSavedCheckpoints.map(r=>r.id);
                activeLabels=panel.machineSavedCheckpoints.map(r=>r.label);
                ck(click(button(">")),"next first");advance();return;
            case 4:
                if(!readReady())return;
                selected(activeIds[1],1,5);
                ck(click(button(">")),"next second");advance();return;
            case 5:
                if(!readReady())return;
                selected(activeIds[2],2,5);
                // Load exact existing metadata and geometry through the
                // actual read-only owners; no fabricated preview state.
                if(h.delay===0){panel.machineOpenSavedCheckpoint();h.delay=1;return;}
                if(h.delay===1){
                    ck(panel.machineOpenedCheckpoint?.checkpoint?.id===activeIds[2],"actual read-only metadata");
                    stalePreview=panel.machineOpenedCheckpoint;
                    panel.machineVerifySelectedGeometry();h.delay=2;return;
                }
                ck(panel.machineGeometryVerifyId===activeIds[2]&&panel.machineGeometryVerifyResult!==null,"actual geometry verification");
                ck(click(burn,Qt.RightButton),"one actual right-click requests exact guarded burn");
                advance();return;
            case 6:
                if(!ready())return;
                selected(activeIds[2],2,5);
                ck(burn.burnState==="failure"&&panel.machineStoreStatus.includes("BURN HELD")
                   &&panel.machineOpenedCheckpoint===stalePreview
                   &&panel.machineGeometryVerifyId===activeIds[2],
                   "protected custody refusal must preserve selection and preview");
                if(++h.delay<3)return; // ordinary same-receipt 250ms guard
                ck(click(burn,Qt.RightButton),"second deliberate attempt after private hold released");
                // A rapid extra click during the same request is refused.
                click(burn,Qt.RightButton);
                advance();return;
            case 7:
                if(!readReady())return;
                selected(activeIds[3],2,4);
                ck(panel.machineOpenedCheckpoint===null&&panel.machineGeometryVerifyId===""
                   &&panel.machineGeometryVerifyResult===null,"stale preview was not cleared");
                ck(click(button(">")),"select last");advance();return;
            case 8:
                if(!readReady())return;
                selected(activeIds[4],3,4);
                ck(click(burn),"left first deliberate click");advance();return;
            case 9:
                ck(burn.burnArmedState&&panel.machineSavedCheckpoints.length===4
                   &&panel.machineSavedItem.id===activeIds[4],"left must remain armed, not immediate");
                if(++h.delay<3)return;
                ck(click(burn),"left second deliberate click");advance();return;
            case 10:
                if(!readReady())return;
                selected(activeIds[3],2,3);
                ck(click(trash),"Trash selected last active");advance();return;
            case 11:
                if(!readReady())return;
                selected(activeIds[1],1,2);
                ck(click(scope),"open recoverable Trash");advance();return;
            case 12:
                if(!ready())return;
                ck(panel.machineTrashView&&panel.machineSavedCheckpoints.length===3,"three separate trashed Marks");
                trashIds=panel.machineSavedCheckpoints.map(r=>r.id);
                ck(trashIds[2]===activeIds[3],"newly trashed active receipt remains exact");
                ck(click(button(">")),"Trash middle selection");advance();return;
            case 13:
                if(!ready())return;
                selected(trashIds[1],1,3,true);
                ck(click(trashBurn,Qt.RightButton),"Trash right click one deliberate Burn");advance();return;
            case 14:
                if(!ready())return;
                selected(activeIds[3],1,2,true);
                ck(click(get("machineCheckpointRecover")),"recover exact selected");advance();return;
            case 15:
                if(!ready())return;
                selected(trashIds[0],0,1,true);
                ck(click(trashBurn,Qt.RightButton),"Burn last trashed receipt");advance();return;
            case 16:
                if(!ready())return;
                ck(panel.machineTrashView&&panel.machineSavedCheckpoints.length===0
                   &&panel.machineSavedIndex===-1&&panel.machineRetentionItem===null
                   &&panel.machineSavedItem===null&&panel.machineNotesLoaded===null,
                   "empty Trash must clear selection and note");
                ck(click(scope),"back to stored");advance();return;
            case 17:
                if(!readReady())return;
                selected(activeIds[0],0,3);
                ck(panel.machineSavedCheckpoints[1].id===activeIds[1]
                   &&panel.machineSavedCheckpoints[2].id===activeIds[3],
                   "unrelated and recovered receipts retained");
                console.info("TIMEW_RETENTION_NAVIGATION_NATIVE_PASS");
                running=false;Qt.quit();return;
            }
        }catch(e){console.error("TIMEW_RETENTION_NAVIGATION_NATIVE_FAIL",h.phase,String(e));running=false;Qt.exit(1);}
    }
}
