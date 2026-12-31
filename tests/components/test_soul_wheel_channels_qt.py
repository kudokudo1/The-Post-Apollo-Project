"""Real P3 bottom channels, exact shared ink and canvas expression selection."""
import os
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QPoint,QPointF,Qt,QCoreApplication,QEvent
from PySide6.QtGui import QGuiApplication,QKeyEvent,QWheelEvent
from PySide6.QtQuick import QQuickWindow,QQuickItem
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtTest import QTest
app=QGuiApplication([]);engine=QQmlApplicationEngine()
engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_wheel_channels_harness.qml").resolve())))
assert engine.rootObjects()
win=engine.rootObjects()[0];QTest.qWait(180)
def find(name):
    pending=[win.contentItem()]
    while pending:
        i=pending.pop()
        if i.objectName()==name:return i
        pending.extend(i.childItems())
    raise AssertionError(name)
def click(name):
    item=find(name);p=item.mapToScene(QPointF(item.width()/2,item.height()/2)).toPoint()
    assert item.isVisible(),name
    QTest.mouseClick(win,Qt.LeftButton,Qt.NoModifier,p);QTest.qWait(80)
    return item
def field(prefix,k):return find(f"soulPane3Wheel{prefix}Input_{k}")
def edit(prefix,k,text,submit=True):
    item=click(f"soulPane3Wheel{prefix}Box_{k}")
    i=field(prefix,k)
    assert win.property("shortcutGuard") and i.hasActiveFocus() and i.property("selectedText")==i.property("text"),(prefix,k,i.property("selectedText"),i.property("text"))
    for c in str(text):QCoreApplication.sendEvent(win,QKeyEvent(QEvent.KeyPress,ord(c),Qt.NoModifier,c))
    assert i.property("text")==str(text),(prefix,k,i.property("text"))
    if submit:QTest.keyClick(win,Qt.Key_Return);QTest.qWait(80)
    return i
