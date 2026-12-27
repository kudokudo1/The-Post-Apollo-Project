import QtQuick
import Quickshell
import "widgets" as Finance

// Fictional local plan data only; the three real stores run inside an
// isolated XDG directory and their genuine revisioned helpers are used.
ShellRoot {
    id: h
    property int phase: 0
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
    Timer {
        interval: 125
        running: true
        repeat: true
        onTriggered: {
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
                    console.info("FINANCE_PLANS_REAL_LOCAL_NATIVE_PASS");
                    Qt.exit(0); break;
                }
            } catch (error) {
                console.error("FINANCE_PLANS_REAL_LOCAL_NATIVE_FAIL phase="+h.phase+" "+error);
                Qt.exit(1);
            }
        }
    }
}
