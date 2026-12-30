"""Actual Pane 4 mode switching and shared set/header/footer with History recall."""
from pathlib import Path
import os,json
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QPointF,Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickWindow
from PySide6.QtTest import QTest
app=QGuiApplication([]);engine=QQmlApplicationEngine()
engine.load(QUrl.fromLocalFile(str(Path(__file__).resolve().parents[1]/"fixtures/SoulColorHistorySetNative.qml")))
assert engine.rootObjects();window=engine.rootObjects()[0];QTest.qWait(250)
def find(n):
 items=[window.contentItem()]
 while items:
  i=items.pop()
  if i.objectName()==n:return i
  items.extend(i.childItems())
 raise AssertionError(n)
def click(n):
 i=find(n);assert i.isVisible(),n
 p=i.mapToScene(QPointF(i.width()/2,i.height()/2)).toPoint()
 assert 0<=p.x()<window.width() and 0<=p.y()<window.height(),(n,p)
 QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,p);QTest.qWait(100)
def state():return json.loads(window.state())
# In Mode1, add current blue to destination set 1, without saving.
click("soulPane4CornerButton_1");assert state()["colors"][0]["hex"]=="#0000FF" and state()["dirty"]
click("soulPane4Mode_2");assert state()["mode"]==2 and find("soulPane4ColorHistory").isVisible()
assert find("soulPane4TopButton_1").isVisible() and find("soulPane4TopButton_2").isVisible() and find("soulPane4CornerButton_1").isVisible()
assert state()["history"][1]["hex"]=="#FF0000"
click("soulColorHistoryChip_1");assert state()["ink"]=="#FF0000"
click("soulPane4CornerButton_1");assert [v["hex"] for v in state()["colors"]]==["#0000FF","#FF0000"] and window.property("writes")==0
click("soulPane4Mode_1");assert state()["mode"]==1 and find("soulColorSetSwatch_1").isVisible()
assert state()["dirty"]
# Destination and gear are identical when switching back to History.
click("soulPane4Mode_2");click("soulPane4TopButton_1");assert find("soulColorSetGearMenu").isVisible()
click("soulPane4TopButton_1");assert find("soulPane4ColorHistory").isVisible()
click("soulPane4Choice");QTest.keyClick(window,Qt.Key_Down);QTest.keyClick(window,Qt.Key_Return);QTest.qWait(100)
assert state()["id"]=="set-2" and state()["colors"]==[] and state()["dirty"]
click("soulPane4CornerButton_1");assert state()["colors"][0]["hex"]=="#FF0000"
click("soulPane4TopButton_2");assert window.property("writes")==1 and not state()["dirty"]
assert [[c["hex"] for c in s["colors"]] for s in state()["record"]["sets"][:2]]==[["#0000FF","#FF0000"],["#FF0000"]]
print("SOUL_HISTORY_SET_NATIVE_PASS real mode1/mode2 shared controls, History recall/add, destination choice, gear, retained dirty set and entire top Save")
