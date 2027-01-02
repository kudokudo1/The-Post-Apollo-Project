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
from PySide6.QtTest import QSignalSpy,QTest
# Geometry must be byte-for-byte identical after reversing approved role colors.
palette={"#DCF3FA":"#F3B9F0","#55CFCA":"#E270D7","#8CA6AC":"#985997","#C88145":"#AD43AE","#ED981A":"#F58BE9"}
assets=Path(__file__).resolve().parents[2]/"assets/icons"
for suffix in ["","-compact","-weighted"]:
    original=(assets/("settings-board"+suffix+".svg")).read_text()
    for old,new in palette.items():original=original.replace(old,new)
    assert original==(assets/("settings-board"+suffix+"-magenta.svg")).read_text()
# The compact optical master is the original registered shape and pigment;
# only line weight changes, never hand pivots or source motion.
import re
for part in ('face','hour','minute','second','hub'):
    for suffix in ('','-open'):
        source=(assets.parent/'time'/f'clock-s14-{part}{suffix}.svg').read_text()
        weighted=(assets.parent/'time'/f'clock-s14-{part}-weighted{suffix}.svg').read_text()
        assert re.sub(r'stroke-width="([\d.]+)"',lambda m:f'stroke-width="{float(m[1])*1.65:.2f}"',source)==weighted
hover_palette={"#C74EC7":"#C47528","#DCF3FA":"#FFCF83","#55CFCA":"#ED981A","#8CA6AC":"#A96C25","#C88145":"#CA7F1E","#ED981A":"#F4AC45"}
for suffix in ("","-compact","-weighted"):
    raw=(assets/("settings-board"+suffix+".svg")).read_text()
    raw=re.sub("|".join(hover_palette),lambda m:hover_palette[m[0]],raw)
    assert raw==(assets/("settings-board"+suffix+"-orange.svg")).read_text()
for part in ('face','hour','minute','second','hub'):
    assert (assets.parent/'time'/f'clock-s14-{part}-weighted-open.svg').read_text().replace('#C74EC7','#ED981A')==(assets.parent/'time'/f'clock-s14-{part}-weighted-hover.svg').read_text()
contrast_palette={"#DCF3FA":"#B36713","#55CFCA":"#ED981A","#8CA6AC":"#82450B","#C88145":"#A85910","#ED981A":"#D77B12","#C74EC7":"#AD5D13"}
for suffix in ("","-compact","-weighted"):
    raw=(assets/("settings-board"+suffix+".svg")).read_text()
    assert re.sub("|".join(contrast_palette),lambda m:contrast_palette[m[0]],raw)==(assets/("settings-board"+suffix+"-orange-contrast.svg")).read_text()
    assert re.sub("|".join(contrast_palette),lambda m:"#1B0623",raw)==(assets/("settings-board"+suffix+"-pressed.svg")).read_text()
for part in ("face","hour","minute","second","hub"):
    assert (assets.parent/"time"/f"clock-s14-{part}-weighted-open.svg").read_text().replace("#C74EC7","#1B0623")== (assets.parent/"time"/f"clock-s14-{part}-weighted-pressed.svg").read_text()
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
def grab_image(item):
    # QQuickItem.grabToImage schedules an asynchronous render/readback. The
    # RHI render thread can legitimately take more than an arbitrary 60ms.
    # Never replace the capture with a new request or relax pixel assertions.
    result=item.grabToImage()
    label=item.objectName() or item.metaObject().className()
    assert result is not None, (label, "grab request rejected")
    ready=QSignalSpy(result.ready)
    # If the result already completed, consuming its non-null image is safe.
    # Otherwise wait on the actual completion signal, not a fixed sleep.
    if result.image().isNull():
        assert ready.count() or ready.wait(5000), (label, "grab ready timeout")
    image=result.image()
    assert not image.isNull(), (label, "grab ready with null image")
    return image

