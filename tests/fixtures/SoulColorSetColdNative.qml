import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "widgets"
ShellRoot{
    id:h
    property int step:0
    property int ticks:0
    property string phase:Quickshell.env("SOUL_COLOR_SET_PHASE")
    TestEvent{id:pointer}
    PanelWindow{
        screen:Quickshell.screens[0];anchors{top:true;left:true} implicitWidth:180;implicitHeight:240
        SoulLayoutDraft{id:draft}
        SoulColorSetStore{id:storage;draft:draft.colorSetDraft}
        SoulPaneFourModeOne{id:pane;anchors.fill:parent;draft:draft;historyMode:h.phase==="write"}
    }
    function find(i,name){if(i.objectName===name)return i;for(const child of i.children??[]){const hit=find(child,name);if(hit)return hit;}return null;}
    function click(name){const i=find(pane,name);return i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
    function check(ok,label){if(!ok){console.error("SOUL_COLOR_SET_COLD_FAIL",label);Qt.exit(1);}return ok;}
    Timer{interval:150;repeat:true;running:true;onTriggered:{
        if(++h.ticks>150){h.check(false,"timeout "+draft.colorSetDraft.notice);return;}
        const s=draft.colorSetDraft,i=draft.colorDraft;
        if(!storage.loaded)return;
        if(h.phase==="corrupt"){
            if(!h.check(!s.ready&&s.colors.length===0&&s.notice.includes("INVALID")&&!s.save(),"malformed file fails closed"))return;
            console.info("SOUL_COLOR_SET_COLD_PASS corrupt");Qt.quit();return;
        }
        if(!h.check(s.ready,"local set store ready"))return;
        if(h.phase==="write"){
            if(h.step===0){i.selectHex("#FF0000");i.selectHex("#0000FF");h.step++;return;}
            if(h.step===1){
                if(!h.check(h.click("soulColorHistoryChip_1")&&i.selectedHex==="#FF0000"&&h.click("soulPane4CornerButton_1")&&s.dirty&&s.colors[0].hex==="#FF0000"&&s.record.sets[0].colors.length===0,"History recall then bottom adds draft only"))return;
                h.step++;return;
            }
            if(h.step===2){
                if(!h.check(h.click("soulColorHistoryChip_1")&&i.selectedHex==="#0000FF"&&h.click("soulPane4CornerButton_1")&&s.colors.length===2,"second distinct actual History color"))return;
                i.selectSlot("transparent");h.step++;return;
            }
            if(h.step===3){
                if(!h.check(h.click("soulColorHistoryChip_0")&&i.selectedAlpha===0&&h.click("soulPane4CornerButton_1")&&s.colors[2].alpha===0,"transparent History recall retained"))return;
                if(!h.check(s.setName("Studio")&&s.renameColor(s.colors[0].id,"Red")&&s.moveColor(s.colors[0].id,1)&&s.selectSet("set-2")&&s.addColor("#123456",255)&&s.moveSet("set-2",0)&&s.removeSet("set-3",true)&&s.selectSet("set-1")&&h.click("soulPane4TopButton_2"),"History top actual Save complete multi-set catalog"))return;
                h.step++;return;
            }
            if(s.saving)return;
            if(!h.check(!s.dirty&&s.notice==="COLOR SET SAVED"&&s.record.sets[1].name==="Studio"&&find(pane,"soulPane4TopButton_2").saved&&!find(pane,"soulPane4CornerButton_1").saved,"actual durable receipt"))return;
            console.info("SOUL_COLOR_SET_PATH",storage.path);console.info("SOUL_COLOR_SET_COLD_PASS write");Qt.quit();return;
        }
        if(h.phase==="read"){
            if(h.step===0){
            if(!h.check(s.selectedId==="set-2"&&s.colors.length===1&&s.colors[0].hex==="#123456"&&s.working.sets.length===2&&s.selectSet("set-1")&&s.name==="Studio"&&s.colors.length===3&&s.colors[0].hex==="#0000FF"&&s.colors[1].hex==="#FF0000"&&s.colors[1].name==="Red"&&s.colors[1].id==="ink-1"&&s.colors[2].alpha===0&&!s.dirty&&find(pane,"soulPane4TopButton_2").saved&&!find(pane,"soulPane4CornerButton_1").saved,"cold exact reordered sets, IDs, names, colors, alpha"))return;
            h.step=1;return;}
            // The actual Repeater and scroll geometry settle before native
            // pointer input after changing the selected catalog set.
            if(!h.check(h.click("soulColorSetSwatch_0")&&i.selectedHex==="#0000FF"&&i.selectedAlpha===255,"actual saved color recall")||!h.check(h.click("soulColorSetSwatch_2")&&i.selectedAlpha===0,"actual transparent recall"))return;
            if(!h.check(s.selectSet("set-2")&&s.colors.length===1,"separate set scope")||!h.check(s.addColor("#987654",255)&&s.selectSet("set-1")&&s.selectSet("set-2")&&s.colors.length===2&&s.dirty&&s.cancelEdits(true)&&s.colors.length===1,"dirty navigation retains draft; explicit discard restores confirmed catalog"))return;
            console.info("SOUL_COLOR_SET_COLD_PASS read");Qt.quit();
        }
    }}
}
