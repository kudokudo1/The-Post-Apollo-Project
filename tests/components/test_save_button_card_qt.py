"""Actual native SD SVG at shared SaveButton device pixel sizes, states and caller surfaces."""
from pathlib import Path
import math
import os
import tempfile
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QPointF,Qt,QPoint
from PySide6.QtGui import QGuiApplication,QImage,QPainter
from PySide6.QtSvg import QSvgRenderer
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickWindow
from PySide6.QtTest import QTest
ROOT=Path(__file__).resolve().parents[2]
original=(ROOT/"assets/icons/save-card.svg").read_text()
assert (ROOT/"assets/icons/save-card-light-face.svg").read_text()==original.replace('Z" stroke="#ffffff" stroke-width="1.15"/>','Z" stroke="#ffffff" stroke-width="2.2"/>',1)
app=QGuiApplication([]);engine=QQmlApplicationEngine()
# Both upright artwork assets are genuinely transparent, before any control
# background or 180° saved-state transform. Preserve the original ink.
for asset in ("save-card.svg","save-card-light-face.svg"):
    native=QSvgRenderer(str(ROOT/"assets/icons"/asset))
    assert native.isValid()
    im=QImage(560,720,QImage.Format_ARGB32_Premultiplied);im.fill(Qt.transparent)
    painter=QPainter(im);native.render(painter);painter.end()
    # A broad unpainted interior (source local x 22..42, y 34..40).
    assert all(im.pixelColor(x,y).alpha()==0 for x in range(180,380) for y in range(320,380)),asset
    # Exact coloured frosted-white strip and magenta banner are intentionally
    # positive material, not "dark fill" and must not become transparent.
    assert im.pixelColor(280,510).alpha()==255 and im.pixelColor(280,550).alpha()==255

# New Canvas also hosts the sky-guide control. Use the same unavailable
# location-owner fixture as its existing native tests, never real location.
preview_imports=tempfile.TemporaryDirectory()
location=Path(preview_imports.name)/"qs/services/location";location.mkdir(parents=True)
(location/"qmldir").write_text("module qs.services.location\nsingleton PlaceRegistry 1.0 PlaceRegistry.qml\n")
(location/"PlaceRegistry.qml").write_text("pragma Singleton\nimport QtQuick\nQtObject{readonly property string storageState:'unavailable';readonly property var effectivePlace:null}\n")
q=Path(preview_imports.name)/"Quickshell";q.mkdir()
(q/"qmldir").write_text("module Quickshell\nsingleton Quickshell 1.0 Quickshell.qml\n")
(q/"Quickshell.qml").write_text("pragma Singleton\nimport QtQuick\nQtObject {function shellPath(p){return p}}\n")
io=q/"Io";io.mkdir()
(io/"qmldir").write_text("module Quickshell.Io\nProcess 1.0 Process.qml\nStdioCollector 1.0 StdioCollector.qml\n")
(io/"Process.qml").write_text("import QtQuick\nQtObject{property bool running:false;property var command;property bool stdinEnabled:false;property var stdout;signal started();signal exited(int code);onRunningChanged:if(running)throw new Error('Unexpected process');function write(s){throw 'no process'}}\n")
(io/"StdioCollector.qml").write_text("import QtQuick\nQtObject{property string text:''}\n")
engine.addImportPath(preview_imports.name)
engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("save_button_card_harness.qml").resolve())))
assert engine.rootObjects();window=engine.rootObjects()[0];QTest.qWait(250)
def walk(i):
    yield i
    for c in i.childItems():yield from walk(c)
