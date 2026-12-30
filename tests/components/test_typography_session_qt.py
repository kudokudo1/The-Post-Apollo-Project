import os
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QObject,QUrl,QPoint,QPointF,Qt,QMetaObject
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlComponent,QQmlEngine
from PySide6.QtQuick import QQuickItem,QQuickWindow
from PySide6.QtTest import QTest
app=QGuiApplication([])
engine=QQmlEngine()
component=QQmlComponent(engine,QUrl.fromLocalFile(str(Path(__file__).with_name("typography_session_harness.qml").resolve())))
window=component.create()
assert window,component.errors()
def prop(name):return window.property(name)
def var(value):return value.toVariant() if hasattr(value,"toVariant") else value
def find(name):return window.findChild(QObject,name)
def act(name):assert QMetaObject.invokeMethod(window,name);QTest.qWait(10)
session=find("creationStationTypographySession");draft=find("creationStationFontDraft")
QTest.qWait(100)
assert not session.property("dirty"),var(session.property("document"))
act("edit")
assert session.property("dirty")
act("accept")
assert not session.property("dirty"),(var(session.property("document")),var(session.property("cleanDocument")))
assert var(session.property("sourceRef"))["id"]=="font"
assert find("creationStationFontSample").property("color").name()=="#4231cc"
assert find("creationStationFontEffectsSample").property("color").name()=="#1322ff"
assert find("creationStationFontEffectsGlow").property("solidColor").name()=="#ff3511"
draft.setProperty("size",30)
assert session.property("dirty")
act("reload")
assert not session.property("dirty") and draft.property("size")==23
tab=find("creationStationFontSavedTab")
point=tab.mapToScene(QPointF(tab.width()/2,tab.height()/2))
QTest.mouseClick(window,Qt.LeftButton,pos=QPoint(round(point.x()),round(point.y())));QTest.qWait(40)
pane=find("creationStationTypographyCatalog")
assert pane and pane.property("visible")
window.setProperty("bound",True);QTest.qWait(10)
assert not var(session.property("document"))
assert find("creationStationTypographyCatalog") is None
print("TYPOGRAPHY_SESSION_QT_PASS exact preview/preset, dirty reload, actual Saved tab, bound refusal")
window.close()
