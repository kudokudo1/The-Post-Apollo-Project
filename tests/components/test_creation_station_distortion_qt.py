#!/usr/bin/env python3
"""Actual native image displacement, source alpha, neutral and lifecycle."""
import os
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl, Qt,QObject
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlComponent, QQmlEngine
from PySide6.QtQuick import QQuickWindow,QQuickItem
from PySide6.QtTest import QTest
ROOT=Path(__file__).resolve().parents[2]
app=QGuiApplication([])
engine=QQmlEngine()
component=QQmlComponent(engine)
component.setData(b'''
import QtQuick
import QtQuick.Window
import "../../widgets"
import "../../widgets/CreationStationDistortionRecipe.js" as Recipe
Window {
 width:192;height:128;visible:true;color:"#173A24"
 property alias warp:warp
 function kind(k,s){const r=Recipe.defaults();r.kind=k;r.strength=s;warp.recipe=r}
 CreationStationDistortionRenderer {
  id:warp; objectName:"warp"; anchors.fill:parent
  Rectangle {x:20;y:12;width:145;height:100;color:"#17294B";border.color:"#FFFFFF";border.width:3;radius:12}
  Rectangle {x:45;y:31;width:12;height:62;color:"#FFFFFF"}
  Rectangle {x:65;y:31;width:65;height:12;color:"#EF4A8A"}
  Rectangle {x:65;y:81;width:65;height:12;color:"#00D7EA"}
  Rectangle {x:132;y:31;width:12;height:62;color:"#FF981F"}
 }
}
''',QUrl.fromLocalFile(str(ROOT/"tests/components/x.qml")))
assert component.status()==QQmlComponent.Ready,component.errors()
window=component.create()
assert window,component.errors()
warp=window.findChild(QObject,"warp")
def image():
    QTest.qWait(180)
    return window.grabWindow()
def diff(a,b):
    return sum(a.pixel(x,y)!=b.pixel(x,y) for y in range(a.height()) for x in range(a.width()))
warp.setProperty("elapsedMs",1000)
baseline=image()
assert baseline.pixelColor(50,50).name()=="#ffffff"
assert baseline.pixelColor(4,4).name()=="#173a24"
for kind in ("glitch","ripple","twist","burst","manifest"):
    window.kind(kind,800)
    warp.setProperty("elapsedMs",350)
    for _ in range(40):
        if warp.property("ready"):break
        QTest.qWait(50)
    assert warp.property("ready"),kind
    a=image()
    assert diff(a,baseline)>500,(kind,diff(a,baseline))
    # An opaque central source area must not acquire a perforated tile grid.
    assert all(a.pixelColor(x,y).name()!="#173a24" for y in range(56,72) for x in range(82,110)),kind
    warp.setProperty("elapsedMs",540)
    b=image()
    assert diff(a,b)>100,(kind,diff(a,b))
    warp.setProperty("elapsedMs",1000)
    assert diff(image(),baseline)==0,kind
    window.kind(kind,0)
    warp.setProperty("elapsedMs",350)
    assert diff(image(),baseline)==0,kind
window.kind("twist",1000)
warp.setProperty("elapsedMs",250)
QTest.qWait(200)
warp.setVisible(False)
QTest.qWait(80)
assert not warp.property("active") and not warp.property("ready")
warp.setProperty("elapsedMs",500)
assert not warp.property("grabbing")
print("DISTORTION_NATIVE_PASS five pixel warps, exact neutral, hidden releases capture")
window.close()

# Exercise the actual shared editor controls, not a second simulated UI.
import tempfile
from PySide6.QtCore import QPointF,QPoint
with tempfile.TemporaryDirectory() as temp:
    stub=Path(temp)/"Quickshell";stub.mkdir()
    (stub/"qmldir").write_text("module Quickshell\nStub 1.0 Stub.qml\nLazyLoader 1.0 LazyLoader.qml\n")
    (stub/"Stub.qml").write_text("import QtQuick\nItem {}\n")
    (stub/"LazyLoader.qml").write_text("import QtQuick\nLoader { id: deferred; default property alias body: deferred.sourceComponent }\n")
    engine.addImportPath(temp)
    editor=QQmlComponent(engine)
    editor.setData(b'''
import QtQuick
import QtQuick.Window
import "../../widgets"
Window {
 id:editorWindow;width:420;height:400;visible:true;color:"#200A2E"
 property int plays:0
 property real time:250
 CreationStationDistortionPane {
  objectName:"editor";anchors.fill:parent
  elapsedMs:editorWindow.time
  onRecipeEdited:value=>recipe=value
  onPlayRequested:editorWindow.plays++
  onScrubRequested:t=>editorWindow.time=t
 }
}
''',QUrl.fromLocalFile(str(ROOT/"tests/components/x.qml")))
    assert editor.status()==QQmlComponent.Ready,editor.errors()
    view=editor.create();assert view,editor.errors()
    QTest.qWait(150)
    def find(name):
        def walk(item):
            if item.objectName()==name:return item
            if isinstance(item,QQuickItem):
                for c in item.childItems():
                    result=walk(c)
                    if result:return result
            return None
        item=view.findChild(QObject,name) or walk(view.contentItem())
        assert item,name
        return item
    pane=find("editor")
    def click(name,fraction=.5):
        item=find(name);p=item.mapToScene(QPointF(item.width()*fraction,item.height()/2))
        QTest.mouseClick(view,Qt.LeftButton,Qt.NoModifier,QPoint(round(p.x()),round(p.y())))
        QTest.qWait(140)
    def doc():return pane.property("recipe").toVariant()
    for kind in ("glitch","ripple","twist","burst","manifest"):
        click("creationStationDistortionMode_"+kind)
        assert doc()["kind"]==kind
    for key in ("strength","frequency","centerX","centerY","durationMs"):
        before=doc()[key]
        click("creationStationDistortionParameter_"+key,.81)
        assert doc()[key]!=before,key
    click("creationStationDistortionEase_out")
    assert doc()["easing"]=="out"
    click("creationStationDistortionPlay")
    assert view.property("plays")==1
    click("creationStationDistortionScrub",.65)
    assert view.property("time")!=250
    print("DISTORTION_EDITOR_NATIVE_PASS pointer modes, parameters, play/scrub owner signals")
    view.close()
