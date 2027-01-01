"""Exact approved SVG pixels, genuine button input and actual Soul Settings route."""
from pathlib import Path
import os
import tempfile
os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
os.environ.setdefault("QT_QUICK_BACKEND", "software")
from PySide6.QtCore import QUrl,QPointF,Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine,QQmlProperty
from PySide6.QtQuick import QQuickWindow
from PySide6.QtTest import QTest
app=QGuiApplication([])
engine=QQmlApplicationEngine()
# DockButton imports Quickshell but uses no Quickshell object in this isolated
# render path. Supply an empty explicit fixture module, not a fake button.
fixture=tempfile.TemporaryDirectory()
module=Path(fixture.name)/"Quickshell";module.mkdir()
(module/"qmldir").write_text("module Quickshell\nsingleton Quickshell 1.0 Quickshell.qml\n")
(module/"Quickshell.qml").write_text("pragma Singleton\nimport QtQuick\nQtObject {}\n")
engine.addImportPath(fixture.name)
path=Path(__file__).resolve().parent
engine.load(QUrl.fromLocalFile(str(path/"settings_board_harness.qml")))
assert engine.rootObjects()
window=engine.rootObjects()[0]; QTest.qWait(400)
def walk(item):
    yield item
    for child in item.childItems():yield from walk(child)
def find(name, root=window.contentItem()):
    return next(i for i in walk(root) if i.objectName()==name)
def raster(item):
    logical=min(item.width(),item.height())
    master="compact" if logical<=24 else "weighted" if logical<=36 else "detailed"
    suffix="" if master=="detailed" else "-"+master
    assert item.property("opticalMaster")==master
    assert item.property("source").toString().endswith("/assets/icons/settings-board"+suffix+".svg")
    import math
    source_size=item.property("sourceSize")
    ratio=item.property("rasterScale")
    assert source_size.width()==math.ceil(item.width()*ratio)
    assert source_size.height()==math.ceil(item.height()*ratio)
    assert item.property("paintedWidth") > 0
    grab=item.grabToImage(); QTest.qWait(80)
    image=grab.image(); assert not image.isNull()
    pixels=[image.pixelColor(x,y) for x in range(image.width()) for y in range(image.height())]
    assert pixels[0].alpha()<=16,(logical,master,pixels[0].alpha())
    assert any(p.alpha()>50 and p.red()>p.green()*1.15 and p.green()>p.blue()*1.2 for p in pixels), "copper/orange"
    assert any(p.alpha()>50 and p.blue()>p.red()*1.15 and p.green()>p.red()*1.15 for p in pixels), "cyan"
    assert any(p.alpha()>50 and p.red()>p.green()*1.2 and p.blue()>p.green()*1.2 for p in pixels), "magenta"
    assert any(p.alpha()>45 and min(p.red(),p.green(),p.blue())>165 for p in pixels), "white"
    return image
for size in [16,24,25,32,36,37,48]:
    board=find("board_"+str(size)); assert board.width()==size
    raster(board)
# Actual resize crosses optical boundaries without changing any caller layout.
board=find("board_32")
for size in [24,25,36,37,32]:
    board.setWidth(size);board.setHeight(size);QTest.qWait(80);raster(board)
def rim(item):
    assert QQmlProperty.read(item,"border.color").name().lower()=="#c74ec7",(item.objectName(),QQmlProperty.read(item,"border.color"))
    assert QQmlProperty.read(item,"border.width")>0
    grabbed=item.grabToImage();QTest.qWait(60);image=grabbed.image();assert not image.isNull()
    middle=image.pixelColor(image.width()//2,0)
    assert middle.red()>middle.green()*1.25 and middle.blue()>middle.green()*1.25,(item.objectName(),middle.name(),middle.alpha())
def centered_icon(button,board):
    point=board.mapToItem(button,QPointF(board.width()/2,board.height()/2))
    assert abs(point.x()-button.width()/2)<=.51 and abs(point.y()-button.height()/2)<=.51,(button.objectName(),point)
def click(item):
    pos=item.mapToScene(QPointF(item.width()/2,item.height()/2)).toPoint()
    QTest.mouseMove(window,pos); QTest.qWait(40); assert item.property("hovered")
    QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,pos); QTest.qWait(60)
for name in ["settingsIconOnly","settingsCaption","settingsMode","settingsCompact"]:
    button=find(name); board=find("settingsBoardArtwork",button)
    p=board.mapToItem(button,QPointF(0,0))
    assert p.x()>=0 and p.y()>=0 and p.x()+board.width()<=button.width()+.01 and p.y()+board.height()<=button.height()+.01
    if name in ["settingsIconOnly","settingsCompact"]:centered_icon(button,board)
    if name=="settingsCaption":
        assert abs(p.x()+button.property("combinedExtent")/2-button.width()/2)<=.51
    if name=="settingsMode":
        assert abs(p.x()+board.width()/2-button.width()/2)<=.51
    raster(board);rim(button);click(button);rim(button)
assert window.property("actions")==2 and window.property("modes")==2
icon_button=find("settingsIconOnly")
icon_button.setProperty("available",False);QTest.qWait(80)
assert QQmlProperty.read(icon_button,"border.color").alpha()<255
pos=icon_button.mapToScene(QPointF(icon_button.width()/2,icon_button.height()/2)).toPoint()
QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,pos);QTest.qWait(50)
assert window.property("actions")==2
icon_button.setProperty("available",True)
icon_button.setProperty("selected",True);QTest.qWait(50);rim(icon_button)
icon_button.setProperty("selected",False)
assert QQmlProperty.read(find("ordinaryMode"),"border.width")==0
assert not any(i.objectName()=="settingsBoardArtwork" for i in walk(find("ordinaryMode")))
settings=find("soulRailTool_settings")
centered_icon(settings,find("settingsBoardArtwork",settings));rim(settings);raster(find("settingsBoardArtwork",settings));click(settings)
assert window.property("railAction")=="settings"
cherry=find("actualCherrySettingsRail")
board=find("settingsBoardArtwork",cherry)
raster(board)
p=board.mapToScene(QPointF(board.width()/2,board.height()/2)).toPoint()
QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,p);QTest.qWait(70)
assert window.property("cherrySettingsSelection")==0
print("SETTINGS_BOARD_NATIVE_PASS approved 16/24/25/32/36/37/48px optical masters, resize, colors and transparency; ActionButton/ModeButton hit and actual Soul Settings rail; centered icon/combined caption and native magenta rim idle/hover/selected, disabled click refusal")
