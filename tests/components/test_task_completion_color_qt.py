"""Actual checklist pointer and native Canvas pixels, with a disposable delayed owner."""
import os
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QPointF,Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickWindow
from PySide6.QtTest import QTest
app=QGuiApplication([])
engine=QQmlApplicationEngine()
engine.load(QUrl.fromLocalFile(str(Path(__file__).resolve().parents[1]/"fixtures/TaskCompletionColorQt.qml")))
assert engine.rootObjects()
win=engine.rootObjects()[0];QTest.qWait(280)
def find(name):
    children=[win.contentItem()]
    while children:
        i=children.pop()
        if i.objectName()==name and i.isVisible():return i
        children.extend(i.childItems())
    raise AssertionError(name)
mini=find("testedTaskEditor")
def star(id,checked,ink):
    i=find("taskCompletionStar_"+id)
    assert i.property("checked")==checked
    prop="checkedColor" if checked else "uncheckedColor"
    assert i.property(prop).name()==ink
    QTest.qWait(70)
    result=i.grabToImage();QTest.qWait(80);im=result.image()
    assert not im.isNull()
    p=im.pixelColor(im.width()//2,im.height()//2)
    if checked:
        assert p.alpha()>220 and p.name()==ink,(id,p.name(),p.alpha(),ink)
    else:
        assert p.alpha()<20,(id,p.alpha())
        assert any(im.pixelColor(x,y).alpha()>100 and im.pixelColor(x,y).name()==ink
                   for x in range(im.width()) for y in range(im.height())),(id,ink)
def click(id):
    b=find("taskCompletion_"+id)
    p=b.mapToScene(QPointF(b.width()/2,b.height()/2)).toPoint()
    QTest.mouseClick(win,Qt.LeftButton,Qt.NoModifier,p);QTest.qWait(70)
for width in (310,450):
    win.setWidth(width);QTest.qWait(100)
    star("t1",False,"#dcf3fa");star("t2",True,"#c74ec7")
    before=win.property("calls")
    click("t1")
    assert win.property("calls")==before+1 and mini.property("pendingDoneId")=="t1"
    star("t1",True,"#f2be4e");star("t2",True,"#c74ec7")
    click("t1")
    assert win.property("calls")==before+1  # pending click locked, no duplicate
    win.settle(True);QTest.qWait(70)
    assert mini.property("pendingDoneId")==""
    star("t1",True,"#c74ec7")
    click("t1")
    assert win.property("calls")==before+2
    star("t1",False,"#f2be4e")
    win.settle(True);QTest.qWait(70)
    star("t1",False,"#dcf3fa");star("t2",True,"#c74ec7")
    print("TASK_CHECKLIST_NATIVE_COLOR_PASS",width)
# A failed owner receipt must not turn a not-yet-completed task magenta.
click("t1");star("t1",True,"#f2be4e")
win.settle(False);QTest.qWait(70)
assert mini.property("pendingDoneId")==""
star("t1",False,"#dcf3fa")
print("TASK_CHECKLIST_PENDING_FAILURE_PASS")
