"""Actual Qt right-panel readouts, selection reset and scoped subscription."""
import os
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen");os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QPoint,QPointF,QUrl,Qt
from PySide6.QtGui import QGuiApplication,QColor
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
# Real status geometry remains unchanged across retained-sample freshness
# transitions at both ordinary and compact widths. No new owner demand.
def verify_pressure_layout():
    status=item("cpuplusPsiStatus");row=item("cpuplusPsi_cpu_some")
    bar=item("cpuplusPsi_cpu_someBar");fill=item("cpuplusPsi_cpu_someFill")
    def geometry():
        return (status.height(),row.mapToItem(pane,QPointF(0,0)).y(),
                bar.mapToItem(pane,QPointF(0,0)).y(),bar.width(),bar.height())
    before=w.property("acquisitions");initial=geometry()
    assert status.property("stateText")=="LAST COMPLETE"
    assert "210 ms" in status.property("intervalText")
    w.setProperty("sampleLoading",True);QTest.qWait(80)
    assert status.property("stateText")=="UPDATING, LAST COMPLETE"
    assert item("cpuplusPsiFreshnessText").property("text")=="UPDATING, LAST COMPLETE"
    assert "UPDATING, LAST COMPLETE // INTERVAL // 210 ms" in status.property("fullReadout")
    assert geometry()==initial
    w.setProperty("sampleLoading",False);QTest.qWait(80)
    assert status.property("stateText")=="LAST COMPLETE" and geometry()==initial
    assert w.property("acquisitions")==before
    assert status.height()==28 and bar.height()==24
    assert fill.x()==3 and fill.y()==3 and fill.height()==18
    assert abs(fill.width()-(bar.width()-6)*.125)<.01
    unknown=item("cpuplusPsi_cpu_fullFill")
    assert unknown.width()==0
    # Actual offscreen render: semantic one-pixel rim, independent black
    # inset, stronger measured fill, and subdued known track.
    QTest.mouseMove(w,QPoint(0,0));QTest.qWait(30)
    image=w.grabWindow();assert not image.isNull()
    def pixel(x,y):
        p=bar.mapToItem(w.contentItem(),QPointF(x,y))
        ratio=image.devicePixelRatio()
        return image.pixelColor(int(p.x()*ratio),int(p.y()*ratio))
    rim=pixel(.5,12);gap=pixel(1.5,12)
    filled=pixel(4.5,12);track=pixel(bar.width()*.65,12)
    assert rim==bar.property("borderColor"),(rim.name(),bar.property("borderColor").name())
    assert gap==bar.parentItem().property("color"),(gap.name(),bar.parentItem().property("color").name())
    assert filled.red()>track.red()>gap.red(), (filled.name(),track.name(),gap.name())
verify_pressure_layout()
# Every resource, both SOME/FULL, inherits its own canonical palette;
# distinguish the readings by their labels, not by unrelated hues.
def verify_resource_colors():
    image=w.grabWindow();assert not image.isNull()
    def sample(bar,x,y):
        p=bar.mapToItem(w.contentItem(),QPointF(x,y))
        ratio=image.devicePixelRatio()
        return image.pixelColor(int(p.x()*ratio),int(p.y()*ratio))
    def distance(a,b):
        return sum((x-y)**2 for x,y in zip(a.getRgb()[:3],b.getRgb()[:3]))
    for key,ink in (("cpu","#ed981a"),("memory","#c74ec7"),("io","#55cfca")):
        expected=QColor(ink)
        for kind in ("some","full"):
            name="cpuplusPsi_"+key+"_"+kind
            row=item(name);bar=item(name+"Bar");fill=item(name+"Fill")
            assert row.property("ink")==expected and bar.property("borderColor")==expected
            assert fill.property("color").name()==expected.name()
            rim=sample(bar,.5,12);gap=sample(bar,1.5,12);track=sample(bar,bar.width()*.65,12)
            assert rim==expected,(name,rim.name(),expected.name())
            assert gap==bar.parentItem().property("color")
            if row.property("value") is None:
                assert fill.width()==0 and track==gap,(name,track.name(),gap.name())
            else:
                assert fill.width()>1,name
                measured=sample(bar,3.5,12)
                assert distance(measured,expected)<distance(track,expected)<distance(gap,expected),(name,measured.name(),track.name(),gap.name())
verify_resource_colors()
# A changed observed fraction updates the numeric value immediately and
# follows the existing presentation-only gauge motion without a new poll.
memory=item("cpuplusPsi_memory_some")
meter=item("cpuplusPsi_memory_someBar");memory_fill=item("cpuplusPsi_memory_someFill")
before=w.property("acquisitions");w.setProperty("memorySome",60.)
QTest.qWait(40);assert memory.property("value")==60
QTest.qWait(300)
assert abs(memory_fill.width()-(meter.width()-6)*.6)<.01
assert w.property("acquisitions")==before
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
vp.setProperty("contentY",0);QTest.qWait(100);verify_pressure_layout()
w.setProperty("open",False);QTest.qWait(120)
assert w.property("releases")==1;before=w.property("acquisitions");QTest.qWait(300);assert w.property("acquisitions")==before
print("CPUPLUS_CPU_DETAIL_NATIVE_PASS host PSI, stable compact/wide freshness, CPU orange, memory magenta, I/O cyan inset meter pixels, observed motion, actual thread rows, pointer Clear, compact rail and no hidden acquisition")
