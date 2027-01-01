"""Actual native shared PX-5 Eject visual parity and unavailable input."""
import os
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QPointF,Qt,QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickWindow
from PySide6.QtTest import QTest
app=QGuiApplication([]);engine=QQmlApplicationEngine()
engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("media_eject_key_harness.qml"))))
assert engine.rootObjects()
w=engine.rootObjects()[0];QTest.qWait(250)
def walk(i):
    yield i
    for c in i.childItems():yield from walk(c)
def find(name):return next(i for i in walk(w.contentItem()) if i.objectName()==name)
prior=find("priorEject");key=find("sharedEject");glyph=find("mediaDeckEjectArtwork")
assert glyph.property("symbol")=="eject"
def grab(i):
    g=i.grabToImage();QTest.qWait(80);im=g.image();assert not im.isNull();return im
def same():
    a,b=grab(prior),grab(key)
    assert a.size()==b.size()
    assert a==b,"shared Eject altered actual existing PX-5 face"
def point(i):return i.mapToScene(QPointF(i.width()/2,i.height()/2)).toPoint()
for admitted,retain,warning in [(False,False,False),(True,False,False),(False,True,False),(True,False,True)]:
    w.setProperty("admitted",admitted);w.setProperty("retainLight",retain);w.setProperty("warning",warning)
    QTest.mouseMove(w,QPointF(195,110).toPoint());QTest.qWait(110);same()
w.setProperty("admitted",False);w.setProperty("retainLight",False);QTest.qWait(50)
QTest.mouseClick(w,Qt.LeftButton,Qt.NoModifier,point(key));QTest.qWait(35);assert w.property("actions")==0
w.setProperty("admitted",True);QTest.qWait(50)
QTest.mousePress(w,Qt.LeftButton,Qt.NoModifier,point(key));QTest.qWait(30);assert key.property("pressed")
assert glyph.property("ink").name()=="#1b0623"
QTest.mouseRelease(w,Qt.LeftButton,Qt.NoModifier,point(key));QTest.qWait(50);assert w.property("actions")==1
print("MEDIA_EJECT_NATIVE_PASS original PX-5 four native state faces pixel-identical; one available action and unavailable refusal")