def raster(item):
    logical=min(item.width(),item.height())
    master="compact" if logical<=24 else "weighted" if logical<=36 else "detailed"
    pressed=item.property("pressedInk")
    important=item.property("importantInk")
    hover=item.property("hoverInk") and not important
    suffix=("" if master=="detailed" else "-"+master)+("-pressed" if pressed else "-magenta" if important else ("-orange-contrast" if item.property("hoverContrast") else "-orange") if hover else "")
    assert item.property("opticalMaster")==master
    assert item.property("source").toString().endswith("/assets/icons/settings-board"+suffix+".svg")
    import math
    source_size=item.property("sourceSize")
    ratio=item.property("rasterScale")
    assert source_size.width()==math.ceil(item.width()*ratio)
    assert source_size.height()==math.ceil(item.height()*ratio)
    assert item.property("paintedWidth") > 0
    image=grab_image(item)
    pixels=[image.pixelColor(x,y) for x in range(image.width()) for y in range(image.height())]
    assert pixels[0].alpha()<=16,(logical,master,pixels[0].alpha())
    if pressed:
        visible=[p for p in pixels if p.alpha()>70]
        assert visible and all(max(p.red(),p.green(),p.blue())<57 for p in visible)
    elif important:
        visible=[p for p in pixels if p.alpha()>70]
        pink=[p for p in visible if p.red()>p.green()*1.12 and p.blue()>p.green()*1.10]
        assert len(pink)>len(visible)*.6,(logical,len(pink),len(visible))
        assert any(p.red()>185 and p.blue()>155 for p in pink)
        assert any(p.red()<185 and p.blue()>80 for p in pink)
    elif hover:
        visible=[p for p in pixels if p.alpha()>70 and max(p.red(),p.green(),p.blue())>45]
        assert visible and all(p.red()>p.green()*1.12 and p.green()>p.blue()*1.1 for p in visible)
    else:
        assert any(p.alpha()>50 and p.red()>p.green()*1.15 and p.green()>p.blue()*1.2 for p in pixels), "copper/orange"
        assert any(p.alpha()>50 and p.blue()>p.red()*1.15 and p.green()>p.red()*1.15 for p in pixels), "cyan"
        assert any(p.alpha()>50 and p.red()>p.green()*1.2 and p.blue()>p.green()*1.2 for p in pixels), "magenta"
        assert any(p.alpha()>45 and min(p.red(),p.green(),p.blue())>165 for p in pixels), "white"
    return image
