#!/usr/bin/env python3
"""Offscreen Plans -> Timeline test using fictional, in-memory local stores."""
import os
import shutil
from pathlib import Path
from tempfile import TemporaryDirectory

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
os.environ.setdefault("QT_QUICK_BACKEND", "software")

from PySide6.QtCore import QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlComponent, QQmlEngine
from PySide6.QtTest import QTest

repo = Path(__file__).resolve().parents[2]
app = QGuiApplication([])
engine = QQmlEngine()
with TemporaryDirectory() as directory:
    fixture = Path(directory)
    shutil.copytree(repo / "components", fixture / "components")
    (fixture / "widgets").mkdir()
    for pattern in ("FinanceHousehold*.js", "FinanceHouseholdPlansPane.qml",
                    "FinanceHouseholdTimelinePane.qml", "FinanceHouseholdSchedulePane.qml",
                    "FinanceMoneyInput.qml"):
        for source in (repo / "widgets").glob(pattern):
            shutil.copy(source, fixture / "widgets")
    # Only the local store boundary is substituted; the view and policies are real.
    services = fixture / "services" / "finance"
    services.mkdir(parents=True)
    shutil.copy(repo / "services/finance/FinanceInputPolicy.js", services)
    common = """
import QtQuick
QtObject {
    property string contextId
    property bool monitoring
    property string state: "ready"
    property string message: "FIXTURE"
    property int revision: 1
"""
    (services / "FinanceHouseholdPlanStore.qml").write_text(common + """
    signal entrySaved()
    signal entryUpdated()
    signal entryDeleted()
    property var rows: [
        {id:"p-"+"a".repeat(32),kind:"income",title:"Fixture income",
            targetCents:0,savedCents:0,monthlyCents:300000,deadlineMonth:""},
        {id:"p-"+"b".repeat(32),kind:"expense",title:"Fixture expense",
            targetCents:0,savedCents:0,monthlyCents:120000,deadlineMonth:""}
    ]
}
""")
    (services / "FinanceHouseholdScheduleStore.qml").write_text(common + """
    signal scheduleSaved()
    signal scheduleUpdated()
    signal scheduleDeleted()
    property var rows: [{id:"p-"+"c".repeat(32),kind:"bill_due",title:"",
        expenseId:"p-"+"b".repeat(32),dueDay:31,date:"",amountCents:0,fundingGoalId:""}]
}
""")
    (services / "FinanceHouseholdReservePreferenceStore.qml").write_text(common + """
    property bool savedOnDisk: false
    property int marginPercent: 100
    signal preferenceLoaded()
    signal preferenceSaved()
    signal preferenceReset()
    signal preferenceUnavailable()
}
""")
    stub = fixture / "Quickshell"
    stub.mkdir()
    (stub / "qmldir").write_text("module Quickshell\nStub 1.0 Stub.qml\n")
    (stub / "Stub.qml").write_text("import QtQuick\nItem {}\n")
    engine.addImportPath(str(fixture))
    path = fixture / "Harness.qml"
    path.write_text("""
import QtQuick
import "widgets" as Finance
Window {
    width: 420
    height: 310
    visible: true
    Finance.FinanceHouseholdPlansPane {
        id: plans
        anchors.fill: parent
        active: true
    }
    function view() {
        for (const child of plans.children)
            if (child.objectName === "financeHouseholdPlansViewport")
                return child;
        throw Error("Plans has no viewport");
    }
    function matchingLabel(item, label) {
        if (item.label === label)
            return item;
        for (const child of item.children) {
            const match = matchingLabel(child, label);
            if (match) return match;
        }
        return null;
    }
    function choose(label) {
        const button = matchingLabel(view().headerItem, label);
        if (!button) throw Error("Missing button: " + label);
        button.leftClicked(null);
    }
    function itemCount() { return view().count; }
    function liveMonthCount() {
        let count = 0;
        for (const child of view().contentItem.children)
            if (child.objectName === "financeTimelineMonth") ++count;
        return count;
    }
    function showMonth(index) {
        view().forceLayout();
        view().positionViewAtIndex(index, ListView.Beginning);
    }
    function monthAtTop() {
        const v = view();
        const index = v.indexAt(16, v.contentY + 12);
        return index;
    }
    function scrollOffset() { return view().contentY; }
    function visibleDetail(index) {
        const item = view().itemAtIndex(index);
        if (!item) return "";
        for (const text of item.children[0].children)
            if (text.text && text.text.startsWith("BILL DUE"))
                return text.text;
        return "";
    }
}
""")
    component = QQmlComponent(engine, QUrl.fromLocalFile(str(path)))
    assert not component.isError(), [str(error) for error in component.errors()]
    window = component.create()
    assert window is not None, [str(error) for error in component.errors()]
    try:
        QTest.qWait(100)
        assert window.itemCount() == 0
        window.choose("TIMELINE // INCOME + BILLS + GOAL DEADLINES")
        QTest.qWait(100)
        assert window.itemCount() == 6
        window.choose("24 MONTHS")
        QTest.qWait(200)
        assert window.itemCount() == 24
        window.showMonth(12)
        QTest.qWait(200)
        assert window.monthAtTop() == 12
        assert 0 < window.liveMonthCount() < 24
        detail = window.visibleDetail(12)
        assert "Fixture expense" in detail and "INCLUDED IN COSTS ONCE" in detail
        before = window.scrollOffset()
        QTest.qWait(150)
        assert abs(window.scrollOffset() - before) < 1
        window.showMonth(23)
        QTest.qWait(200)
        assert "Fixture expense" in window.visibleDetail(23)
        window.showMonth(12)
        QTest.qWait(200)
        assert window.visibleDetail(12) == detail
        window.choose("SAVINGS GOALS")
        QTest.qWait(200)
        assert window.itemCount() == 0 and window.liveMonthCount() == 0
        print("Finance Plans fixture: virtualized months, scroll and bill details PASS")
    finally:
        window.close()
