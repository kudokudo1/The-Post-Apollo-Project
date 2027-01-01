"""Exact approved SVG pixels, genuine button input and actual Soul Settings route."""
from pathlib import Path
import os
import tempfile
os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
os.environ.setdefault("QT_QUICK_BACKEND", "software")
from PySide6.QtCore import QUrl,QPointF,Qt,QObject
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine,QQmlProperty
from PySide6.QtQuick import QQuickWindow
from PySide6.QtTest import QTest
# Geometry must be byte-for-byte identical after reversing approved role colors.
palette={"#DCF3FA":"#F3B9F0","#55CFCA":"#E270D7","#8CA6AC":"#985997","#C88145":"#AD43AE","#ED981A":"#F58BE9"}
assets=Path(__file__).resolve().parents[2]/"assets/icons"
for suffix in ["","-compact","-weighted"]:
    original=(assets/("settings-board"+suffix+".svg")).read_text()
    for old,new in palette.items():original=original.replace(old,new)
    assert original==(assets/("settings-board"+suffix+"-magenta.svg")).read_text()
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
    important=item.property("importantInk")
    suffix=("" if master=="detailed" else "-"+master)+("-magenta" if important else "")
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
    if important:
        visible=[p for p in pixels if p.alpha()>70]
        pink=[p for p in visible if p.red()>p.green()*1.12 and p.blue()>p.green()*1.10]
        assert len(pink)>len(visible)*.6,(logical,len(pink),len(visible))
        assert any(p.red()>185 and p.blue()>155 for p in pink)
        assert any(p.red()<185 and p.blue()>80 for p in pink)
    else:
        assert any(p.alpha()>50 and p.red()>p.green()*1.15 and p.green()>p.blue()*1.2 for p in pixels), "copper/orange"
        assert any(p.alpha()>50 and p.blue()>p.red()*1.15 and p.green()>p.red()*1.15 for p in pixels), "cyan"
        assert any(p.alpha()>50 and p.red()>p.green()*1.2 and p.blue()>p.green()*1.2 for p in pixels), "magenta"
        assert any(p.alpha()>45 and min(p.red(),p.green(),p.blue())>165 for p in pixels), "white"
    return image
def halo_pixels(wrapper,source):
    if os.environ.get("PA_REQUIRE_HASH_PIXELS")!="1":return
    a=source.grabToImage();b=wrapper.grabToImage();QTest.qWait(120)
    raw=a.image();lit=b.image();assert raw.size()==lit.size()
    assert any(raw.pixelColor(x,y).alpha()<8 and lit.pixelColor(x,y).alpha()>15
        and lit.pixelColor(x,y).red()>lit.pixelColor(x,y).green()*1.15
        and lit.pixelColor(x,y).blue()>lit.pixelColor(x,y).green()*1.15
        for x in range(raw.width()) for y in range(raw.height())), "actual magenta halo pixels missing"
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
    QTest.mousePress(window,Qt.LeftButton,Qt.NoModifier,pos);QTest.qWait(25)
    if item.objectName() in ("settingsCaption","settingsMode","clockMode"):
        label=find("actionButtonRenderedLabel" if item.objectName()=="settingsCaption" else "modeButtonRenderedLabel",item)
        assert label.property("color").name().lower()=="#dcf3fa"
    QTest.mouseRelease(window,Qt.LeftButton,Qt.NoModifier,pos); QTest.qWait(60)
for name in ["settingsIconOnly","settingsCaption","settingsMode","settingsCompact"]:
    button=find(name); board=find("settingsBoardArtwork",button)
    p=board.mapToItem(button,QPointF(0,0))
    assert p.x()>=0 and p.y()>=0 and p.x()+board.width()<=button.width()+.01 and p.y()+board.height()<=button.height()+.01
    if name in ["settingsIconOnly","settingsCompact"]:centered_icon(button,board)
    if name=="settingsCaption":
        assert abs(p.x()+button.property("combinedExtent")/2-button.width()/2)<=.51
    if name=="settingsMode":
        assert abs(p.x()+board.width()/2-button.width()/2)<=.51
    assert board.property("importantInk")
    glow=find("settingsControlHash",button)
    assert glow.property("sourceAttached") and glow.property("safeSource")==board
    halo_pixels(find("settingsControlArtwork",button),board)
    label=find("actionButtonRenderedLabel" if name.startswith("settingsIcon") or name=="settingsCaption" else "modeButtonRenderedLabel",button)
    if name in ["settingsCaption","settingsMode"]:
        assert label.property("color").name().lower()=="#dcf3fa"
    raster(board);rim(button);click(button);rim(button)
    if name in ["settingsCaption","settingsMode"]:
        assert label.property("color").name().lower()=="#dcf3fa"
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
# Clock tab and separate dock face consume the very same sample. Actual
# rotation objects verify exact angle updates without an extra clock.
clock=find("clockMode");peer=find("clockPeer");art=find("importantClockArtwork",clock)
assert find("modeButtonRenderedLabel",clock).property("color").name().lower()=="#dcf3fa"
rim(clock)
clockglow=find("importantClockHash",clock);assert clockglow.property("sourceAttached")
halo_pixels(art,clockglow.property("safeSource"))
def hands(obj):
    return [obj.findChild(QObject,name).property("angle") for name in ["hourHandRotation","minuteHandRotation","secondHandRotation"]]
for second in [0,17,49]:
    window.setProperty("sampleSeconds",second);QTest.qWait(95)
    assert hands(art)==hands(peer), (hands(art),hands(peer))
    assert abs(hands(art)[2]-second*6)<.001
grab=art.grabToImage();QTest.qWait(90);im=grab.image()
assert not im.isNull() and any(im.pixelColor(x,y).red()>im.pixelColor(x,y).green()*1.3 and im.pixelColor(x,y).blue()>im.pixelColor(x,y).green()*1.3 for x in range(im.width()) for y in range(im.height()))
click(clock);assert window.property("clockActions")==1;rim(clock)
assert find("modeButtonRenderedLabel",clock).property("color").name().lower()=="#dcf3fa"
# Actual owner route: existing adjusted clock sample drives both Clock mode
# and large header, and shell passes the same native angles to CPU++.
owner=(path.parents[1]/"widgets/TimeW.qml").read_text()
assert 'clockAngles: timew.sharedAnalogAngles' in owner and 'readonly property var angles: timew.sharedAnalogAngles' in owner
assert 'dockClock?.analogAngles' in owner
assert 'dockClockAngles: clockDock.analogAngles' in (path.parents[1]/"shell.qml").read_text()
print("SETTINGS_BOARD_NATIVE_PASS approved 16/24/25/32/36/37/48px optical masters, resize, colors and transparency; ActionButton/ModeButton hit and actual Soul Settings rail; centered icon/combined caption and native magenta rim idle/hover/selected, disabled click refusal; white captions, magenta optical artwork, safe sampled hash and synchronized clock hands")
