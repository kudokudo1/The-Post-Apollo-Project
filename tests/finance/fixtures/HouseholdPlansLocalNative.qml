import QtQuick
import QtTest
import Quickshell.Io
import Quickshell
import "widgets" as Finance
import "services/finance" as FinanceServices

// Fictional local plan data only; the three real stores run inside an
// isolated XDG directory and their genuine revisioned helpers are used.
ShellRoot {
    id: h
    TestEvent { id: pointer }
    property int phase: 0
    property bool corruptReady:false
    FinanceServices.FinanceLocalDraftStore {
        id:drafts
        sourceKey:"a".repeat(64)
        month:"2027-01"
    }
    property bool ticking:false
    Process {
        id: corrupt
        command:["/usr/bin/python3","-B","-c",
            "import os,pathlib; p=pathlib.Path(os.environ['XDG_DATA_HOME'])/'post-apollo/finance/household-plans/mine.json'; assert p.is_file(); p.write_text('synthetic-invalid')"]
        onExited: code=> { if(code===0) h.corruptReady=true; else Qt.exit(1); }
    }
    function repeatButton(label) {
        return find(view.headerItem,item=>item.visible && item.label===label);
    }
    function revealButton(button) {
        const p=button.mapToItem(view.contentItem,0,0);
        view.contentY=Math.max(view.originY,Math.min(view.originY+view.contentHeight-view.height,p.y-60));
    }
    function realClick(button) {
        check(button && button.available,"readback control unavailable");
        revealButton(button);
        pointer.mouseClick(button,button.width/2,button.height/2,Qt.LeftButton,Qt.NoModifier,0);
    }
    property int ticks: 0
    property string rentId: ""
    property string insuranceId: ""
    property string skipId: ""
    function dateAt(offset) {
        const now = new Date();
        return Qt.formatDate(new Date(now.getFullYear(),now.getMonth()+offset,15),"yyyy-MM-dd");
    }
    function find(item, predicate) {
        if (!item) return null;
        if (predicate(item)) return item;
        for (const child of item.children || []) {
            const result = find(child,predicate);
            if (result) return result;
        }
        return null;
    }
    function choose(label) {
        const button = find(view.headerItem,item=>item.visible && item.label === label);
        if (!button || !button.available) throw Error("Missing/disabled control: "+label);
        button.leftClicked(null);
    }
    function check(ok, label) {
        if (!ok) throw Error(label);
    }
    function row(list,kind,id) {
        return list.find(r=>r.kind===kind && (!id || r.expenseId===id));
    }
    readonly property var view: find(plans,item=>item.objectName==="financeHouseholdPlansViewport")
    Window {
        width: 520
        height: 950
        visible: true
        Finance.FinanceHouseholdPlansPane {
            id: plans
            anchors.fill: parent
            active: true
            onContextRequested: id=>contextId=id
        }
    }
    Window {
        width:350;height:500;visible:true
        Finance.FinanceBankingBackupControlsCandidate {
            id:backup
            width:parent.width;height:implicitHeight
            active:true;reviewEnabled:true
        }
    }
    Timer {
        interval: 125
        running: true
        repeat: true
        onTriggered: {
            if(h.ticking)return;
            h.ticking=true;
            try {
                if (++h.ticks>180) throw Error("timeout at phase "+h.phase);
                if (!h.view || !h.view.headerItem) return;
                const s = h.find(h.view.headerItem,item=>item.editorKind!==undefined);
                const t = h.find(h.view.headerItem,item=>item.monthRows!==undefined);
                if (!s || !t) return;
                switch (h.phase) {
                case 0:
                    if (!s.ready || !h.find(h.view.headerItem,i=>i.visible && i.label==="SAVE LOCAL GOAL"&&i.available)) return;
                    h.choose("MONTHLY INCOME");
                    plans.entryTitle="Fixture income"; plans.monthlyText="3000.00";
                    h.choose("SAVE MANUAL INCOME"); h.phase++; break;
                case 1:
                    if (plans.incomeRows.length!==1 || plans.entryTitle!=="") return;
                    h.choose("MONTHLY COSTS");
                    plans.entryTitle="Fixture rent"; plans.monthlyText="1200.00";
                    h.choose("SAVE LOCAL COST"); h.phase++; break;
                case 2:
                    if (plans.expenses.length!==1 || plans.entryTitle!=="") return;
                    h.rentId=plans.expenses[0].id;
                    plans.entryTitle="Fixture insurance"; plans.monthlyText="300.00";
                    h.choose("SAVE LOCAL COST"); h.phase++; break;
                case 3:
                    if (plans.expenses.length!==2 || plans.entryTitle!=="") return;
                    h.insuranceId=plans.expenses.find(r=>r.title==="Fixture insurance").id;
                    h.choose("SCHEDULE // BILL DUE DAYS + ONE-TIME PURCHASES");
                    h.choose("Fixture rent"); s.dueDay=31;
                    h.choose("SAVE BILL DUE DAY"); h.phase++; break;
                case 4:
                    if (!s.ready || !h.row(s.scheduleRows,"bill_due",h.rentId)) return;
                    h.check(s.selectedExpenseId==="","bill editor clears after save");
                    h.choose("Fixture insurance");
                    h.choose("SAVE BILL DUE DAY"); h.phase++; break;
                case 5:
                    if (!s.ready || !h.row(s.scheduleRows,"bill_due",h.insuranceId)) return;
                    h.choose("ONE-MONTH BILL EXCLUSION");
                    h.choose("Fixture rent"); s.skipMonth=h.dateAt(1).slice(0,7);
                    h.choose("SAVE ONE-MONTH EXCLUSION"); h.phase++; break;
                case 6: {
                    const skip=h.row(s.scheduleRows,"bill_skip",h.rentId);
                    if (!s.ready || !skip) return;
                    h.skipId=skip.id;
                    h.check(s.selectedExpenseId==="","successful exclusion must clear editor like every other saved schedule");
                    h.choose("DEFER ONE BILL TO A LATER DATE"); h.choose("Fixture rent");
                    s.deferSourceMonth=h.dateAt(2).slice(0,7); s.deferTargetDate=h.dateAt(3);
                    h.choose("SAVE BILL DEFERRAL"); h.phase++; break;
                }
                case 7:
                    if (!s.ready || !h.row(s.scheduleRows,"bill_defer",h.rentId)) return;
                    h.check(s.selectedExpenseId==="","deferral editor clears");
                    h.choose("QUARTERLY / ANNUAL BILL FREQUENCY"); h.choose("Fixture insurance");
                    h.choose("ANNUAL // 12 MONTHS"); s.cadenceAnchorMonth=h.dateAt(0).slice(0,7);
                    h.choose("SAVE BILL FREQUENCY"); h.phase++; break;
                case 8:
                    if (!s.ready || !h.row(s.scheduleRows,"bill_cadence",h.insuranceId)) return;
                    h.check(h.row(s.scheduleRows,"bill_cadence",h.insuranceId).intervalMonths===12,"annual cadence saved");
                    h.choose("ONE-TIME PURCHASE"); s.purchaseTitle="Fixture purchase";
                    s.purchaseDate=h.dateAt(4); s.purchaseAmountText="80.00";
                    h.choose("SAVE PLANNED PURCHASE"); h.phase++; break;
                case 9:
                    if (!s.ready || !h.row(s.scheduleRows,"purchase")) return;
                    h.check(s.purchaseTitle==="","purchase editor clears");
                    h.choose("TIMELINE // INCOME + BILLS + GOAL DEADLINES"); h.phase++; break;
                case 10:
                    if (h.view.count!==6 || !t.projection?.ok) return;
                    h.check(t.monthRows.length===6,"six real projected months");
                    const m=t.monthRows;
                    h.check(m[0].changeCents===150000,"annual charge occurs in anchor month");
                    h.check(m[1].changeCents===300000 && m[1].exceptionEvents.length===1,"exclusion affects one month only");
                    h.check(m[2].changeCents===300000 && m[2].movedFromEvents.length===1,"deferral removes original modeled charge");
                    h.check(m[3].changeCents===60000 && m[3].movedPaymentCents===120000,"deferral adds later charge without dropping ordinary bill");
                    h.check(m[4].changeCents===172000 && m[4].purchaseNewCashCents===8000,"purchase counted once");
                    h.choose("24 MONTHS"); h.phase++; break;
                case 11:
                    if (h.view.count!==24) return;
                    h.check(t.monthRows[12].changeCents===150000,"annual charge repeats after twelve months");
                    h.choose("MOM"); h.phase++; break;
                case 12:
                    if (!s.ready || plans.contextId!=="mom" || s.scheduleRows.length!==0 || plans.expenses.length!==0) return;
                    h.choose("MINE"); h.phase++; break;
                case 13:
                    if (!s.ready || s.scheduleRows.length!==6 || plans.expenses.length!==2) return;
                    h.check(h.row(s.scheduleRows,"bill_skip",h.rentId).id===h.skipId,"same revisioned exclusion after context reload");
                    plans.active=false; h.phase++; break;
                case 14:
                    if (s.ready || s.scheduleRows.length!==0) return;
                    plans.active=true; h.phase++; break;
                case 15:
                    if (!s.ready || s.scheduleRows.length!==6 || plans.expenses.length!==2) return;
                    h.check(h.row(s.scheduleRows,"bill_skip",h.rentId).id===h.skipId,"same local records after reopening");
                    plans.setSection("schedule");h.phase=151;break;
                case 151: {
                    const button=h.repeatButton("REFRESH LOCAL SCHEDULE");
                    if(!button?.available)return;
                    h.realClick(button);
                    h.check(button.repeatLifecycle.phase==="running","schedule pointer read admitted");
                    h.phase=152;break;
                }
                case 152: {
                    const button=h.repeatButton("REFRESH LOCAL SCHEDULE");
                    if(button.repeatLifecycle.phase==="running")return;
                    h.check(button.repeatLifecycle.phase==="success" && s.scheduleRows.length===6,"schedule exact readback");
                    plans.setSection("timeline");h.phase=153;break;
                }
                case 153: {
                    const button=h.repeatButton("REFRESH SAVED");
                    if(!button?.available)return;
                    h.realClick(button);
                    h.check(button.repeatLifecycle.phase==="running","reserve preference pointer read admitted");
                    h.phase=154;break;
                }
                case 154: {
                    const button=h.repeatButton("REFRESH SAVED");
                    if(button.repeatLifecycle.phase==="running")return;
                    h.check(button.repeatLifecycle.phase==="success","reserve preference exact readback");
                    if(drafts.state!=="ready")return;
                    h.check(drafts.refresh(true) && drafts.readbackPhase==="running","actual local drafts read admitted");
                    h.check(!drafts.refresh(true),"no duplicate draft read");
                    h.phase=155;break;
                }
                case 155:
                    if(drafts.readbackPhase==="running")return;
                    h.check(drafts.readbackPhase==="success" && drafts.state==="ready","actual local drafts exact readback");
                    plans.setSection("goals");h.phase=16;break;
                case 16: {
                    const button=h.repeatButton("REFRESH LOCAL PLANS");
                    if(!button?.available)return;
                    h.realClick(button);
                    h.check(button.repeatLifecycle.phase==="running","actual pointer must admit read before animation");
                    h.phase++;break;
                }
                case 17: {
                    const button=h.repeatButton("REFRESH LOCAL PLANS");
                    if(button.repeatLifecycle.phase==="running")return;
                    h.check(button.repeatLifecycle.phase==="success" && plans.expenses.length===2,"exact successful readback");
                    h.realClick(button);
                    h.check(button.repeatLifecycle.phase==="running","second deliberate read admitted");
                    plans.contextId="mom";plans.contextId="mine";
                    h.check(button.repeatLifecycle.phase==="cancelled","old context receipt cancels even if original context returns");
                    h.phase++;break;
                }
                case 18: {
                    const button=h.repeatButton("REFRESH LOCAL PLANS");
                    if(!button.available || plans.expenses.length!==2)return;
                    h.check(button.repeatLifecycle.phase==="cancelled","automatic context read cannot settle old manual receipt");
                    corrupt.running=true;h.phase++;break;
                }
                case 19:
                    if(!h.corruptReady)return;
                    h.realClick(h.repeatButton("REFRESH LOCAL PLANS"));h.phase++;break;
                case 20: {
                    const button=h.repeatButton("REFRESH LOCAL PLANS");
                    if(button.repeatLifecycle.phase==="running")return;
                    h.check(button.repeatLifecycle.phase==="failure" && plans.expenses.length===0,"invalid local result must not complete or retain stale private records");
                    const refresh=h.find(backup,item=>item.label==="REFRESH BACKUPS");
                    h.check(refresh?.available,"detached read-only metadata refresh available");
                    pointer.mouseClick(refresh,refresh.width/2,refresh.height/2,Qt.LeftButton,Qt.NoModifier,0);
                    h.check(backup.readbackPhase==="running","backup metadata pointer admits read");
                    h.phase=21;break;
                }
                case 21: {
                    if(backup.readbackPhase==="running")return;
                    h.check(backup.readbackPhase==="success" && backup.rowsLoaded,"exact backup list settled");
                    const refresh=h.find(backup,item=>item.label==="REFRESH BACKUPS");
                    pointer.mouseClick(refresh,refresh.width/2,refresh.height/2,Qt.LeftButton,Qt.NoModifier,0);
                    backup.active=false;backup.active=true;
                    h.check(backup.readbackPhase==="cancelled","backup context invalidates exact pending read");
                    h.phase=22;break;
                }
                case 22: {
                    if(backup.requestBusy)return;
                    h.check(backup.readbackPhase==="cancelled" && !backup.rowsLoaded,"late backup receipt does not settle cancelled request");
                    console.info("FINANCE_READBACK_LIFECYCLE_NATIVE_PASS");
                    console.info("FINANCE_PLANS_REAL_LOCAL_NATIVE_PASS");
                    Qt.exit(0);break;
                }
                }
            } catch (error) {
                console.error("FINANCE_PLANS_REAL_LOCAL_NATIVE_FAIL phase="+h.phase+" "+error);
                Qt.exit(1);
            } finally { h.ticking=false; }
        }
    }
}
