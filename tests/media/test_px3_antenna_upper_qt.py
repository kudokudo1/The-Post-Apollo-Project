"""Actual machined fixed/plug/shaft Canvas proof; no real desktop."""
import os
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QPointF,QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlEngine,QQmlComponent
from PySide6.QtQuick import QQuickWindow
from PySide6.QtTest import QTest
app=QGuiApplication([])
engine=QQmlEngine()
component=QQmlComponent(engine,QUrl.fromLocalFile(str(Path(__file__).with_name("px3_antenna_upper_harness.qml").resolve())))
assert not component.isError(),component.errorString()
win=component.create();assert isinstance(win,QQuickWindow)
QTest.qWait(400)
def find(name,root=None):
    items=[root or win.contentItem()]
    while items:
        i=items.pop()
        if i.objectName()==name:return i
        items.extend(i.childItems())
    raise AssertionError(name)
def pos(item,x,y):
    return item.mapToScene(QPointF(x,y)).toPoint()
fixed=find("actualFixed");plug=find("actualPlug")
mouth=fixed.property("contactCenter")
assert mouth==fixed.property("seatedContact")==plug.property("contactCenter")
assert fixed.property("contactOutward")==QPointF(-1,0)
assert fixed.property("mastHingeX")==mouth.x()-9
assert fixed.property("mastHingeY")==mouth.y()
assert pos(fixed,mouth.x(),mouth.y())==pos(plug,mouth.x(),mouth.y())
im=win.grabWindow();assert not im.isNull()
f=find("fixedOnly");p=find("plugOnly");j=find("joined")
def ink(item,dx,dy):
    q=pos(item,mouth.x()+dx,mouth.y()+dy)
    c=im.pixelColor(q)
    return max(c.red(),c.green(),c.blue())
# Separate actual canvases prove negative/positive X at the joint:
# the machined fixed plate extends right into the chassis; the plug stays left.
for dy in (-3,-2,0,2,3):
    assert ink(f,-1,dy)<20,("socket overlaps side plug",dy)
    assert ink(p,1,dy)<20,("plug overlaps side socket",dy)
    assert ink(f,1,dy)>35,("missing side socket",dy)
    assert ink(p,-1,dy)>35,("missing side plug",dy)
    assert ink(j,-1,dy)>35 and ink(j,1,dy)>35
# Direct physical sidewall reach; old upward supporting shelf is absent.
assert ink(f,5.55,0)>35 and ink(f,-7,7)<20
upper=[dy for dy in range(-15,16) if ink(p,-.67,dy/3)>35]
lower=[dy for dy in range(-15,16) if ink(f,.67,dy/3)>35]
assert upper and lower and abs(min(upper)-min(lower))<=1 and abs(max(upper)-max(lower))<=1,(upper,lower)
if os.environ.get("PA_PX3_ANTENNA_SCREENSHOT"):
    assert im.save(os.environ["PA_PX3_ANTENNA_SCREENSHOT"])
print("PX3_SIDE_ANTENNA_NATIVE_PASS",min(upper),max(upper),min(lower),max(lower),"face zero overlap")
