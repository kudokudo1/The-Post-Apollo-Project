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
        screen:Quickshell.screens[0];anchors{top:true;left:true};implicitWidth:180;implicitHeight:240
        SoulLayoutDraft{id:draft}
        SoulColorSetStore{id:storage;draft:draft.colorSetDraft}
        SoulPaneFourModeOne{id:pane;anchors.fill:parent;draft:draft}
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
            if(h.step===0){
                i.editHsv(0,1,1);if(!h.check(h.click("soulPane4CornerButton_1")&&s.dirty&&s.colors[0].hex==="#FF0000"&&s.record.sets[0].colors.length===0,"bottom adds draft only"))return;
                i.editHsv(2/3,1,1);if(!h.check(h.click("soulPane4CornerButton_1")&&s.colors.length===2,"second distinct color"))return;
                i.selectSlot("transparent");if(!h.check(h.click("soulPane4CornerButton_1")&&s.colors[2].alpha===0,"transparent color retained"))return;
                if(!h.check(s.setName("Studio")&&h.click("soulPane4TopButton_2"),"top actual Save whole set"))return;
                h.step++;return;
            }
            if(s.saving)return;
            if(!h.check(!s.dirty&&s.notice==="COLOR SET SAVED"&&s.record.sets[0].name==="Studio","actual durable receipt"))return;
            console.info("SOUL_COLOR_SET_PATH",storage.path);console.info("SOUL_COLOR_SET_COLD_PASS write");Qt.quit();return;
        }
        if(h.phase==="read"){
            if(!h.check(s.name==="Studio"&&s.colors.length===3&&s.colors[0].hex==="#FF0000"&&s.colors[1].hex==="#0000FF"&&s.colors[2].alpha===0&&!s.dirty,"cold exact name, colors, alpha"))return;
            if(!h.check(h.click("soulColorSetSwatch_1")&&i.selectedHex==="#0000FF"&&i.selectedAlpha===255,"actual saved color recall")||!h.check(h.click("soulColorSetSwatch_2")&&i.selectedAlpha===0,"actual transparent recall"))return;
            if(!h.check(s.selectSet("set-2")&&s.colors.length===0,"separate set scope")||!h.check(s.addColor("#123456",255)&&!s.selectSet("set-1")&&s.selectedId==="set-2","dirty switch refuses without data loss"))return;
            console.info("SOUL_COLOR_SET_COLD_PASS read");Qt.quit();
        }
    }}
}
