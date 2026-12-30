import os
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QObject,QUrl,QPoint,QPointF,Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlComponent,QQmlEngine
from PySide6.QtQuick import QQuickItem
from PySide6.QtTest import QTest
app=QGuiApplication([])
engine=QQmlEngine()
component=QQmlComponent(engine,QUrl.fromLocalFile(str(Path(__file__).with_name("interaction_transition_qt_harness.qml").resolve())))
window=component.create()
assert window,component.errors()
def get(name):
    def walk(item):
        if item.objectName()==name:return item
        for child in item.childItems():
            hit=walk(child)
            if hit is not None:return hit
    o=walk(window.contentItem())
    assert o is not None,name
    return o
def point(obj):
    return obj.mapToScene(QPointF(obj.width()/2,obj.height()/2)).toPoint()
def move(p,ms=10):
    QTest.mouseMove(window,p);QTest.qWait(ms)
def click(name):
    p=point(get(name));QTest.mouseClick(window,Qt.LeftButton,pos=p);QTest.qWait(30)
def alpha():return button.property("effectiveContentGlowOpacity")
def ink():return button.property("contentGlowColor").name()
pane=get("creationStationInteractionPane")
button=get("interactionPreviewButton")
renderer=button.findChild(QObject,"buttonSampledArtworkGlow")
assert renderer is not None
outside=QPoint(495,440);bp=point(button)
QTest.qWait(100);move(outside)
assert abs(alpha()-.08)<.01
move(bp,80)
early=alpha()
assert button.property("hovered") and .08<early<.94,early
assert abs(renderer.property("opacity")-early)<.01
# Reverse while still in motion; no jump to the nominal hover endpoint.
move(outside,25)
assert alpha()<.94 and alpha()>0.08,alpha()
QTest.qWait(350);assert abs(alpha()-.08)<.02
move(bp,440);assert abs(alpha()-.94)<.02
QTest.mousePress(window,Qt.LeftButton,pos=bp);QTest.qWait(55)
assert button.property("pressed") and .3<alpha()<.94,alpha()
QTest.mouseRelease(window,Qt.LeftButton,pos=bp);QTest.qWait(35)
assert .3<alpha()<.94
QTest.qWait(320);assert abs(alpha()-.94)<.02
assert pane.property("clicks")==1
move(outside,350)
# Author state color and outgoing easing with actual control clicks.
click("interactionState-hover")
click("interactionColor-yellow")
click("interactionEdge-hover-enter")
click("interactionEase-linear")
move(bp,420);assert ink()=="#ffff00" and abs(alpha()-.94)<.02
assert renderer.property("color").name()=="#ffff00"
move(outside,350)
assert get("unrelated").property("contentGlowColor").name()!="#ffff00"
click("interactionReset")
move(bp,440);assert ink()=="#00ffff"
window.close()
print("PASS real owner pointer entry, interrupted reversal, press/release, authoring controls and rendered glow isolation")