def halo_pixels(wrapper,source):
    if os.environ.get("PA_REQUIRE_HASH_PIXELS")!="1":return
    raw=grab_image(source);lit=grab_image(wrapper);assert raw.size()==lit.size()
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
def rim(item, expected="#c74ec7"):
    assert QQmlProperty.read(item,"border.color").name().lower()==expected,(item.objectName(),QQmlProperty.read(item,"border.color"))
    assert QQmlProperty.read(item,"border.width")>0
    image=grab_image(item)
    middle=image.pixelColor(image.width()//2,0)
    from PySide6.QtGui import QColor
    target=QColor(expected)
    assert max(abs(middle.red()-target.red()),abs(middle.green()-target.green()),abs(middle.blue()-target.blue()))<50,(item.objectName(),middle.name(),expected,middle.alpha())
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
    assert not board.property("importantInk")
    glow=find("settingsControlHash",button)
    assert glow.property("sourceAttached") and glow.property("safeSource")==board
    label=find("actionButtonRenderedLabel" if name.startswith("settingsIcon") or name=="settingsCaption" else "modeButtonRenderedLabel",button)
    if name in ["settingsCaption","settingsMode"]:
        assert label.property("color").name().lower()=="#dcf3fa"
    raster(board);rim(button)
    # Passive hover never impersonates an opened menu.
    point=button.mapToScene(QPointF(button.width()/2,button.height()/2)).toPoint()
    QTest.mouseMove(window,point);QTest.qWait(60)
    assert button.property("hovered") and not board.property("importantInk") and board.property("hoverInk")
    raster(board);rim(button,"#ed981a")
    assert (button.property("effectivePerimeterGlowColor") if name in ("settingsMode","settingsCompact") else button.property("softGlowColor")).name().lower()=="#ed981a"
    click(button);rim(button)
    assert button.property("selected") and board.property("importantInk")
    raster(board);halo_pixels(find("settingsControlArtwork",button),board)
    button.setProperty("selected",False);QTest.mouseMove(window,QPointF(510,112).toPoint());QTest.qWait(70)
    assert not board.property("importantInk") and not board.property("hoverInk")
    raster(board)
    if name in ["settingsCaption","settingsMode"]:
        assert label.property("color").name().lower()=="#dcf3fa"
# Console Settings has the same actual artwork before, during and after
# hover/selection, while the independent perimeter follows the shared states.
console=find("consoleSettings");board=find("settingsBoardArtwork",console)
source=board.property("source").toString();original=raster(board)
rim(console,"#55cfca")
assert console.property("effectivePerimeterGlowColor").name().lower()=="#55cfca"
idleHalo=find("settingsIdleRimHalo",console)
assert idleHalo.property("glowEnabled") and idleHalo.property("color").name().lower()=="#55cfca"
pos=console.mapToScene(QPointF(console.width()/2,console.height()/2)).toPoint()
idleWindow=window.grabWindow()
QTest.mouseMove(window,pos);QTest.qWait(80)
rim(console,"#ed981a")
assert console.property("effectivePerimeterGlowColor").name().lower()=="#ed981a"
assert not idleHalo.property("glowEnabled") and raster(board)==original
if os.environ.get("PA_REQUIRE_HASH_PIXELS")=="1":
    litWindow=window.grabWindow()
    start=console.mapToScene(QPointF(0,0))
    ratio=litWindow.devicePixelRatio()
    # The test samples outside actual button geometry, never the icon,
    # foreground, yellow hover fill or the one-pixel border.
    coords=[(int((start.x()+x)*ratio),int((start.y()+y)*ratio))
        for x in range(4,int(console.width())-4) for y in (-3,-2,-1)]
    assert any(litWindow.pixelColor(x,y).red()>idleWindow.pixelColor(x,y).red()+10
        and litWindow.pixelColor(x,y).red()>litWindow.pixelColor(x,y).green()*1.12
        for x,y in coords), "actual orange perimeter halo outside Console button missing"
click(console);rim(console)
assert console.property("selected") and raster(board)==original
click(console)
QTest.mouseMove(window,QPointF(510,112).toPoint());QTest.qWait(60)
rim(console,"#55cfca")
assert board.property("source").toString()==source and raster(board)==original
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
QTest.mouseMove(window,QPointF(510,112).toPoint());QTest.qWait(70)
centered_icon(settings,find("settingsBoardArtwork",settings));rim(settings);raster(find("settingsBoardArtwork",settings));click(settings)
assert window.property("railAction")=="settings"
cherry=find("actualCherrySettingsRail")
board=find("settingsBoardArtwork",cherry)
raster(board)
p=board.mapToScene(QPointF(board.width()/2,board.height()/2)).toPoint()
QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,p);QTest.qWait(70)
assert window.property("cherrySettingsSelection")==0
# A selected row is not an open contextual Settings gear. Its actual owner
# alone changes the optical palette, even though the row retains selection.
context=find("contextualGear"); board=find("settingsBoardArtwork",context)
assert context.property("selected") and not board.property("importantInk")
raster(board);click(context);assert window.property("contextualGearOpen") and board.property("importantInk");raster(board)
click(context);assert not window.property("contextualGearOpen") and not board.property("importantInk")
QTest.mouseMove(window,QPointF(510,112).toPoint());QTest.qWait(70);raster(board)
# Clock tab and separate dock face consume the very same sample. Actual
# rotation objects verify exact angle updates without an extra clock.
clock=find("clockMode");peer=find("clockPeer");art=find("importantClockArtwork",clock)
assert find("modeButtonRenderedLabel",clock).property("color").name().lower()=="#dcf3fa"
rim(clock)
clockglow=find("importantClockHash",clock);assert clockglow.property("sourceAttached")
face=clockglow.property("safeSource")
assert face.property("weighted") and not face.property("open")
assert art.width()>clock.property("settingsArtworkSize")
peer.setWidth(art.width());peer.setHeight(art.height());QTest.qWait(80)
def alpha_mass(item):
    im=grab_image(item)
    return sum(im.pixelColor(x,y).alpha() for x in range(im.width()) for y in range(im.height()))
assert alpha_mass(face)>alpha_mass(peer)*1.22
def clock_pixels(active,hover=False):
    assert face.property("open")==active
    assert face.property("hovered")==(hover and not active)
    im=grab_image(face)
    colors=[im.pixelColor(x,y) for x in range(im.width()) for y in range(im.height()) if im.pixelColor(x,y).alpha()>60]
    assert colors
    pink=[c for c in colors if c.red()>c.green()*1.15 and c.blue()>c.green()*1.15]
    cyan=[c for c in colors if c.green()>c.red()*1.2 and c.blue()>c.red()*1.2]
    white=[c for c in colors if min(c.red(),c.green(),c.blue())>180]
    if active: assert len(pink)>len(colors)*.9 and not cyan and not white
    elif hover: assert not cyan and not white and all(c.red()>c.green()*1.2 and c.green()>c.blue()*1.5 for c in colors)
    else: assert cyan and white and len(pink)<len(colors)*.3