def find(n):return next(i for i in walk(window.contentItem()) if i.objectName()==n)
def pos(i):return i.mapToScene(QPointF(i.width()/2,i.height()/2)).toPoint()
def raster(button):
    art=next(i for i in walk(button) if i.objectName()=="saveButtonCardArtwork")
    yellow=button.property("fillColor").name()=="#f2be4e"
    assert art.property("source").toString().endswith("/assets/icons/save-card-light-face.svg" if yellow else "/assets/icons/save-card.svg")
    assert art.width()<=button.property("artworkFaceWidth") and art.height()<=button.property("artworkFaceHeight")
    assert abs(art.width()/art.height()-56/72)<.14 # only whole-device-pixel quantization
    g=art.grabToImage();QTest.qWait(65);im=g.image();assert not im.isNull()
    pw=art.property("paintedWidth")*im.width()/art.width()
    ph=art.property("paintedHeight")*im.height()/art.height()
    # The middle of the actual raster remains a transparent window at
    # normal, hovered/selected, held and upside-down receipt states.
    if im.width()>=18 and im.height()>=24:
        assert im.pixelColor(im.width()//2,im.height()//2).alpha()==0,(button.objectName(),yellow,im.width(),im.height())

    # The actual original white right outline from y=34..46 of the SVG
    # has no notch there. Exclude the inner cyan border at x~54/56.
    x0=max(0,math.floor((im.width()-pw)/2+pw*.90))
    y0=max(0,math.ceil((im.height()-ph)/2+ph*.44))
    y1=min(im.height(),math.floor((im.height()-ph)/2+ph*.61)+1)
    assert y1>y0 and x0<im.width()
    vals=[]
    for y in range(y0,y1):
        if yellow:
            # On a yellow face the thicker white outline remains the actual
            # silhouette. Its alpha-weighted contrast must still be visible
            # all along the same uninterrupted right edge, without a dark fill.
            colors=[im.pixelColor(x,y) for x in range(x0,im.width())]
            vals.append(max((max(abs(p.red()-242),abs(p.green()-190),abs(p.blue()-78))*p.alpha()/255 for p in colors),default=0))
        else:
            vals.append(max((im.pixelColor(x,y).alpha() for x in range(x0,im.width())
                             if min(im.pixelColor(x,y).red(),im.pixelColor(x,y).green(),im.pixelColor(x,y).blue())>100),default=0))
    assert min(vals)>(35 if yellow else 16),(button.objectName(),button.width(),button.height(),window.devicePixelRatio(),vals)
    # The entire physical artwork face fits within the button's own host.
    corners=[art.mapToItem(button,QPointF(x,y)) for x in (0,art.width()) for y in (0,art.height())]
    assert min(p.x() for p in corners)>=-.001 and min(p.y() for p in corners)>=-.001
    assert max(p.x() for p in corners)<=button.width()+.001 and max(p.y() for p in corners)<=button.height()+.001
    assert art.property("sourceSize").width()==art.property("pixelWidth")
    assert art.property("sourceSize").height()==art.property("pixelHeight")
def face(button, expected):
    # Actual rendered face outside the fitted artwork, not just QML color token.
    assert button.property("fillColor").name()==expected
    g=button.grabToImage();QTest.qWait(65);im=g.image();assert not im.isNull()
    yy=im.height()//2
    pixels=[im.pixelColor(x,yy) for x in range(2,max(3,im.width()//4))]
    target=tuple(int(expected[i:i+2],16) for i in (1,3,5))
    assert any(max(abs(a-b) for a,b in zip((p.red(),p.green(),p.blue()),target))<10 for p in pixels), (button.objectName(),expected,[p.name() for p in pixels])
for idx in range(9):
    b=find("save_"+str(idx));assert not next(i for i in walk(b) if i.objectName()=="saveActionCaption").isVisible();QTest.mouseMove(window,QPoint(900,10));QTest.qWait(40);face(b,"#1b0623");raster(b)
    QTest.mouseMove(window,pos(b));QTest.qWait(50);assert b.property("hovered");face(b,"#f2be4e");raster(b)
    QTest.mousePress(window,Qt.LeftButton,Qt.NoModifier,pos(b));QTest.qWait(40);assert b.property("pressed");face(b,"#16051f");raster(b)
    QTest.mouseRelease(window,Qt.LeftButton,Qt.NoModifier,pos(b));QTest.qWait(40)
    b.setProperty("selected",True);QTest.qWait(40);raster(b)
assert window.property("saves")==9
rect=find("rectSaveAs")
caption=next(i for i in walk(rect) if i.objectName()=="saveActionCaption")
assert caption.isVisible() and caption.property("text")=="Save As" and not caption.property("truncated")
QTest.mouseMove(window,pos(rect));QTest.qWait(50);face(rect,"#f2be4e");raster(rect)
assert caption.property("color").name()=="#1b0623"
QTest.mousePress(window,Qt.LeftButton,Qt.NoModifier,pos(rect));QTest.qWait(50);face(rect,"#16051f");raster(rect)
QTest.mouseRelease(window,Qt.LeftButton,Qt.NoModifier,pos(rect));QTest.qWait(50)
assert window.property("saves")==10

# Refit the actual mounted component on a rail size change.
resized=find("save_0");resized.setWidth(25.5);resized.setHeight(23.5);QTest.qWait(100);raster(resized)
resized.setWidth(18);resized.setHeight(18);QTest.qWait(100);raster(resized)
# The real button's interior is the chassis fill, not a painted dark
# card backing. Exercise a comfortable normal hardware size in each state.
probe=find("save_4");probe.setProperty("selected",False)
def see_through(button):
    art=next(i for i in walk(button) if i.objectName()=="saveButtonCardArtwork")
    center=art.mapToItem(button,QPointF(art.width()/2,art.height()/2))
    g=button.grabToImage();QTest.qWait(65);im=g.image();assert not im.isNull()
    actual=im.pixelColor(round(center.x()*im.width()/button.width()),round(center.y()*im.height()/button.height()))
    assert actual.name()==button.property("fillColor").name(),(actual.name(),button.property("fillColor").name())
QTest.mouseMove(window,QPoint(900,10));QTest.qWait(40);see_through(probe)
QTest.mouseMove(window,pos(probe));QTest.qWait(50);see_through(probe)
QTest.mousePress(window,Qt.LeftButton,Qt.NoModifier,pos(probe));QTest.qWait(50);see_through(probe)
QTest.mouseRelease(window,Qt.LeftButton,Qt.NoModifier,pos(probe));QTest.qWait(50)
QTest.mouseMove(window,QPoint(900,10));probe.setProperty("saved",True);QTest.qWait(70)
assert probe.property("cardRotation")==180;see_through(probe);raster(probe)
probe.setProperty("saved",False)
# The existing durable owner flag, not the hover or press, alone rotates it.
QTest.mouseMove(window,QPoint(900,10));resized.setProperty("selected",False)
resized.setProperty("saved",True);QTest.qWait(70)
assert resized.property("cardRotation")==180
face(resized,"#f2be4e");raster(resized)
resized.setProperty("available",False);resized.setProperty("enabled",False);QTest.qWait(70)
assert resized.property("cardRotation")==180 and resized.property("fillColor").name()=="#f2be4e"
before=window.property("saves");QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,pos(resized));QTest.qWait(70)
assert window.property("saves")==before
# Actual New Canvas disabled preset button and Creation Station real catalog
# button instantiation (only archive endpoint mocked to prevent writes).
new=find("soulNewPresetSave");assert not new.property("available");raster(new)
before=window.property("saves");QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,pos(new));assert window.property("saves")==before
typ=find("creationStationTypographySave");assert typ.property("available");raster(typ)
QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,pos(typ));QTest.qWait(50);assert window.property("typographySaves")==1
print("SAVE_CARD_NATIVE_PASS exact SVG right silhouette at 9 caller sizes, real idle/hover/press/selected, actual New Canvas and Creation Station Save, device scale",window.devicePixelRatio())
