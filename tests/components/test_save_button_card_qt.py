"""Actual native SD SVG at shared SaveButton device pixel sizes, states and caller surfaces."""
from pathlib import Path
import math
import os
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QPointF,Qt,QPoint
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickWindow
from PySide6.QtTest import QTest
app=QGuiApplication([]);engine=QQmlApplicationEngine()
engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("save_button_card_harness.qml").resolve())))
assert engine.rootObjects();window=engine.rootObjects()[0];QTest.qWait(250)
def walk(i):
    yield i
    for c in i.childItems():yield from walk(c)
def find(n):return next(i for i in walk(window.contentItem()) if i.objectName()==n)
def pos(i):return i.mapToScene(QPointF(i.width()/2,i.height()/2)).toPoint()
def raster(button):
    art=next(i for i in walk(button) if i.objectName()=="saveButtonCardArtwork")
    assert art.property("source").toString().endswith("/assets/icons/save-card.svg")
    assert art.width()<=button.property("artworkFaceWidth") and art.height()<=button.property("artworkFaceHeight")
    assert abs(art.width()/art.height()-56/72)<.14 # only whole-device-pixel quantization
    g=art.grabToImage();QTest.qWait(65);im=g.image();assert not im.isNull()
    pw=art.property("paintedWidth")*im.width()/art.width()
    ph=art.property("paintedHeight")*im.height()/art.height()
    # The actual original white right outline from y=34..46 of the SVG
    # has no notch there. Exclude the inner cyan border at x~54/56.
    x0=max(0,math.floor((im.width()-pw)/2+pw*.90))
    y0=max(0,math.ceil((im.height()-ph)/2+ph*.44))
    y1=min(im.height(),math.floor((im.height()-ph)/2+ph*.61)+1)
    assert y1>y0 and x0<im.width()
    vals=[]
    for y in range(y0,y1):
        vals.append(max((im.pixelColor(x,y).alpha() for x in range(x0,im.width())
                         if min(im.pixelColor(x,y).red(),im.pixelColor(x,y).green(),im.pixelColor(x,y).blue())>100),default=0))
    assert min(vals)>16,(button.objectName(),button.width(),button.height(),window.devicePixelRatio(),vals)
    # The entire physical artwork face fits within the button's own host.
    a=art.mapToItem(button,QPointF(0,0));assert a.x()>=0 and a.y()>=0
    assert a.x()+art.width()<=button.width()+.001 and a.y()+art.height()<=button.height()+.001
    assert art.property("sourceSize").width()==art.property("pixelWidth")
    assert art.property("sourceSize").height()==art.property("pixelHeight")
for idx in range(9):
    b=find("save_"+str(idx));raster(b)
    QTest.mouseMove(window,pos(b));QTest.qWait(50);assert b.property("hovered");raster(b)
    QTest.mousePress(window,Qt.LeftButton,Qt.NoModifier,pos(b));QTest.qWait(40);assert b.property("pressed");raster(b)
    QTest.mouseRelease(window,Qt.LeftButton,Qt.NoModifier,pos(b));QTest.qWait(40)
    b.setProperty("selected",True);QTest.qWait(40);raster(b)
assert window.property("saves")==9
# Refit the actual mounted component on a rail size change.
resized=find("save_0");resized.setWidth(25.5);resized.setHeight(23.5);QTest.qWait(100);raster(resized)
resized.setWidth(18);resized.setHeight(18);QTest.qWait(100);raster(resized)
# Actual New Canvas disabled preset button and Creation Station real catalog
# button instantiation (only archive endpoint mocked to prevent writes).
new=find("soulNewPresetSave");assert not new.property("available");raster(new)
before=window.property("saves");QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,pos(new));assert window.property("saves")==before
typ=find("creationStationTypographySave");assert typ.property("available");raster(typ)
QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,pos(typ));QTest.qWait(50);assert window.property("typographySaves")==1
print("SAVE_CARD_NATIVE_PASS exact SVG right silhouette at 9 caller sizes, real idle/hover/press/selected, actual New Canvas and Creation Station Save, device scale",window.devicePixelRatio())
