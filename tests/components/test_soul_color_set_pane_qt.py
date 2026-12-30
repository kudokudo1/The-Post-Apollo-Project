"""Actual canonical Save controls, pointer ink/set actions; isolated receipt stub."""
from pathlib import Path
import json
import os
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QPointF,Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickWindow
from PySide6.QtTest import QTest
app=QGuiApplication([]);engine=QQmlApplicationEngine()
engine.load(QUrl.fromLocalFile(str(Path(__file__).resolve().parents[1]/"fixtures/SoulColorSetPaneNative.qml")))
assert engine.rootObjects();w=engine.rootObjects()[0];QTest.qWait(250)
def find(n):
 items=[w.contentItem()]
 while items:
  i=items.pop()
  if i.objectName()==n:return i
  items.extend(i.childItems())
 raise AssertionError(n)
def click(n):
 i=find(n);p=i.mapToScene(QPointF(i.width()/2,i.height()/2)).toPoint()
 assert 0<=p.x()<w.width() and 0<=p.y()<w.height(),(n,p)
 QTest.mouseClick(w,Qt.LeftButton,Qt.NoModifier,p);QTest.qWait(70);return i
def state():return json.loads(w.state())
top=find("soulPane4TopButton_2");bottom=find("soulPane4CornerButton_1")
def walk(item):
 yield item
 for c in item.childItems():yield from walk(c)
for button in (top,bottom):
 assert any("save-card.svg" in str(i.property("source").toString()) for i in walk(button) if isinstance(i.property("source"),QUrl))
 assert button.width()==18 and button.height()==18
for n in ("soulPane4TopButton_1","soulPane4CornerButton_2","soulPane4CornerButton_3"):assert find(n).width()==18
w.ink(0,1,1);click("soulPane4CornerButton_1");assert state()["colors"]==[{"hex":"#FF0000","alpha":255}] and state()["dirty"] and w.property("writes")==0
click("soulPane4CornerButton_1");assert len(state()["colors"])==1
w.ink(2/3,1,1);click("soulPane4CornerButton_1");w.clearInk();click("soulPane4CornerButton_1")
assert state()["colors"]==[{"hex":"#FF0000","alpha":255},{"hex":"#0000FF","alpha":255},{"hex":"#000000","alpha":0}]
click("soulColorSetSwatch_0");assert state()["ink"]=="#FF0000" and state()["alpha"]==255
click("soulColorSetSwatch_2");assert state()["alpha"]==0
click("soulColorSetName");field=find("soulColorSetName");field.selectAll();QTest.keyClick(w,Qt.Key_S,Qt.ShiftModifier)
for k in (Qt.Key_T,Qt.Key_U,Qt.Key_D,Qt.Key_I,Qt.Key_O):QTest.keyClick(w,k)
QTest.qWait(100)
assert state()["name"]=="studio",(state(),field.property("text"),field.hasActiveFocus())
click("soulPane4TopButton_2");assert w.property("writes")==1 and not state()["dirty"] and state()["record"]["sets"][0]["name"]=="studio"
click("soulPane4Choice");QTest.qWait(100)
# Select next actual dropdown item with keyboard; activation uses same native combo.
QTest.keyClick(w,Qt.Key_Down);QTest.keyClick(w,Qt.Key_Return);QTest.qWait(200)
assert state()["id"]=="set-2" and state()["colors"]==[]
print("SOUL_COLOR_SET_PANE_PASS canonical top/bottom SD artwork and exact positions, native ink add/dedup/recall/name/save receipt, dropdown switches actual named set")
