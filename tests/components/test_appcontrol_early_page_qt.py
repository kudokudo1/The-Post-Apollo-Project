import os,time,sys
from pathlib import Path
from PySide6.QtCore import QObject,QUrl,QPoint,Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickWindow
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtTest import QTest
app=QGuiApplication([]);engine=QQmlApplicationEngine()
root=Path(__file__).parent/"fixtures/appcontrol_early_page"
engine.addImportPath(str(root));engine.load(QUrl.fromLocalFile(str(root/"EarlyQA.qml")))
assert engine.rootObjects()
w=engine.rootObjects()[0];host=w.findChild(QObject,"fixtureHost");record=w.findChild(QObject,"fixtureRecord")
def obj(name):return w.getItem(name)
def wait(pred,timeout=12000):
 start=time.perf_counter()
 while not pred():
  QTest.qWait(10)
  if (time.perf_counter()-start)*1000>timeout:raise AssertionError("timeout")
 return (time.perf_counter()-start)*1000
def click(item):
 q=w.pointFor(item);QTest.mouseClick(w,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,QPoint(round(q.x()),round(q.y())))
QTest.qWait(100);start=time.perf_counter()
if "--baseline" in sys.argv:
 w.setProperty("baseline",True);w.open();wait(lambda:host.property("window") is not None,30000)
 print(f"APP_CONTROL_SYNTHETIC_BLANK_BASELINE firstOwner={(time.perf_counter()-start)*1000:.1f}ms");sys.exit(0)
w.open()
wait(lambda:obj("appControlEarlySearch") is not None and obj("appControlEarlyPage").property("usefulReady"))
t1=(time.perf_counter()-start)*1000
assert host.property("window") is None
search=obj("appControlEarlySearch");click(search)
# Actual native text input and keyboard selection, not policy invocation.
for key in "unique-phrase":
 QTest.keyClick(w,key)
wait(lambda:len(obj("appControlEarlyPage").property("rows").toVariant())==1)
t_search=(time.perf_counter()-start)*1000
assert host.property("window") is None and host.property("earlyQuery")=="unique-phrase"
QTest.keyClick(w,Qt.Key.Key_Down)
assert host.property("earlyDesktopId")=="org.fixture.App713" and not host.property("earlyActivation")
# Pointer mode change and exact app favorite results before mount.
click(obj("appControlEarlyMode_FAVORITES"))
wait(lambda:len(obj("appControlEarlyPage").property("rows").toVariant())==2)
assert host.property("window") is None
click(obj("appControlEarlyRow_0"))
expected=host.property("earlyDesktopId");assert expected in ("org.fixture.App713","org.fixture.App999")
click(obj("appControlEarlyLaunch"))
assert host.property("earlyActivation") and record.property("applies")==0
t2=(time.perf_counter()-start)*1000
wait(lambda:record.property("applies")==1,timeout=30000)
t3=(time.perf_counter()-start)*1000
receipt=record.property("applied").toVariant()
assert receipt=={"mode":"FAVORITES","query":"","desktopId":expected,"activate":True},receipt
instance=host.property("window");w.close();QTest.qWait(40);w.open();QTest.qWait(40)
assert host.property("window") is instance and record.property("applies")==1
print(f"APP_CONTROL_EARLY_NATIVE_PASS initialUseful={t1:.1f}ms searchResult={t_search:.1f}ms meaningfulInput={t2:.1f}ms syntheticFullMountAndHandoff={t3:.1f}ms")