clock_pixels(False)
pos=clock.mapToScene(QPointF(clock.width()/2,clock.height()/2)).toPoint()
QTest.mouseMove(window,pos);QTest.qWait(60)
assert clock.property("hovered")
clock_pixels(False,True)
def hands(obj):
    return [obj.findChild(QObject,name).property("angle") for name in ["hourHandRotation","minuteHandRotation","secondHandRotation"]]
for second in [0,17,49]:
    window.setProperty("sampleSeconds",second);QTest.qWait(95)
    assert hands(art)==hands(peer), (hands(art),hands(peer))
    assert abs(hands(art)[2]-second*6)<.001
clock_pixels(False,True)
click(clock);assert window.property("clockActions")==1;rim(clock)
clock_pixels(True);halo_pixels(art,face)
click(clock);assert window.property("clockActions")==2
clock_pixels(False,True)
QTest.mouseMove(window,QPointF(510,112).toPoint());QTest.qWait(70);clock_pixels(False)
assert find("modeButtonRenderedLabel",clock).property("color").name().lower()=="#dcf3fa"
# Real pointer and native pixel checks of the ordinary mode interaction
# used by TimeW. Other Settings variants retain their original fixed label.
tc=find("timeMainMode_clock");ts=find("timeMainMode_settings");other=find("timeMainMode_calc")
def label(button):
    return find("modeButtonRenderedLabel",button)
def clock_raw(button):
    return find("importantClockHash",button).property("safeSource")
def ink_pixels(button,state):
    if button==ts:
        board=find("settingsBoardArtwork",button)
        assert bool(board.property("pressedInk"))==(state=="pressed")
        assert bool(board.property("importantInk"))==(state=="selected")
        assert bool(board.property("hoverInk"))==(state=="hover")
        if state=="hover":assert board.property("hoverContrast")
        raster(board)
    if button==tc:
        face=clock_raw(button)
        assert bool(face.property("pressed"))==(state=="pressed")
        assert bool(face.property("open"))==(state=="selected")
        assert bool(face.property("hovered"))==(state=="hover")
        im=grab_image(face)
        visible=[im.pixelColor(x,y) for x in range(im.width()) for y in range(im.height()) if im.pixelColor(x,y).alpha()>60]
        assert visible
        if state=="pressed":assert all(max(c.red(),c.green(),c.blue())<57 for c in visible)
        if state=="selected":assert all(c.red()>c.green()*1.15 and c.blue()>c.green()*1.15 for c in visible)
        if state=="hover":assert all(c.red()>c.green()*1.2 and c.green()>c.blue()*1.5 for c in visible)
