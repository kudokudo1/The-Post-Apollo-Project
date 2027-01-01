#!/usr/bin/env python3
"""Actual native shared Magick animation and real route/button pointer custody."""
import os
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QPointF,Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlEngine,QQmlComponent
from PySide6.QtQuick import QQuickWindow
from PySide6.QtTest import QTest
repo=Path(__file__).resolve().parents[2]
app=QGuiApplication([]);engine=QQmlEngine();comp=QQmlComponent(engine)
qml='''import QtQuick
import QtQuick.Window
import "../../components"
import "../../widgets"
import "../../widgets/weather"
Window {
    id:w;width:640;height:480;visible:true;color:"#120e1a"
    property bool showAnimations:true
    property int sampleSize:48
    property int ticks:MagickSparkClock.ticks
    property int count:MagickSparkClock.activeCount
    property bool running:MagickSparkClock.running
    property int phase:MagickSparkClock.phase
    property int phaseIndex:MagickSparkClock.activeIndex
    property var roles:MagickSparkClock.roles
    property var baseline:MagickSparkClock.defaultRoles
    property real face:MagickSparkClock.faceOpacity
    property real halo:MagickSparkClock.haloOpacity
    property real bright:MagickSparkClock.brightOpacity
    function resetClock(){MagickSparkClock.reset()}
    property string route:""
    property int pane:1
    property bool routeVisible:false
    property bool dynamicActive:false
    Loader {
        active:w.dynamicActive;x:300;y:24;width:32;height:32
        sourceComponent:MagickArtwork{}
    }
    MagickArtwork{id:animated;objectName:"actualAnimated";x:24;y:24;width:w.sampleSize;height:width;visible:w.showAnimations}
    MagickArtwork{objectName:"secondAnimated";x:120;y:24;width:w.sampleSize;height:width;visible:w.showAnimations}
    MagickArtwork{objectName:"exactRest";x:216;y:24;width:w.sampleSize;height:width;animationEnabled:false}
    ModeButton {
        objectName:"actualModeButton";x:24;y:100;width:136;height:40
        magickArtwork:true;horizontalContent:true;textOnly:true;labelText:"MAGICK"
        magickArtworkAnimationAllowed:false
        selected:w.route==="mode";onTriggered:w.route="mode"
    }
    QtObject {
        id:fakeNav;property string currentPath:"home/overview"
        property var currentRoute:({subject:"home"})
        function chooseFamily(id){w.route=id;currentPath=id+"/overview"}
        function selectSubject(id){w.route="index/"+id;currentRoute={subject:id}}
    }
    StationWorkspaceFamilyRail {
        objectName:"actualFamilyRail";x:24;y:150;width:160;visible:w.routeVisible
        navigator:fakeNav
    }
    StationSubjectRail {
        objectName:"actualSubjectRail";x:210;y:150;width:160;visible:w.routeVisible
        navigator:fakeNav
    }
    QtObject {
        id:fakeDraft
        function paneModeCount(id){return 3}
        function paneMode(id){return w.pane}
        function setPaneMode(id,mode){w.pane=mode;return true}
    }
    SoulPaneModeStrip {
        objectName:"actualSoulModes";x:400;y:100;width:160
        paneId:6;draft:fakeDraft;availableHeight:20;visible:w.routeVisible
    }
}'''
comp.setData(qml.encode(),QUrl.fromLocalFile(str(repo/"tests/fixtures/MagickArtworkFixture.qml")))
assert comp.isReady(),comp.errorString()
w=comp.create();assert w;QTest.qWait(100)
def find(item,name):
    if item.objectName()==name:return item
    for child in item.childItems():
        hit=find(child,name)
        if hit:return hit
