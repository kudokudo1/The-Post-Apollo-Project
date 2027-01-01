"""Real SystemMonitorView app/CPU++ contributor presentation, synthetic records only."""
import os,time,statistics
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QPointF,QPoint,Qt,QCoreApplication
from PySide6.QtGui import QGuiApplication,QWheelEvent
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickWindow
from PySide6.QtTest import QTest
app=QGuiApplication([]);engine=QQmlApplicationEngine()
engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("system_contributor_churn_harness.qml").resolve())))
assert engine.rootObjects()
h=engine.rootObjects()[0];QTest.qWait(400)
def walk(i):
    yield i
    for c in i.childItems():yield from walk(c)
def find(root,name):
    return next(x for x in walk(root) if x.objectName()==name)
def view(which):
    return find(h.contentItem(),which)
def rows(v):
    return [x for x in walk(v) if x.objectName()=="systemMonitorContributorRow"]
def scroll(v):return find(v,"systemMonitorContributorScroll")
def samples(which,n=5):
    v=view(which);s=scroll(v);times=[]
    for _ in range(n):
        t=time.process_time();h.publish(False,False);QTest.qWait(150);times.append(round((time.process_time()-t)*1000,2))
    return {"rows":len(rows(v)),"count":s.property("count"),"height":s.height(),"content":s.property("contentHeight"),"cpuMs":times,"median":statistics.median(times)}
a=samples("actualAppMonitor");print("SYSTEM_CONTRIBUTOR_APP",a)
h.setProperty("cpuOpen",True);QTest.qWait(250)
b=samples("actualAppMonitor");print("SYSTEM_CONTRIBUTOR_BOTH_APP",b)
print("SYSTEM_CONTRIBUTOR_BOTH_CPU",len(rows(view("actualCpuMonitor"))))
# Native real view remains one bounded list (all observed records preserved).
assert a["count"]==b["count"]==144 and a["rows"]<25 and b["rows"]<25,(a,b)
assert a["height"]<=480 and b["content"]>b["height"]*8
assert len(rows(view("actualCpuMonitor")))<25
appView=view("actualAppMonitor");s=scroll(appView)
def data(row):
    raw=row.property("modelData")
    return raw.toVariant() if hasattr(raw,"toVariant") else raw
def row_for(pid):return next(r for r in rows(appView) if data(r).get("pid")==pid)
first=row_for(2000);first_holder=first.property("holder")
old=data(first)["valueText"];h.publish(False,False);QTest.qWait(80)
assert row_for(2000)==first and first.property("holder")==first_holder and data(first)["valueText"]!=old
h.publish(True,False);QTest.qWait(100)
assert row_for(2000).property("index")==1 and row_for(2000).property("holder")==first_holder
# A changed process birth must never inherit an old retained holder.
h.publish(False,True);QTest.qWait(100)
new=row_for(2000);assert new.property("holder")!=first_holder and data(new)["startTicks"]==9999
outer=find(h.contentItem(),"actualAppOuter")
outer.setProperty("contentY",max(0,min(float(outer.property("contentHeight"))-outer.height(),s.mapToItem(outer,QPointF(0,0)).y()+float(outer.property("contentY"))-8)))
QTest.qWait(100)
point=s.mapToScene(QPointF(s.width()/2,s.height()/2))
assert 0<=point.y()<h.height(),point
before=float(s.property("contentY"));outerBefore=float(outer.property("contentY"))
wheel=QWheelEvent(point,point,QPoint(0,0),QPoint(0,-480),Qt.NoButton,Qt.NoModifier,Qt.NoScrollPhase,False)
QCoreApplication.sendEvent(h,wheel);QTest.qWait(200)
assert float(s.property("contentY"))>before+1 and abs(float(outer.property("contentY"))-outerBefore)<2
# Real scrollbar pointer moves a virtualized list to its last records.
bar=find(appView,"systemMonitorContributorBar")
assert bar.isVisible() and bar.activeHandleExtent()>0
start=bar.mapToScene(QPointF(bar.width()/2,bar.handleY()+bar.activeHandleExtent()/2)).toPoint()
end=bar.mapToScene(QPointF(bar.width()/2,bar.height()-1)).toPoint()
QTest.mousePress(h,Qt.LeftButton,Qt.NoModifier,start)
QTest.mouseMove(h,end,50)
QTest.mouseRelease(h,Qt.LeftButton,Qt.NoModifier,end);QTest.qWait(250)
assert any(data(r).get("pid")==2143 for r in rows(appView)),(s.property("contentY"),[data(r).get("pid") for r in rows(appView)])
# Exact actual final row TERM click goes through fixture-only receipt owner.
last=row_for(2143);term=find(last,"systemMonitorContributorTerm")
assert term.property("canKill")
pos=term.mapToScene(QPointF(term.width()/2,term.height()/2)).toPoint()
assert 0<=pos.y()<h.height(),pos
QTest.mouseClick(h,Qt.LeftButton,Qt.NoModifier,pos);QTest.qWait(80)
pending=h.pending();pending=pending.toVariant() if hasattr(pending,"toVariant") else pending
assert pending["pid"]==2143 and pending["startTicks"]==563,pending
# Display closure cancels review and discards inactive holders; still-open
# CPU++ keeps the complete current source and its independent viewport.
h.setProperty("appOpen",False);QTest.qWait(100)
assert s.property("count")==0 and len(rows(appView))==0
pending=h.pending();pending=pending.toVariant() if hasattr(pending,"toVariant") else pending
assert pending is None and scroll(view("actualCpuMonitor")).property("count")==144
h.setProperty("appOpen",True);QTest.qWait(150);assert s.property("count")==144 and len(rows(appView))<25
print("SYSTEM_CONTRIBUTOR_NATIVE_PASS stable exact identities; actual wheel, drag, last row TERM receipt/cancel; inactive retirement and independent CPU++")
