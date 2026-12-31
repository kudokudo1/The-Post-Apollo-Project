import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot{
    id:h
    property int step:0
    property int ticks:0
    property string targetId:""
    property string otherId:""
    property string beforeInk:""
    property string setId:""
    property string priorRecord:""
    TestEvent{id:pointer}
    SoulLayoutDraft{id:draft}
    Window{id:win;visible:true;width:180;height:240
        SoulPaneFourModeOne{id:pane;anchors.fill:parent;draft:draft}
    }
    function find(i,n){if(i.objectName===n&&i.visible)return i;for(const c of i.children){const a=find(c,n);if(a)return a}return null}
    function get(n){return find(pane,n)}
    function click(i){return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    function check(v,msg){if(!v){console.error("SOUL_COLOR_BURN_FAIL",step,msg);Qt.callLater(()=>Qt.exit(1))}return v}
    Connections{target:draft.colorSetDraft;function onSaveRequested(candidate){draft.colorSetDraft.acceptSaved(candidate)}}
    Timer{interval:320;repeat:true;running:true;onTriggered:{
        if(++h.ticks>100){h.check(false,"timeout");return}
        const sets=draft.colorSetDraft,b=h.get("soulPane4CornerButton_3")
        if(!b)return
        if(h.step===0){win.requestActivate();if(!win.active)return;
            if(!h.check(!b.available&&h.click(b)&&!pane.gearOpen&&sets.colors.length===0,"empty Burn inert"))return
            sets.ready=true;sets.addColor("#ff0000",255);sets.addColor("#0000ff",255);sets.save();
            h.setId=sets.selectedId;h.targetId=sets.colors[0].id;h.otherId=sets.colors[1].id;h.priorRecord=JSON.stringify(sets.record);h.step++;return
        }
        if(h.step===1){
            if(!h.check(h.click(h.get("soulColorSetSwatch_0"))&&sets.selectedColorId===h.targetId&&b.available&&h.get("burnGlyph"),"actual exact selected red swatch and canonical Burn"))return
            h.beforeInk=draft.colorDraft.selectedHex
            if(!h.check(h.click(b)&&b.burnState==="armed"&&pane.confirmAction===""&&sets.colors.length===2,"real first Burn arms exact color in place"))return;h.step++;return
        }
        if(h.step===2){
            b.forceActiveFocus();if(!h.check(pointer.keyClick(Qt.Key_Escape,Qt.NoModifier,0)&&sets.colors.length===2&&b.burnState==="idle","actual Escape cancels without change"))return
            if(!h.check(h.click(b)&&b.burnState==="armed","arm again exact color"))return;h.step++;return
        }
        if(h.step===3){
            if(!h.check(h.click(b)&&b.burnState==="success"&&sets.colors.length===1&&sets.colors[0].id===h.otherId&&sets.selectedId===h.setId&&sets.working.sets.length===3&&sets.dirty&&JSON.stringify(sets.record)===h.priorRecord&&draft.colorDraft.selectedHex===h.beforeInk,"exact selected color only; set and active ink unchanged; explicit Save needed"))return
            pane.gearOpen=false;pane.historyMode=true;h.step++;return
        }
        if(h.step===4){if(!h.check(!b.available&&h.click(b)&&sets.colors.length===1&&!pane.gearOpen,"History is not stored palette deletion"))return
            pane.historyMode=false;pane.gearOpen=false;h.step++;return}
        if(h.step===5){if(!h.check(h.click(h.get("soulPane4TopButton_2"))&&!sets.dirty&&sets.record.sets[0].colors.length===1&&sets.record.sets[0].colors[0].id===h.otherId,"explicit Save exact catalog"))return
            console.info("SOUL_COLOR_BURN_NATIVE_PASS");Qt.quit()}
    }}
}
