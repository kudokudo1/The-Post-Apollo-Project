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
engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_p3_footer_harness.qml").resolve())))
assert engine.rootObjects()
win=engine.rootObjects()[0];QTest.qWait(180)
def find(name):
    pending=[win.contentItem()]
    while pending:
        i=pending.pop()
        if i.objectName()==name:return i
        pending.extend(i.childItems())
    raise AssertionError(name)
def absent(name):
    try:find(name);return False
    except AssertionError:return True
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
assert win.choose("#123456")
QTest.qWait(180)
footer=find("soulPane3InkFooter");hexitem=find("soulPane3SelectedHex")
def coordinates(item):
    p=item.mapToScene(QPointF(0,0));return (p.x(),p.y(),item.width(),item.height())
def raster(item):
    grab=item.grabToImage();QTest.qWait(170)
    image=grab.image();assert not image.isNull()
    return image
def check_mode(w,h):
    win.resizeWheel(w,h);win.mode(1);QTest.qWait(170)
    strip=find("soulPane3ControlStrip");wheel=find("soulPane3HsvWheel");rail=find("soulPane3PickerShapeRail")
    before=(coordinates(footer),coordinates(hexitem),coordinates(find("soulPane3WheelChannelGroup")),coordinates(strip))
    assert strip.isVisible() and rail.property("columns")==4 and rail.isVisible()
    assert absent("soulPane3Slider_h")
    assert abs(rail.width()-max(strip.width(),46))<.15 and strip.height()==24
    assert wheel.mapToScene(QPointF(0,wheel.height())).y()<=strip.mapToScene(QPointF(0,0)).y()+.1
    assert abs(strip.mapToScene(QPointF(0,strip.height())).y()-footer.mapToScene(QPointF(0,0)).y())<.1
    for j,shape in enumerate(("star","square","triangle","circle")):
        button=find("soulPane3PickerShape_"+shape);assert button.isVisible() and abs(button.x()-j*(button.width()+rail.property("spacing")))<.1
        assert abs(button.y())<.1 and button.width()>=10
        click("soulPane3PickerShape_"+shape);assert button.property("selected")
    prior=raster(hexitem) if w==240 else None
    win.mode(2);QTest.qWait(170)
    assert find("soulPane3InkFooter") is footer and find("soulPane3SelectedHex") is hexitem and find("soulPane3ControlStrip") is strip
    assert (coordinates(footer),coordinates(hexitem),coordinates(find("soulPane3WheelChannelGroup")),coordinates(find("soulPane3ControlStrip")))==before
    assert hexitem.isVisible() and hexitem.property("text")==win.property("selectedHex")
    if prior is not None:
        after=raster(hexitem)
        assert prior==after and any(after.pixelColor(x,y).alpha()>0 for y in range(after.height()) for x in range(after.width()))
    hue=find("soulPane3Slider_h");slider=find("soulPane3SliderWorkspace")
    assert hue.property("horizontalLayout") and hue.width()>hue.height()
    strip=find("soulPane3ControlStrip")
    assert abs(hue.width()-strip.width())<.1 and absent("soulPane3PickerShapeRail")
    assert slider.mapToScene(QPointF(0,slider.height())).y()<=strip.mapToScene(QPointF(0,0)).y()+.1
    assert abs(strip.mapToScene(QPointF(0,strip.height())).y()-footer.mapToScene(QPointF(0,0)).y())<.1
    return hue
for w,h in ((240,300),(148,220),(100,220),(48,170)):check_mode(w,h)
hue=check_mode(170,310)
def child(item,name):
    if item.objectName()==name:return item
    for c in item.childItems():
        result=child(c,name)
        if result is not None:return result
gradient=child(hue,"selectorHorizontalSemanticTrack");assert gradient and gradient.isVisible()
paint=raster(gradient);colors=[paint.pixelColor(x,paint.height()//2) for x in range(paint.width())]
assert all(any(getattr(c,channel)()>180 and getattr(c,other)()<100 for c in colors) for channel,other in (("red","blue"),("green","red"),("blue","green")))
before=hue.property("currentValue")
point=hue.mapToScene(QPointF(hue.width()*.22 if before>179 else hue.width()*.78,hue.height()/2)).toPoint()
QTest.mouseClick(win,Qt.LeftButton,Qt.NoModifier,point);QTest.qWait(150)
assert abs(hue.property("currentValue")-before)>1,(before,hue.property("currentValue"))
hue.forceActiveFocus();before=hue.property("currentValue")
QTest.keyClick(win,Qt.Key_Right);QTest.qWait(100)
assert hue.property("currentValue")==min(359,before+1),(before,hue.property("currentValue"))
edit("Rgb","g",127);assert win.property("selectedHex")[3:5]=="7F"
coords=coordinates(hexitem)
assert win.selectSlot("transparent");QTest.qWait(100)
assert coordinates(hexitem)==coords and hexitem.property("text")=="TRANSPARENT"
edit("Rgb","g",128);assert win.property("alpha")==255
assert win.createBoard("CMYK");QTest.qWait(150);assert win.choose("#FFFFFF")
check_mode(168,240)
edit("Cmyk","c",70);assert win.property("channels").toVariant()["c"]==70
assert win.createBoard("Grayscale");QTest.qWait(150)
check_mode(100,220)
edit("Gray","gray",127);assert win.property("selectedHex")=="#7F7F7F"
win.mode(1);QTest.qWait(150);assert field("Gray","gray").property("text")=="127"
print("SOUL_P3_FIXED_FOOTER_PASS persistent actual footer RGB/CMYK/gray edits, identical mode coordinates, compact/wide, mode-specific full-width bottom band, four Wheel shape buttons, Slider Hue gradient pointer and keys")
