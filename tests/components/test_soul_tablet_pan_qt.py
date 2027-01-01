#!/usr/bin/env python3
"""Real Qt tablet + mouse delivery through the exact viewport gesture handlers.

This focused cloud fixture extracts the production QML handlers; its mark
sink records input without requiring Quickshell. SoulPressureNative.qml
separately exercises the complete document/renderer and real workspace.
"""
import os
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
os.environ.setdefault("QT_QUICK_BACKEND", "software")
from PySide6.QtCore import Qt, QEvent, QPointF, QPoint, QUrl, QCoreApplication, QObject
from PySide6.QtGui import QGuiApplication, QPointingDevice, QInputDevice, QTabletEvent, QMouseEvent
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtTest import QTest

source = (Path(__file__).resolve().parents[2] / "widgets/SoulArtboardViewport.qml").read_text()
a = source.index("                        MouseArea{\n                            id:mouseInk")
b = source.index("                        TapHandler{\n                            enabled:!view.doc.transformActive", a)
handlers = source[a:b]
a = source.index("    property var tabletInkOwner:")
b = source.index("    readonly property bool selectActive:", a)
contact_properties = source[a:b]
pan_policy = next(line.strip() for line in source.splitlines() if line.startswith("    interactive:viewRotation"))
assert "!view.tabletInkContact" in pan_policy

qml = '''import QtQuick
import QtQuick.Window
Window {
 id:w;width:400;height:300;visible:true
 Flickable {
  id:view;objectName:"testView";anchors.fill:parent
  contentWidth:1200;contentHeight:900;contentX:200;contentY:150
  property real viewRotation:0
  property bool viewMirrorX:false
  property bool viewMirrorY:false
  property var penProfile:null
  property bool penDiagnosticsActive:false
  property bool blendActive:false
  property bool brushActive:true
  property bool rightEyeHeld:false
  property bool brushSizingActive:false
  property alias doc:doc
  property var drawingTools:({activeStrokeKey:"1:1",activeStroke:{thickness:1}})
  boundsBehavior:Flickable.StopAtBounds
''' + contact_properties + pan_policy + '''
  function startInk(host,p,penPoint,straight,defer){
    doc.starts++;doc.samples=[[p.x,penPoint?.pressure??null]];doc.deferred=!!defer;return true;
  }
  function addInk(host,p,penPoint,defer){doc.samples=doc.samples.concat([[p.x,penPoint?.pressure??null]]);}
  QtObject {
   id:doc;objectName:"testDoc"
   property bool transformActive:false;property bool pendingRaster:false
   property var tabletStrokePreviews:[]
   property int starts:0;property int commits:0;property int cancels:0;property int deferredCommits:0
   property var samples:[];property bool deferred:false
   function commitStroke(){commits++}
   function cancelStroke(){cancels++}
   function finishDeferredStroke(cancelled){if(cancelled)cancels++;else deferredCommits++;}
  }
  Item{id:boardHost;parent:view;x:20;y:20;width:360;height:260;property string modelData:"fixture"
''' + handlers + '''
  }
 }
}
'''
app = QGuiApplication([])
engine = QQmlApplicationEngine()
engine.loadData(qml.encode(), QUrl("file:///SoulTabletPan.qml"))
assert engine.rootObjects()
w = engine.rootObjects()[0]
v = w.findChild(QObject, "testView")
doc = w.findChild(QObject, "testDoc")
handler = w.findChild(QObject, "soulBrushDrag_fixture")
QTest.qWait(40)
dev = QPointingDevice("Synthetic pressure witness", 7312, QInputDevice.DeviceType.Stylus,
    QPointingDevice.PointerType.Pen, QInputDevice.Capability.Position | QInputDevice.Capability.Pressure, 1, 3)
