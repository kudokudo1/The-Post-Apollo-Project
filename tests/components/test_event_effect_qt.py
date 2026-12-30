import os
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QObject,QUrl,QPoint,Qt,QMetaObject
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlComponent,QQmlEngine
from PySide6.QtTest import QTest
app=QGuiApplication([])
engine=QQmlEngine()
component=QQmlComponent(engine,QUrl.fromLocalFile(str(Path(__file__).with_name("event_effect_qt_harness.qml").resolve())))
window=component.create()
assert window,component.errors()
a=window.findChild(QObject,"a");b=window.findChild(QObject,"b")
def move(x,y):
    QTest.mouseMove(window,QPoint(x,y));QTest.qWait(50)
def color(o):return o.property("contentGlowColor").name()
def opacity(o):return o.property("effectiveContentGlowOpacity")
renderer=a.findChild(QObject,"buttonSampledArtworkGlow")
assert renderer is not None
def paint(ink,alpha):
    assert renderer.property("color").name()==ink and abs(renderer.property("opacity")-alpha)<.001
def invoke(name):assert QMetaObject.invokeMethod(window,name)
QTest.qWait(100);move(210,150)
idle=color(a)
move(90,45)
assert a.property("hovered") and color(a)!="#20ff50"
move(210,150);invoke("activate");assert window.property("applied")
assert color(a)==idle
move(90,45)
assert a.property("hovered") and color(a)=="#20ff50" and abs(opacity(a)-.92)<.001
paint("#20ff50",.92);invoke("wrongTarget");assert window.property("rejected");paint("#20ff50",.92)
QTest.mousePress(window,Qt.LeftButton,pos=QPoint(90,45));QTest.qWait(30)
assert a.property("pressed") and color(a)=="#ff2020" and abs(opacity(a)-.27)<.001
paint("#ff2020",.27)
QTest.mouseRelease(window,Qt.LeftButton,pos=QPoint(90,45));QTest.qWait(30)
assert window.property("clicks")==1 and color(a)=="#20ff50"
move(300,45)
assert color(a)==idle and b.property("hovered") and color(b)!="#20ff50"
move(90,45);invoke("clearFx");assert color(a)!="#20ff50"
print("PASS actual ActionButton hover/press glow renderer properties, pointer and action behavior, isolation and clear")
window.close()
