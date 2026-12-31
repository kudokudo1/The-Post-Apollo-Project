"""Actual Soul tool rail, framed canonical star and unchanged Canvas route."""
import os,json
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QPointF,Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickWindow
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtTest import QTest
app=QGuiApplication([]);engine=QQmlApplicationEngine()
engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_canvas_manager_icon_harness.qml").resolve())))
assert engine.rootObjects()
window=engine.rootObjects()[0];QTest.qWait(250)
def find(name,root=None):
    items=[root if root is not None else window.contentItem()]
    while items:
        i=items.pop()
        if i.objectName()==name:return i
        items.extend(i.childItems())
    raise AssertionError(name)
button=find("soulRailTool_artboard")
icon=find("soulCanvasManagerPictureIcon",button)
gear=find("soulRailTool_settings")
assert button.property("customArtwork") and button.property("customPrimaryGlowSource") is icon
assert button.property("labelText")=="" and icon.isVisible()
assert button.mapToScene(QPointF(0,0)).x()<gear.mapToScene(QPointF(0,0)).x()
glow=find("modePrimaryGlow",button)
def pixels():
    # The effect samples the crisp picture once and must track its actual
    # anchored origin, including after layout and hover/selection transitions.
    assert glow.property("safeSource") is icon and glow.property("sourceSharesGlowHost")
    assert glow.parentItem() is icon.parentItem()
    assert glow.property("requestedVisible")
    assert glow.mapToScene(QPointF(0,0))==icon.mapToScene(QPointF(0,0))
    assert (glow.width(),glow.height())==(icon.width(),icon.height())
    grab=icon.grabToImage();QTest.qWait(100);im=grab.image();assert not im.isNull()
    w,h=im.width(),im.height()
    assert w>=12 and h>=10
    assert im.pixelColor(w//2,h//2).alpha()>180 # real center star
    assert im.pixelColor(w//2,1).alpha()>80 # real frame
    assert im.pixelColor(4,4).alpha()<100 # distinct negative space
    assert im.pixelColor(0,0).alpha()<100
pixels()
pt=button.mapToScene(QPointF(button.width()/2,button.height()/2)).toPoint()
QTest.mouseMove(window,pt);QTest.qWait(80);assert button.property("hovered");pixels()
QTest.mouseClick(window,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,pt);QTest.qWait(100)
assert window.property("opened") and button.property("selected");pixels()
QTest.mouseClick(window,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,pt);QTest.qWait(100)
assert not window.property("opened") and not button.property("selected")
# Resize the actual rail cross-axis; a centered icon's y changes.
window.setProperty("railHeight",46);QTest.qWait(150);pixels()
print("PASS: actual framed canonical star, co-located single sampled glow at idle/hover/selected/resize, shared ink and pointer route unchanged")

# Real second-rail delegates on default and exact old saved layout restore.
assert json.loads(window.property("currentLayout"))["placements"]["upper-2"]==[]
assert not find("soulRail_upper-2").isVisible() and find("soulRail_upper-2").height()==0
try:
    find("soulRailTool_back")
except AssertionError:
    pass
else:
    raise AssertionError("default redundant Back mounted")
assert window.restoreLegacyBack();QTest.qWait(100)
record=json.loads(window.property("currentLayout"))
assert record["placements"]["upper-2"]==["help"]
assert record["placements"]["upper-1"]==["artboard","selection","perspective","settings","pen","view"]
try:
    find("soulRailTool_back")
except AssertionError:
    pass
else:
    raise AssertionError("legacy Back remounted")
helpButton=find("soulRailTool_help")
assert helpButton.isVisible()
QTest.mouseClick(window,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,helpButton.mapToScene(QPointF(helpButton.width()/2,helpButton.height()/2)).toPoint())
QTest.qWait(60)
assert window.property("helpClicked")
print("PASS: actual upper-2 rail absent retired Back on default/legacy restore, retained moved Help pointer")
