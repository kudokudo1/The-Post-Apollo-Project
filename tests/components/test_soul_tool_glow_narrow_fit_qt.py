"""Actual P1 narrow fit-first rail geometry and pointer regression."""
import os
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QPointF,QPoint,Qt,QCoreApplication
from PySide6.QtGui import QGuiApplication,QWheelEvent
from PySide6.QtQuick import QQuickWindow,QQuickItem
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtTest import QTest
app=QGuiApplication([])
engine=QQmlApplicationEngine()
engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_tool_glow_harness.qml").resolve())))
window=engine.rootObjects()[0]
def find(name):
    pending=[window.contentItem()]
    while pending:
        i=pending.pop()
        if i.objectName()==name:return i
        pending.extend(i.childItems())
    raise AssertionError(name)
names=["soulPaneOneButton"]+[f"soulPaneOneSection_{s}_button_{i}" for s,n in [(2,8),(3,5),(4,9)] for i in range(1,n+1)]+["soulPixelBrushButton"]
for w,h in [(18,480),(22,480),(36,480),(39,540),(36,680),(39,780),(40,480),(48,480),(60,480)]:
    window.resize(300,h+36);window.setProperty("paneWidth",w);QTest.qWait(120)
    pane=find("soulPaneOneContents");v=find("soulPaneOneBodyViewport")
    plan=pane.property("layoutPlan").toVariant()
    core=plan["groups"][:4]
    buttons=[find(n) for n in names]
    assert not pane.property("needsScroll"),(w,h,plan)
    assert all(b.isVisible() and b.width()==b.height()>=16 for b in buttons),(w,h)
    for b in buttons:
        p=b.mapToItem(v,QPointF(0,0))
        assert p.x()>=-.1 and p.y()>=-.1 and p.x()+b.width()<=v.width()+.1 and p.y()+b.height()<=v.height()+.1,(w,h,b.objectName())
    if w<40:
        assert all(g["columns"]==1 and g["spacing"]==1 and g["verticalPadding"]==3 for g in core)
        available=h-plan["heights"][-1]
        expected=min(w-2*max(0,min(3,(w-16)//2)),32,(available-4*6-20)//24)
        assert core[1]["cell"]==expected,(w,h,expected,core)
        assert abs(plan["heights"][0]-core[0]["cell"]-6)<.1
        b1,b2=buttons[1:3]
        a=b1.mapToItem(v,QPointF(0,0));b=b2.mapToItem(v,QPointF(0,0))
        assert abs(b.y()-a.y()-b1.height()-1)<.1
    else:
        assert core[1]["columns"]>=2
    clear=find("soulPaneOneTransparentInk")
    assert clear.isVisible() and 0<=v.height()-clear.mapToItem(v,QPointF(0,clear.height())).y()<=12
    target=find("soulPaneOneSection_4_button_8")
    QTest.mouseClick(window,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,target.mapToScene(QPointF(target.width()/2,target.height()/2)).toPoint())
    QTest.qWait(60)
    assert target.property("selected")
    QTest.mouseClick(window,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,target.mapToScene(QPointF(target.width()/2,target.height()/2)).toPoint())
    QTest.qWait(60)
    if os.environ.get("PA_MANIFEST_OUT"):
        result=pane.grabToImage();QTest.qWait(100)
        assert result.image().save(str(Path(os.environ["PA_MANIFEST_OUT"])/f"p1-{w}x{h}.png"))
    print(w,h,[g["cell"] for g in core],plan["heights"])
window.setProperty("paneWidth",39);window.resize(300,196);QTest.qWait(100)
pane=find("soulPaneOneContents")
assert pane.property("needsScroll") and pane.property("showGutter")
assert find("soulPaneOneBodyScrollbar").property("scrollable")
window.setProperty("paneWidth",18);QTest.qWait(100)
pane=find("soulPaneOneContents");v=find("soulPaneOneBodyViewport")
assert pane.property("needsScroll") and not pane.property("showGutter")
assert any(find(n).isVisible() for n in names)
pos=v.mapToScene(QPointF(v.width()/2,v.height()/2))
for _ in range(14):
    QCoreApplication.sendEvent(window,QWheelEvent(pos,pos,QPoint(0,-100),QPoint(0,-120),Qt.MouseButton.NoButton,Qt.KeyboardModifier.NoModifier,Qt.ScrollPhase.NoScrollPhase,False))
    QTest.qWait(35)
QTest.qWait(200)
assert v.property("contentY")>0 and find("soulPaneOneTransparentInk").isVisible(),v.property("contentY")
print("PASS: real P1 18–60px rail, maximized one-column buttons, reduced spacing, exact footer, pointer and true overflow")
