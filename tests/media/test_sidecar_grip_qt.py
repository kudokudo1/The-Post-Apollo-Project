"""Real native pointer and cancellation witness for a two-axis sidecar grip."""
import os
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QObject,QPoint,QUrl,Qt,qInstallMessageHandler
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickWindow
from PySide6.QtQml import QQmlComponent,QQmlEngine
from PySide6.QtTest import QTest
ROOT=Path(__file__).resolve().parents[2]
app=QGuiApplication([])
messages=[]
qInstallMessageHandler(lambda m,c,s:messages.append(s))
engine=QQmlEngine()
component=QQmlComponent(engine)
component.setData(b'''
import QtQuick
import QtQuick.Window
import "../../widgets"
Window {
 width:180;height:150;visible:true
 SidecarTelescopingGrip {
  objectName:"grip";moduleName:"Synthetic";x:20;y:20;width:80;height:45
  travelLimit:90;sideLimit:80;requestedSide:8;requestedTravel:12
 }
}
''',QUrl.fromLocalFile(str(ROOT/"tests/media/sidecar-fixture.qml")))
assert component.status()==QQmlComponent.Ready,component.errors()
window=component.create()
assert isinstance(window,QQuickWindow)
grip=window.findChild(QObject,"grip")
def pose():return grip.property("previewPose")
def committed():return grip.property("requestedSide"),grip.property("requestedTravel")
QTest.qWait(100)
QTest.mousePress(window,Qt.LeftButton,Qt.NoModifier,QPoint(34,34))
QTest.mouseMove(window,QPoint(60,60),40);QTest.qWait(40)
assert grip.property("moved") and grip.property("railDragging")
assert pose().x()>8 and pose().y()>12
assert committed()==(8,12)
grip.setEnabled(False);QTest.qWait(20)
assert not grip.property("moved") and not grip.property("railDragging")
assert (pose().x(),pose().y())==(-1,-1)
assert committed()==(8,12)
QTest.mouseRelease(window,Qt.LeftButton,Qt.NoModifier,QPoint(60,60))
grip.setEnabled(True)
QTest.mousePress(window,Qt.LeftButton,Qt.NoModifier,QPoint(34,34))
QTest.mouseMove(window,QPoint(61,61),40)
QTest.mouseRelease(window,Qt.LeftButton,Qt.NoModifier,QPoint(61,61))
QTest.qWait(40)
assert committed()==(35,39),committed()
assert not grip.property("railDragging") and (pose().x(),pose().y())==(-1,-1)
assert not any("Invalid write to global property" in m or "ReferenceError" in m for m in messages),messages
print("SIDECAR_GRIP_NATIVE_PASS two-axis drag, disable cancellation, exact retained commit")
window.close()