tick = 100
def mouse(t, x, y, synthesized=False):
    global tick
    pos = QPointF(x, y)
    event = QMouseEvent([QEvent.MouseButtonPress,QEvent.MouseMove,QEvent.MouseButtonRelease][t],
        pos,pos,pos,Qt.LeftButton if t!=1 else Qt.NoButton,
        Qt.NoButton if t==2 else Qt.LeftButton,Qt.NoModifier,
        Qt.MouseEventSynthesizedByQt if synthesized else Qt.MouseEventNotSynthesized)
    tick += 1; event.setTimestamp(tick); QCoreApplication.sendEvent(w,event)
def tablet(t, x, y, pressure, companion=True):
    global tick
    pos=QPointF(x,y)
    event=QTabletEvent([QEvent.TabletPress,QEvent.TabletMove,QEvent.TabletRelease][t],
        dev,pos,pos,pressure,0,0,0,0,0,Qt.NoModifier,
        Qt.LeftButton if t!=1 else Qt.NoButton,Qt.NoButton if t==2 else Qt.LeftButton)
    tick += 1; event.setTimestamp(tick); QCoreApplication.sendEvent(w,event)
    if companion: mouse(t,x,y,True)
    QTest.qWait(10)
def sample():
    return doc.property("samples").toVariant()
def pan():
    return v.property("contentX"),v.property("contentY")
def contact():
    return v.property("tabletInkContact")
def counts():
    return [doc.property(k) for k in ("starts","commits","cancels","deferredCommits")]

initial = pan()
tablet(0,100,100,.2)
assert contact() and handler.property("pressed") and len(sample())==1
for i,p in enumerate([.3,.5,.8,1],1):
    tablet(1,100+30*i,100,p)
    assert contact() and pan()==initial
assert [p[0] for p in sample()]==[80,110,140,170,200]
assert [round(p[1],3) for p in sample()]==[.2,.3,.5,.8,1]
tablet(2,220,100,0)
assert not contact() and counts()==[1,1,0,0] and pan()==initial
# Native-only contact, same-position pressure change is not dropped.
tablet(0,100,100,.2,False);tablet(1,100,100,.6,False);tablet(2,100,100,0,False)
assert not contact() and counts()==[2,2,0,0]
assert [round(p[1],3) for p in sample()]==[.2,.6]
# Drag across board boundary, then release: no pan or stranded contact.
tablet(0,100,100,.2);tablet(1,130,100,.3);tablet(1,385,100,.8);tablet(2,385,100,0)
assert not contact() and counts()==[3,3,0,0] and pan()==initial
# Deferred Raster contact has same pan protection, independent of pending mark.
doc.setProperty("pendingRaster",True)
for i in range(3):
    tablet(0,100+i*30,100,.25);tablet(1,110+i*30,100,.8);tablet(2,110+i*30,100,0)
assert not contact() and counts()==[6,3,0,3] and pan()==initial
doc.setProperty("pendingRaster",False)
# Tool change cancels exactly once; no ghost grab remains after release.
tablet(0,100,100,.2);tablet(1,130,100,.3);v.setProperty("brushActive",False);QTest.qWait(10)
assert not contact() and counts()==[7,3,1,3]
tablet(2,130,100,0)
assert counts()==[7,3,1,3]
# Hand/blank pan remains native after stylus contact is retired.
mouse(0,100,100)
for x in [130,160,190,220,250]:
    mouse(1,x,100);QTest.qWait(20)
mouse(2,250,100);QTest.qWait(20)
assert pan()!=initial and counts()==[7,3,1,3]
v.cancelFlick();v.setProperty("brushActive",True)
before=pan()
QTest.mousePress(w,Qt.LeftButton,Qt.NoModifier,QPoint(100,100));QTest.qWait(10)
QTest.mouseMove(w,QPoint(130,100),10);QTest.mouseMove(w,QPoint(160,100),10)
QTest.mouseRelease(w,Qt.LeftButton,Qt.NoModifier,QPoint(160,100));QTest.qWait(10)
assert counts()==[8,4,1,3] and pan()==before and not contact()
print("SOUL_TABLET_PAN_QT_PASS mixed pressure, native-only, outside release, deferred contacts, cancellation, Hand pan, mouse stroke")
