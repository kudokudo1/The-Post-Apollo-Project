"""Actual Qt right-panel readouts, selection reset and scoped subscription."""
import os
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen");os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QPointF,QUrl,Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickWindow
from PySide6.QtTest import QTest
app=QGuiApplication([]);engine=QQmlApplicationEngine()
engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("cpuplus_cpu_detail_harness.qml").resolve())))
assert engine.rootObjects()
w=engine.rootObjects()[0];assert isinstance(w,QQuickWindow)
QTest.qWait(300)
def walk(root):
    yield root
    for child in root.childItems():yield from walk(child)
def item(name,root=None):
    pending=[root if root is not None else w.contentItem()]
    while pending:
        i=pending.pop()
        if i.objectName()==name:return i
        pending.extend(i.childItems())
    raise AssertionError(name)
def click(i):
    p=i.mapToItem(w.contentItem(),QPointF(i.width()/2,i.height()/2)).toPoint()
    QTest.mouseClick(w,Qt.LeftButton,Qt.NoModifier,p);QTest.qWait(100)
pane=item("cpuplusCpuActuatorPane")
assert w.property("acquisitions")==1
assert item("cpuplusPsi_cpu_some").property("value")==12.5
assert item("cpuplusPsi_cpu_full").property("value")==None and item("cpuplusPsi_cpu_full").property("explanation")=="N/A // HOST"
assert item("cpuplusPsi_memory_full").property("value")==.5
assert item("cpuplusPsi_io_full").property("value")==None
# Central visible row is the actual selected PID/birth source, not a
# second candidate inventory or a synthetic selection action.
view=item("actualCpuMonitor")
rows=[r for r in walk(view) if r.objectName()=="systemMonitorContributorRow"]
def data(r):
    raw=r.property("modelData");return raw.toVariant() if hasattr(raw,"toVariant") else raw
exact=next(r for r in rows if data(r)["pid"]==42)
unverified=next(r for r in rows if data(r)["pid"]==44)
button=item("systemMonitorContributorGoTo",exact);bad=item("systemMonitorContributorGoTo",unverified)
assert button.property("label")=="THREADS" and button.property("available") and not bad.property("available")
click(bad);assert w.property("selectedCalls")==0 and w.property("acquisitions")==1
click(button);target=w.property("target");target=target.toVariant() if hasattr(target,"toVariant") else target
assert w.property("selectedCalls")==1 and target=={"pid":42,"startTicks":500,"comm":"quickshell"}
assert button.property("selected") and w.property("acquisitions")==2 and item("cpuplusCpuThread_43").isVisible()
assert item("cpuplusCpuThread_43").y()<item("cpuplusCpuThread_42").y()
clear=item("cpuplusCpuThreadClear")
scroll=item("cpuplusCpuDetailScroll");vp=item("neonScrollPaneViewport",scroll)
# Actual scroll target is visible before pointer rather than bypassing UI.
pos=clear.mapToItem(vp,QPointF(0,0));vp.setProperty("contentY",max(0,pos.y()-100));QTest.qWait(100)
click(clear);assert w.property("target")==None and w.property("acquisitions")==3
w.setProperty("cpuContributorOpen",False);w.resize(200,280);QTest.qWait(100);assert vp.property("contentHeight")>vp.height()
assert item("neonScrollPaneTrack",scroll).isVisible()
w.setProperty("open",False);QTest.qWait(120)
assert w.property("releases")==1;before=w.property("acquisitions");QTest.qWait(300);assert w.property("acquisitions")==before
print("CPUPLUS_CPU_DETAIL_NATIVE_PASS host PSI, actual thread rows, pointer Clear, compact rail and no hidden acquisition")
