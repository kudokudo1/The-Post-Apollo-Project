"""Actual native dropdown pointer, keyboard, palette pixels and overflow."""
from pathlib import Path
import os
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QObject,QPointF,Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickWindow
from PySide6.QtTest import QTest

app=QGuiApplication([])
engine=QQmlApplicationEngine()
engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_canvas_combo_harness.qml"))))
assert engine.rootObjects()
window=engine.rootObjects()[0]
QTest.qWait(350)
def find(name):
    todo=[window.contentItem()]
    while todo:
        item=todo.pop()
        if item.objectName()==name:return item
        todo.extend(item.childItems())
    raise AssertionError(name)
def click(name):
    item=find(name)
    p=item.mapToScene(QPointF(item.width()/2,item.height()/2)).toPoint()
    assert 0<=p.x()<window.width() and 0<=p.y()<window.height(),(name,p)
    QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,p)
    QTest.qWait(200)
def menu(name):
    result=window.findChild(QObject,name+"Popup")
    assert result is not None
    return result

click("combo")
assert menu("combo").property("visible")
row=find("comboOption_2")
assert row.property("modelData")=="Grayscale (intent only)"
# Actual distinct star inks across rendered RGB/CMY/gray rows.
img=window.grabWindow()
for row_name,colors in [
    ("comboOption_0",["#d16041","#9ece6a","#5b5fd4"]),
    ("comboOption_1",["#55cfca","#c74ec7","#f2be4e"]),
    ("comboOption_2",["#dcf3fa","#808080","#1b0623"])
]:
    from PySide6.QtGui import QColor
    row=find(row_name); origin=row.mapToScene(QPointF(0,0))
    for i,ink in enumerate(colors):
        target=QColor(ink)
        # Center of each canonical star, away from the outline.
        x=int(origin.x()+10+i*11);y=int(origin.y()+13)
        seen=[img.pixelColor(xx,yy) for xx in range(x-1,x+2) for yy in range(y-1,y+2)]
        assert any(sum(abs(v-t) for v,t in zip((c.red(),c.green(),c.blue()),(target.red(),target.green(),target.blue())))<=15 for c in seen),(row_name,ink,[c.name() for c in seen])
click("comboOption_1")
assert find("combo").property("currentIndex")==1 and not menu("combo").property("visible")
assert window.property("activationCount")==1
click("combo")
QTest.keyClick(window,Qt.Key_Down);QTest.keyClick(window,Qt.Key_Return);QTest.qWait(200)
assert find("combo").property("currentIndex")==2 and not menu("combo").property("visible")
click("combo");QTest.keyClick(window,Qt.Key_Escape);QTest.qWait(150)
assert not menu("combo").property("visible") and find("combo").property("currentIndex")==2
click("overflow")
listview=find("overflowOptions")
assert listview.property("contentHeight")>listview.height()
assert listview.width()<menu("overflow").property("width")-4 # actual reserved star gutter
QTest.keyClick(window,Qt.Key_End);QTest.qWait(150)
last=find("overflowOption_9")
p=last.mapToScene(QPointF(last.width()/2,last.height()/2))
assert 0<=p.x()<window.width() and 0<=p.y()<window.height()
click("overflowOption_9")
assert find("overflow").property("currentIndex")==9 and not menu("overflow").property("visible")
print("SOUL_CANVAS_COMBO_NATIVE_PASS pointer keyboard escape RGB CMY grayscale actual pixels overflow and gutter")
