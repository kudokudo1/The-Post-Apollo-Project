import QtQuick
import QtTest
import Quickshell
import "widgets"

ShellRoot {
    id:h
    property int phase:0
    property int ticks:0
    TestEvent { id:pointer }
    FinanceW {
        id:finance
        screen:Quickshell.screens[0]
        dockCenterX:960
        chassisTopY:20
        keyboardActive:true
    }
    Component.onCompleted:finance.menuOpen=true
    function find(item,name) {
        if(!item)return null;
        if(item.objectName===name)return item;
        for(const child of item.children||[]){const hit=find(child,name);if(hit)return hit;}
        return null;
    }
    function obj(name){return find(finance.contentItem,name);}
    function check(ok,reason) {
        if(!ok){console.error("FINANCE_MODE_INK_FAIL",reason);Qt.callLater(()=>Qt.exit(1));}
        return ok;
    }
    function click(button) {
        return !!button&&pointer.mouseClick(button,button.width/2,button.height/2,Qt.LeftButton,Qt.NoModifier,0);
    }
    function inkCheck() {
        return ["budget","reports","schedules"].every(id=>{
            const icon=obj("financeBudgetIcon_"+id),mask=obj("financeBudgetMask_"+id),
                glow=obj("financeBudgetIconGlow_"+id),button=obj("financeBudgetSubMode_"+id);
            return !!icon&&!!mask&&!!glow&&!!button&&icon.visible&&!mask.visible
                &&glow.safeSource===mask&&glow.sourceAttached&&!button.contentGlowEnabled
                &&button.contentGlowSource===null&&icon.parent===mask.parent&&mask.parent===glow.parent
                &&icon.x===mask.x&&mask.x===glow.x&&icon.y===mask.y&&mask.y===glow.y
                &&icon.width===mask.width&&mask.width===glow.width;
        });
    }
    Timer {
        interval:250;repeat:true;running:true
        onTriggered:{
            if(++h.ticks>120){h.check(false,"timeout");return;}
            const banking=h.obj("financeMainMode_banking"),budget=h.obj("financeMainMode_budget"),
                report=h.obj("financeBudgetSubMode_reports"),schedule=h.obj("financeBudgetSubMode_schedules");
            if(!banking?.visible||!budget?.visible||!report||!schedule||!finance.menuOpen)return;
            switch(h.phase){
            case 0:
                if(!h.inkCheck())return;
                if(!h.check(finance.chassisLevel==="compact"&&budget.selected&&!banking.selected
                    &&!banking.keyboardSelected&&!banking.primaryHovered&&finance.navigationIndex===1,
                    "cold Budget selection and no synthetic Banking hover"))return;
                if(!h.check(h.click(banking),"Banking pointer"))return;
                h.phase++;return;
            case 1:
                if(!h.check(finance.selectedMainMode==="banking"&&banking.selected&&!budget.selected,
                    "one real main mode after click"))return;
                if(!h.check(h.click(budget),"Budget pointer"))return;
                h.phase++;return;
            case 2:
                if(!h.inkCheck())return;
                if(!h.check(finance.selectedMainMode==="budget"&&budget.selected&&!banking.selected,
                    "Budget route restored"))return;
                if(!h.check(h.click(report),"Report pointer"))return;
                h.phase++;return;
            case 3:
                if(!h.check(report.selected&&!schedule.selected&&finance.selectedBudgetSubMode==="reports","actual Report route"))return;
                if(!h.check(h.click(schedule),"Schedule pointer"))return;
                h.phase++;return;
            case 4:
                if(!h.check(schedule.selected&&!report.selected&&finance.selectedBudgetSubMode==="schedules","actual Schedule route"))return;
                if(!finance.requestChassisLevel("expanded"))return;
                h.phase++;return;
            case 5:
                if(finance.chassisLevel!=="expanded"||!h.inkCheck())return;
                if(!h.check(budget.selected&&!banking.selected&&schedule.selected&&finance.selectedBudgetSubMode==="schedules",
                    "expanded true owner and co-registered ink"))return;
                finance.menuOpen=false;finance.menuOpen=true;
                h.phase++;return;
            case 6:
                if(!h.inkCheck())return;
                if(!h.check(finance.selectedMainMode==="budget"&&finance.selectedBudgetSubMode==="schedules"
                    &&finance.navigationIndex===1&&!banking.keyboardSelected&&budget.selected&&!banking.selected,
                    "warm reopen retains actual owner, no phantom Banking"))return;
                console.info("FINANCE_MODE_INK_FULL_PASS");Qt.callLater(()=>Qt.quit());return;
            }
        }
    }
}