assert win.createBoard("RGB")
rgb_id=win.property("boardId")
assert win.choose("#123456");QTest.qWait(80)
assert field("Rgb","r").property("text")=="18" and field("Rgb","g").property("text")=="52" and field("Rgb","b").property("text")=="86"
hexitem=find("soulPane3SelectedHex");rbox=find("soulPane3WheelRgbBox_r")
hp=hexitem.mapToScene(QPointF(hexitem.width(),0));rp=rbox.mapToScene(QPointF(0,0))
assert rp.x()>=hp.x() and abs(rp.y()-hp.y())<1,(hp,rp)
n=len(win.property("history").toVariant())
edit("Rgb","r",200);assert win.property("selectedHex")=="#C83456"
assert find("soulPane3SliderValue_r").property("text")=="200"
assert len(win.property("history").toVariant())==n+1
edit("Rgb","g",255,False);assert win.property("selectedHex")=="#C83456";QTest.keyClick(win,Qt.Key_Escape);QTest.qWait(80);assert field("Rgb","g").property("text")=="52"
assert win.selectSlot("secondary") and win.choose("#000000")
edit("Rgb","b",999);assert win.property("selectedHex")=="#0000FF" and win.slotHex("primary")=="#C83456"
assert win.selectSlot("transparent");edit("Rgb","b",255);assert win.property("alpha")==255 and win.property("activeSlot")=="secondary"
edit("Rgb","g",80,False);assert win.selectSlot("primary");QTest.qWait(80);assert not field("Rgb","g").hasActiveFocus() and win.slotHex("secondary")=="#0000FF"
assert win.createBoard("CMYK");cmyk_id=win.property("boardId");assert win.choose("#FFFFFF");QTest.qWait(80)
edit("Cmyk","c",100);assert win.property("selectedHex")=="#00FFFF"
edit("Cmyk","m",30);edit("Cmyk","y",20);edit("Cmyk","k",50)
assert win.property("channels").toVariant()=={"c":100,"m":30,"y":20,"k":50},win.property("channels").toVariant()
assert win.property("selectedHex")=="#005966"
assert win.changeBoard(rgb_id);QTest.qWait(80)
assert field("Rgb","g").property("text")=="89"
assert win.changeBoard(cmyk_id);QTest.qWait(80)
assert field("Cmyk","m").property("text")=="30"
# External RGB selection invalidates retained nonunique device intent.
assert win.choose("#123456");QTest.qWait(80);assert field("Cmyk","k").property("text")!="50"
assert win.selectSlot("secondary")
edit("Cmyk","k",40);assert win.slotHex("primary")=="#123456"
def channel_group(prefix,keys,w,h,inline=False):
    win.resizeWheel(w,h);QTest.qWait(160)
    panel=find("soulPane3ColorWheel");group=find("soulPane3WheelChannelGroup");view=find("soulPane3WheelChannelScroll")
    row=find("soulPane3WheelChannels");boxes=[find(f"soulPane3Wheel{prefix}Box_{k}") for k in keys]
    assert all(abs(b.y()-boxes[0].y())<.01 for b in boxes),[b.y() for b in boxes]
    assert all(boxes[i+1].x()>=boxes[i].x()+boxes[i].width() for i in range(len(boxes)-1))
    assert row.width()==view.property("contentWidth") and row.width()>=sum(b.width() for b in boxes)
    gp=group.mapToItem(panel,QPointF(0,0));assert gp.x()>=0 and gp.y()>=0 and gp.x()+group.width()<=panel.width()+.1 and gp.y()+group.height()<=panel.height()+.1
    if inline:
        hx=find("soulPane3SelectedHex");hp=hx.mapToItem(panel,QPointF(hx.width(),0))
        assert gp.x()>=hp.x() and abs(gp.y()-hp.y())<1,(w,hp,gp)
        assert not group.property("overflow")
    for k in keys:
        f=field(prefix,k);assert f.property("contentWidth")<=f.width()+.1,(w,k,f.property("contentWidth"),f.width())
    return group,view
def wheel_scroll(view,direction):
    p=view.mapToScene(QPointF(view.width()/2,view.height()/2))
    event=QWheelEvent(p,p,QPoint(0,0),QPoint(0,direction*120),Qt.NoButton,Qt.NoModifier,Qt.ScrollPhase.NoScrollPhase,False)
    QCoreApplication.sendEvent(win,event);QTest.qWait(70)
assert win.changeBoard(rgb_id)
channel_group("Rgb","rgb",100,220,True)
channel_group("Rgb","rgb",148,220,True)
channel_group("Rgb","rgb",80,200)
assert win.changeBoard(cmyk_id)
channel_group("Cmyk","cmyk",120,220,True)
channel_group("Cmyk","cmyk",168,220,True)
channel_group("Cmyk","cmyk",80,200)
group,view=channel_group("Cmyk","cmyk",48,170)
assert group.property("overflow") and view.property("contentWidth")>view.width()
wheel=find("soulPane3HsvWheel");assert wheel.width()>=10 and wheel.isVisible(),wheel.width()
before=view.property("contentX")
for _ in range(4):wheel_scroll(view,-1)
assert view.property("contentX")>before and abs(view.property("contentX")-(view.property("contentWidth")-view.width()))<1
edit("Cmyk","k",100);assert win.property("selectedHex")=="#000000"
group,view=channel_group("Cmyk","cmyk",18,210)
assert group.property("overflow")
for _ in range(5):wheel_scroll(view,1)
assert view.property("contentX")==0
edit("Cmyk","c",50)
for _ in range(5):wheel_scroll(view,-1)
assert abs(view.property("contentX")-(view.property("contentWidth")-view.width()))<1
edit("Cmyk","k",100)
print("SOUL_WHEEL_CHANNELS_NATIVE_PASS one atomic RGB/CMYK row, compact inline hex, whole group wrap/overflow scroll, shared ink and native typing")
