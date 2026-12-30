"""Actual Soul wheel, RGB/HSV sliders and history swatch recall share one ink owner."""
import os
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QPointF,Qt,QCoreApplication,QPoint
from PySide6.QtGui import QGuiApplication,QWheelEvent
from PySide6.QtQuick import QQuickWindow,QQuickItem
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtTest import QTest
app=QGuiApplication([]);engine=QQmlApplicationEngine()
engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_color_history_harness.qml").resolve())))
win=engine.rootObjects()[0];QTest.qWait(200)
def find(name):
    pending=[win.contentItem()]
    while pending:
        i=pending.pop()
        if i.objectName()==name:return i
        pending.extend(i.childItems())
    raise AssertionError(name)
def history():return win.property("history").toVariant()
def click(item,x=None,y=None):
    p=item.mapToScene(QPointF(item.width()/2 if x is None else x,item.height()/2 if y is None else y)).toPoint()
    QTest.mouseClick(win,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,p);QTest.qWait(80)
assert history()==[]
assert win.choose("#FF0000") and len(history())==1
assert win.choose("#FF0000") and len(history())==1
wheel=find("soulPane3HsvWheel")
cx=wheel.property("centerX");cy=wheel.property("centerY");r=wheel.property("outerRadius")-4
p=wheel.mapToScene(QPointF(cx+r,cy)).toPoint();q=wheel.mapToScene(QPointF(cx,cy+r)).toPoint()
QTest.mousePress(win,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,p)
QTest.mouseMove(win,q,30);QTest.qWait(100)
assert len(history())==1
QTest.mouseRelease(win,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,q);QTest.qWait(100)
assert len(history())==2 and history()[0]["hex"]==win.property("selectedHex")
# Actual channel wheel input records one genuine selection rather than linked RGB/HSV updates.
row=find("soulPane3SliderRow_v");pos=row.mapToScene(QPointF(row.width()/2,row.height()/2))
QCoreApplication.sendEvent(win,QWheelEvent(pos,pos,QPoint(),QPoint(0,-120),Qt.MouseButton.NoButton,Qt.KeyboardModifier.NoModifier,Qt.ScrollPhase.NoScrollPhase,False));QTest.qWait(100)
assert len(history())==3 and history()[0]["hex"]==win.property("selectedHex")
assert win.sample(0,0,0,255) and history()[0]["hex"]=="#000000"
assert win.selectSlot("transparent") and history()[0]["alpha"]==0 and history()[1]["alpha"]==255
assert win.selectSlot("transparent") and len(history())==5
QTest.qWait(100)
# Recall real black and transparent as distinct colours via actual P4 buttons.
click(find("soulColorHistoryChip_1"))
assert win.property("selectedHex")=="#000000" and win.property("selectedAlpha")==255,(win.property("selectedHex"),win.property("selectedAlpha"),history(),find("soulColorHistoryChip_1").property("modelData"))
assert find("soulPane3SelectedHex").property("text")=="#000000"
click(find("soulColorHistoryChip_1"))
assert win.property("selectedAlpha")==0 and find("soulPane3SelectedHex").property("text")=="TRANSPARENT"
assert win.selectSlot("secondary") and win.property("frontSlot")=="secondary"
assert win.choose("#123456") and history()[0]["hex"]=="#123456"
# A wheel drag that begins while transparent must not append old underlying
# ink or intermediate states.
assert win.selectSlot("transparent")
n=len(history());win.beginGesture();assert win.dragInk(.1,1,1) and win.dragInk(.2,1,1) and len(history())==n
win.finishGesture();assert len(history())==n+1
for i in range(100):assert win.choose(f"#{i:02X}56AB")
assert len(history())==64 and history()[0]["hex"]=="#6356AB"
assert find("soulColorHistoryScrollbar").property("scrollable")
assert not win.choose("#bad")
print("PASS: genuine actual wheel gesture, channel wheel, eyedropper/slot commit routes, black and transparency recall, exact shared ink and bounded 64 newest-first history")