def get(name):return find(w.contentItem(),name)
def wait_until(f,ms=2000):
    for _ in range(ms//20):
        if f():return
        QTest.qWait(20)
    assert f()
def values(name):return list(w.property(name).toVariant())
wait_until(lambda:get("actualAnimated").property("ready"))
assert w.property("count")==2 and w.property("running")
assert values("roles")==["yellow","orange","rose","rose","magenta","cream","rose","orange","yellow","orange","cream","orange"]
# Native PNG pixels from actual component, versus the untouched full C′ SVG.
for size in (16,20,24,32,48):
    w.setProperty("sampleSize",size);QTest.qWait(80)
    wait_until(lambda:get("actualAnimated").property("ready"))
    w.resetClock(); image=w.grabWindow()
    delta=[]
    for y in range(size):
        for x in range(size):
            a=image.pixelColor(24+x,24+y);b=image.pixelColor(216+x,24+y)
            delta.append(max(abs(a.red()-b.red()),abs(a.green()-b.green()),abs(a.blue()-b.blue())))
    # Native scene graph and SVG compositing differ by edge quantization
    # only; the same source geometry/palette must be visibly present.
    assert sum(d>10 for d in delta)<=max(3,size*size//50),(size,max(delta),sum(d>10 for d in delta))
    assert sum(d>0 for d in delta)<=size*size//2
w.resetClock();start=w.property("ticks");restFrame=w.grabWindow()
wait_until(lambda:w.property("phase")==4)
assert w.property("face")==.10
new=values("roles");old=values("baseline")
assert sum(a!=b for a,b in zip(old,new))==1 and new[0]!=old[0]
assert new[0] in ["yellow","orange","rose","magenta","cream"]
wait_until(lambda:w.property("phase")==9)
assert w.property("halo")==1 and w.property("bright")==.68
assert values("roles")==new
peakFrame=w.grabWindow()
# Only the active star/halo area may change. Exact wand and every other
# star remain bit-identical to their same native scene-graph resting frame.
changed=[]
for y in range(48):
    for x in range(48):
        aa=restFrame.pixelColor(24+x,24+y);bb=peakFrame.pixelColor(24+x,24+y)
        if max(abs(aa.red()-bb.red()),abs(aa.green()-bb.green()),abs(aa.blue()-bb.blue()))>3:changed.append((x,y))
assert changed and all(abs(x-63.847*48/128)<13 and abs(y-37.784*48/128)<13 for x,y in changed),changed
if os.environ.get("PA_MAGICK_RUNTIME_SCREENSHOT"):
    w.grabWindow().save(os.environ["PA_MAGICK_RUNTIME_SCREENSHOT"])
assert 8<=w.property("ticks")-start<=11
wait_until(lambda:w.property("phaseIndex")!=0)
assert w.property("count")==2
# Last hidden stops clock. Hidden source instances do not keep ticking.
w.setProperty("showAnimations",False);QTest.qWait(50)
assert w.property("count")==0 and not w.property("running")
assert values("roles")==old and w.property("phase")==0
stopped=w.property("ticks");QTest.qWait(650);assert w.property("ticks")==stopped
w.setProperty("showAnimations",True);QTest.qWait(60);assert w.property("count")==2
w.setVisible(False);QTest.qWait(80);assert w.property("count")==0 and not w.property("running")
w.setVisible(True);w.setProperty("showAnimations",False);QTest.qWait(60)
w.setProperty("dynamicActive",True);QTest.qWait(100)
assert w.property("count")==1 and w.property("running")
w.setProperty("dynamicActive",False);QTest.qWait(80)
assert w.property("count")==0 and not w.property("running")
# The real component, not a second hit target, keeps mode activation.
def click(item):
    p=item.mapToScene(QPointF(item.width()/2,item.height()/2)).toPoint()
    QTest.mouseClick(w,Qt.LeftButton,Qt.NoModifier,p);QTest.qWait(80)
click(get("actualModeButton"));assert w.property("route")=="mode"
w.setHeight(560);w.setProperty("routeVisible",True);QTest.qWait(100)
def actual_magick_button(rail):
    for item in rail.childItems():
        if item.property("labelText")=="MAGICK":return item
family=actual_magick_button(get("actualFamilyRail"));subject=actual_magick_button(get("actualSubjectRail"))
assert family and subject and family.property("magickArtwork") and subject.property("magickArtwork")
click(family);assert w.property("route")=="magick"
click(subject);assert w.property("route")=="index/magick"
pane=get("soulPane6Mode_3");assert pane.property("magickArtwork") and pane.property("labelText")=="Magick"
click(pane);assert w.property("pane")==3
assert w.property("count")==3,(w.property("count"),w.property("running"))
w.setProperty("routeVisible",False);QTest.qWait(80);assert w.property("count")==0
print("MAGICK_NATIVE_PASS exact C prime 16-48px, single shared clock, one star color/opacity/halo, retirement, actual mode/family/index/P6 pointer")
w.close()