def state(button,fill,ink,rim_ink=None,art_state=None):
    assert button.property("color").name().lower()==fill
    assert label(button).property("color").name().lower()==ink
    from PySide6.QtGui import QColor
    image=grab_image(button)
    p=image.pixelColor(4,image.height()//2)
    target=QColor(fill)
    assert max(abs(p.red()-target.red()),abs(p.green()-target.green()),abs(p.blue()-target.blue()))<50,(button.objectName(),p.name(),fill)
    if rim_ink:rim(button,rim_ink)
    if art_state:ink_pixels(button,art_state)
assert window.property("selectedTimeMode")==0
state(tc,"#f2be4e","#c74ec7","#c74ec7","selected")
state(ts,"#1b0623","#dcf3fa","#dcf3fa","idle")
for button,old in [(ts,tc),(tc,ts),(other,tc)]:
    pos=button.mapToScene(QPointF(button.width()/2,button.height()/2)).toPoint()
    QTest.mouseMove(window,pos);QTest.qWait(80)
    assert button.property("primaryHovered") and not button.property("selected")
    state(button,"#f2be4e","#ed981a",None if button==other else "#ed981a","hover")
    index=window.property("selectedTimeMode")
    QTest.mousePress(window,Qt.LeftButton,Qt.NoModifier,pos);QTest.qWait(70)
    assert button.property("pressed") and window.property("selectedTimeMode")==index
    state(button,"#c74ec7","#1b0623",None if button==other else "#1b0623","pressed")
    QTest.mouseRelease(window,Qt.LeftButton,Qt.NoModifier,pos);QTest.qWait(70)
    assert button.property("selected") and not old.property("selected")
    state(button,"#f2be4e","#c74ec7",None if button==other else "#c74ec7","selected")
    state(old,"#1b0623","#dcf3fa","#dcf3fa","idle")
# Disabled means no press or selection, not fake artwork selection.
ts.setProperty("interactive",False);QTest.qWait(50)
pos=ts.mapToScene(QPointF(ts.width()/2,ts.height()/2)).toPoint()
QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,pos);QTest.qWait(70)
assert not ts.property("pressed") and not ts.property("selected") and window.property("selectedTimeMode")==1
ts.setProperty("interactive",True)
# Actual key event on the isolated owner uses the same primary-input split;
# real pointer arrival restores ordinary yellow hover without disabling keys.
window.focusTimeRail();QTest.keyClick(window,Qt.Key_Tab);QTest.qWait(100)
assert window.property("selectedTimeMode")==2 and window.property("timeRailKeyboardPrimary"),(window.property("selectedTimeMode"),window.property("timeRailKeyboardPrimary"),find("timeRail").hasActiveFocus())
assert ts.property("keyboardActive") and ts.property("keyboardSelected")
state(ts,"#f2be4e","#c74ec7","#c74ec7","selected")
QTest.mouseMove(window,tc.mapToScene(QPointF(tc.width()/2,tc.height()/2)).toPoint());QTest.qWait(80)
assert not window.property("timeRailKeyboardPrimary") and tc.property("primaryHovered")
state(tc,"#f2be4e","#ed981a","#ed981a","hover")
QTest.mouseMove(window,QPointF(510,112).toPoint());QTest.qWait(80)
state(tc,"#1b0623","#dcf3fa","#dcf3fa","idle")
rim(find("settingsMode"))
print("TIMEW_MODE_INTERACTION_NATIVE_PASS actual shared Clock/Settings/Calc; idle/primary hover/held/released/selected/deselected/disabled, real Tab and stationary pointer ownership, native fill/rim/ink pixels")
# Actual owner route: existing adjusted clock sample drives both Clock mode
# and large header, and shell passes the same native angles to CPU++.
owner=(path.parents[1]/"widgets/TimeW.qml").read_text()
assert 'clockAngles: timew.sharedAnalogAngles' in owner and 'readonly property var angles: timew.sharedAnalogAngles' in owner
assert 'dockClock?.analogAngles' in owner
assert 'persistentArtworkRim: false' in owner
assert 'ordinaryArtworkInteraction: true' in owner
assert 'keyboardActive: timew.standardKeysAvailable && timew.modeRailKeyboardPrimary' in owner
assert 'onPointChanged: if (hovered) timew.observeModeRailPointer(point.scenePosition)' in owner
assert 'hoverPrimaryColor: Colors.orange' in owner
assert 'perimeterGlowColor: selected ? Colors.magenta' in owner
cpu=(path.parents[1]/"widgets/CpuPlusW.qml").read_text()
assert 'settingsArtwork: modelData.name === "SETTINGS"' in cpu
assert 'persistentArtworkRim: !settingsArtwork' in cpu and 'settingsIdleRimGlow: settingsArtwork' in cpu
console_settings=cpu.split('sourceComponent: SettingsControlArtwork {',1)[1].split('}',1)[0]
for binding in ('idleCyan: true','activeInk: modeButton.isSelected','hoverInk: modeButton.isHovered','pressedInk: modeButton.isPressed'):
    assert binding in console_settings
assert 'dockClockAngles: clockDock.analogAngles' in (path.parents[1]/"shell.qml").read_text()
print("SETTINGS_BOARD_NATIVE_PASS approved 16/24/25/32/36/37/48px optical masters, resize, colors and transparency; ActionButton/ModeButton hit and actual Soul Settings rail; centered icon/combined caption and contextual idle/selected rims, orange hover and Console cyan idle with unchanged artwork, disabled click refusal; white captions, original idle / orange hover / selected magenta optical artwork, safe sampled hash and synchronized heavier/larger clock hands")
