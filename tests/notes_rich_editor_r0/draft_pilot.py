"""Synthetic R1a input and save lifecycle pilot; no live Notes store."""
import os
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
import json
from pathlib import Path
from PySide6.QtCore import QPoint, QUrl, Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtTest import QTest

app=QGuiApplication([])
results={}
def run(name, fn):
    engine=QQmlApplicationEngine()
    engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("DraftPilot.qml"))))
    assert engine.rootObjects(), "pilot load failed"
    w=engine.rootObjects()[0]
    w.show()
    QTest.qWait(80)
    def get(key): return w.property(key)
    def click(x,y):
        QTest.mouseClick(w,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,QPoint(x,y))
        QTest.qWait(25)
    def task(index):
        w.setProperty("probeIndex",-1)
        w.setProperty("probeIndex",index)
        QTest.qWait(25)
        point=get("probeCenter").toPoint()
        assert point.x()>0 and point.y()>0
        click(point.x(),point.y())
    def command(n):
        w.setProperty("command",0)
        w.setProperty("command",n)
        QTest.qWait(25)
    try:
        fn(get,click,task,command)
        results[name]={"pass":True}
    except Exception as exc:
        results[name]={"pass":False,"error":repr(exc)}
    finally:
        w.close()
        engine.deleteLater()
        QTest.qWait(20)

def draft_only(g,c,t,k):
    original=g("storedBody")
    t(1)
    assert g("dirty") and g("completed")==1
    assert g("draft")==original.replace("  - [ ] Same","  - [x] Same")
    assert g("storedBody")==original and g("saveCalls")==0
    c(50,25)
    assert not g("readMode")
    c(50,25)
    assert g("readMode") and g("completed")==1 and g("saveCalls")==0

def save_pending(g,c,t,k):
    t(0)
    desired=g("draft")
    c(145,25)
    assert g("pendingAction")=="update" and g("saveCalls")==1
    assert g("storedBody")!=desired and g("dirty")
    t(1)
    c(145,25)
    c(245,25)
    assert g("draft")==desired and g("saveCalls")==1 and g("editorOpen")
    k(1)
    assert g("storedBody")==desired and not g("dirty") and g("openedRevision")==8

def conflict(g,c,t,k):
    t(0)
    desired=g("draft")
    k(4)
    c(145,25)
    assert g("feedback")=="SAVE REJECTED" and g("pendingAction")==""
    assert g("draft")==desired and g("dirty") and g("storedBody")!=desired

def discard(g,c,t,k):
    t(1)
    c(245,25)
    assert g("discardArmed") and g("editorOpen") and g("dirty")
    c(245,25)
    assert not g("editorOpen") and g("saveCalls")==0
    k(5)
    assert g("editorOpen") and not g("dirty") and g("completed")==0

def fail(g,c,t,k):
    t(0)
    desired=g("draft")
    c(145,25)
    k(2)
    assert g("feedback")=="SAVE FAILED" and g("dirty") and g("draft")==desired
    assert g("saveCalls")==1 and g("pendingAction")==""

def unknown(g,c,t,k):
    t(0)
    desired=g("draft")
    c(145,25)
    k(3)
    assert g("feedback")=="UNKNOWN // HOLD" and not g("writable")
    c(145,25)
    c(245,25)
    t(1)
    assert g("saveCalls")==1 and g("draft")==desired and g("editorOpen") and g("dirty")

for name,fn in [("draft_only_mode_switch",draft_only),("explicit_save_pending_ack",save_pending),("revision_conflict_retains_draft",conflict),("two_step_discard_reopen",discard),("failed_save_retains_draft",fail),("uncertain_save_hold_no_retry",unknown)]:
    run(name,fn)
print(json.dumps(results,indent=2),flush=True)
raise SystemExit(0 if all(v["pass"] for v in results.values()) else 1)
