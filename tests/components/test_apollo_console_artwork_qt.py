"""Exact approved hollow V11A asset and real Console launcher/favorites pointer routes."""
import hashlib
import math
import os
import re
from pathlib import Path
import tempfile
os.environ.setdefault('QT_QPA_PLATFORM','offscreen')
os.environ.setdefault('QT_QUICK_BACKEND','software')
from PySide6.QtCore import QUrl,QPointF,Qt,QRectF
from PySide6.QtGui import QGuiApplication,QImage,QPainter
from PySide6.QtSvg import QSvgRenderer
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickWindow
from PySide6.QtTest import QTest
ROOT=Path(__file__).resolve().parents[2]
asset=ROOT/'assets/icons/apollo-console.svg'
assert hashlib.sha256(asset.read_bytes()).hexdigest()=='54e30a7c72d574f8cbdd3882528670394fefb0ad4bf940a9691ea6b36ea459f4'
# All paint attributes are mechanically derived from the same exact hollow
# master. No changed geometry, stroke widths, fills, clipping or alpha.
raw_master=asset.read_bytes()
tone_map={
    b'#DCF3FA':(b'#C74EC7',b'#ED981A'),
    b'#C74EC7':(b'#9F3E9F',b'#BC7615'),
    b'#A879ED':(b'#A943A9',b'#CF8418'),
    b'#55CFCA':(b'#DB69DB',b'#F3AA42'),
    b'#ED981A':(b'#F08BF0',b'#F8BD66'),
    b'#C94375':(b'#A63DA6',b'#C17B17')}
for state in ('open','hover','pressed'):
    expected=re.sub(rb'((?:fill|stroke)=")(#[A-F0-9]{6})(")',lambda m:
        m[1]+(b'#1B0623' if state=='pressed' else tone_map[m[2]][state=='hover'])+m[3],raw_master)
    assert asset.with_name('apollo-console-'+state+'.svg').read_bytes()==expected
app=QGuiApplication([]); engine=QQmlApplicationEngine()
# True clear apertures in tower, monitor bezel + screen, stand, keyboard,
# mouse. Test the actual QtSvg renderer, not only source absence of dark fill.
assert b'#16051F' not in asset.read_bytes()
for variant in (asset,*(asset.with_name('apollo-console-'+state+'.svg') for state in ('open','hover','pressed'))):
    renderer=QSvgRenderer(str(variant));assert renderer.isValid()
    image=QImage(320,320,QImage.Format_ARGB32);image.fill(0)
    painter=QPainter(image);renderer.render(painter,QRectF(0,0,320,320));painter.end()
    for x,y in ((17,40),(68,19),(50,27),(68,61),(30,85),(97,100)):
        assert image.pixelColor(int(x*320/112),int(y*320/112)).alpha()==0,(variant,x,y)

# Only DockButton's unused Quickshell import is stubbed; real QtQuick controls.
fixture=tempfile.TemporaryDirectory();module=Path(fixture.name)/'Quickshell';module.mkdir()
(module/'qmldir').write_text('module Quickshell\nsingleton Quickshell 1.0 Quickshell.qml\n')
(module/'Quickshell.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject {}\n')
engine.addImportPath(fixture.name)
engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name('apollo_console_artwork_harness.qml'))))
assert engine.rootObjects(); window=engine.rootObjects()[0];QTest.qWait(350)
def walk(i):
    yield i
    for c in i.childItems():yield from walk(c)
def find(name, root=window.contentItem()):return next(i for i in walk(root) if i.objectName()==name)
def center(item,button):
    p=item.mapToItem(button,QPointF(item.width()/2,item.height()/2))
    assert abs(p.x()-button.width()/2)<.51 and abs(p.y()-button.height()/2)<.51
    assert item.width()<=button.width() and item.height()<=button.height()
def raster(item):
    state=item.property('artworkState');assert item.property('source').toString().endswith('/assets/icons/apollo-console'+('' if state=='idle' else '-'+state)+'.svg')
    assert item.property('artworkReady') and item.property('paintedWidth')>0
    sz=item.property('sourceSize'); ratio=item.property('rasterScale')
    assert sz.width()==math.ceil(item.width()*ratio) and sz.height()==math.ceil(item.height()*ratio)
    g=item.grabToImage();QTest.qWait(110);im=g.image();assert not im.isNull();return im

def pigment(im):
    px=[im.pixelColor(x,y) for y in range(im.height()) for x in range(im.width())]
    assert px[0].alpha()<16
    assert any(p.alpha()>80 and min(p.red(),p.green(),p.blue())>155 for p in px)
    assert any(p.alpha()>50 and p.green()>p.red()*1.2 and p.blue()>p.red()*1.2 for p in px)
    assert any(p.alpha()>50 and p.red()>p.green()*1.2 and p.blue()>p.green()*1.2 for p in px)

def click(item):
    point=item.mapToScene(QPointF(item.width()/2,item.height()/2)).toPoint()
    QTest.mouseMove(window,point);QTest.qWait(60);assert item.property('hovered')
    QTest.mousePress(window,Qt.LeftButton,Qt.NoModifier,point);QTest.qWait(40);assert item.property('pressed')
    QTest.mouseRelease(window,Qt.LeftButton,Qt.NoModifier,point);QTest.qWait(90)
for n in (16,20,24,32,48):pigment(raster(find(f'sample_{n}')))
dock=find('actualConsoleDock');owner=window.property('consoleOwner');art=find('apolloConsoleArtwork',dock)
assert dock.width()==70 and dock.height()==50 and art.width()==42
center(art,dock);idle=raster(art);pigment(idle)
assert dock.property('contentGlowSource')==art and dock.property('contentGlowColor').name()=='#55cfca'
point=dock.mapToScene(QPointF(dock.width()/2,dock.height()/2)).toPoint()
QTest.mouseMove(window,point);QTest.qWait(60)
assert dock.property('hovered') and dock.property('contentGlowColor').name()=='#ed981a' and raster(art)==idle
QTest.mousePress(window,Qt.LeftButton,Qt.NoModifier,point);QTest.qWait(40)
assert dock.property('pressed') and not owner.property('menuOpen') and raster(art)==idle
QTest.mouseRelease(window,Qt.LeftButton,Qt.NoModifier,point);QTest.qWait(90)
assert owner.property('menuOpen') and owner.property('toggles')==1 and dock.property('open')
assert dock.property('contentGlowColor').name()=='#c74ec7' and art.property('consoleOwnerOpen')
opened=raster(art)
assert opened!=idle and opened.size()==idle.size()
def state_pigment(before,after,state):
    assert after.size()==before.size() and after!=before
    check=0
    for y in range(before.height()):
        for x in range(before.width()):
            p=before.pixelColor(x,y);q=after.pixelColor(x,y)
            assert abs(p.alpha()-q.alpha())<=1,(state,x,y,p.alpha(),q.alpha())
            if q.alpha()<140:continue
            if state=='open':
                assert abs(q.red()-q.blue())<=2 and q.red()>q.green()*1.3,(state,x,y,q.name())
            elif state=='hover':
                assert q.red()>q.green()*1.2 and q.green()>q.blue()*1.4,(state,x,y,q.name())
            elif state=='pressed':
                tolerance=4
                assert abs(q.red()-27)<=tolerance and abs(q.green()-6)<=tolerance and abs(q.blue()-35)<=tolerance,(state,x,y,q.alpha(),q.name())
            check+=1
    assert check>12,(state,check)
state_pigment(idle,opened,'open')

QTest.mouseMove(window,QPointF(5,5).toPoint());QTest.qWait(60);assert dock.property('contentGlowColor').name()=='#c74ec7' and raster(art)==opened
click(dock);assert not owner.property('menuOpen') and owner.property('toggles')==2 and not art.property('consoleOwnerOpen') and raster(art)==idle
assert dock.property('contentGlowColor').name()=='#ed981a'
dock.setWidth(36);dock.setHeight(34);QTest.qWait(80);center(art,dock);pigment(raster(art))
favorites=find('actualFavoritesPane');filter_art=find('apolloConsoleArtwork',favorites)
button=filter_art.parentItem()
while button.property('filterOpen') is None:button=button.parentItem()
assert button.property('modelData')=='CPU++' and button.height()==30
center(filter_art,button);raw=raster(filter_art);pigment(raw);assert button.property('contentGlowSource')==filter_art
def leave():
    QTest.mouseMove(window,QPointF(4,4).toPoint());QTest.qWait(90)
def press_and_release(button,art,idle,state_getter):
    p=button.mapToScene(QPointF(button.width()/2,button.height()/2)).toPoint()
    QTest.mouseMove(window,p);QTest.qWait(80)
    assert button.property('hovered') and art.property('artworkState')=='hover'
    assert state_getter()=='#f2be4e'
    state_pigment(idle,raster(art),'hover')
    QTest.mousePress(window,Qt.LeftButton,Qt.NoModifier,p);QTest.qWait(80)
    assert button.property('pressed') and art.property('artworkState')=='pressed'
    assert state_getter()=='#c74ec7'
    state_pigment(idle,raster(art),'pressed')
    QTest.mouseRelease(window,Qt.LeftButton,Qt.NoModifier,p);QTest.qWait(90)
    assert button.property('selected') and art.property('artworkState')=='open'
    assert state_getter()=='#f2be4e'
    state_pigment(idle,raster(art),'open')
press_and_release(button,filter_art,raw,lambda:button.property('color').name())
assert favorites.property('filterMode')=='CPU++' and button.property('filterOpen') and not filter_art.property('consoleOwnerOpen')
leave();assert filter_art.property('artworkState')=='open'
# Selection is only the filter owner; leaving or deselecting restores the same original.
favorites.setProperty('filterMode','ALL');QTest.qWait(90);assert not button.property('selected') and raster(filter_art)==raw
favorites.setWidth(195);QTest.qWait(80);center(filter_art,button);pigment(raster(filter_art))
targets=find('actualSystemTargets')
all_target=find('cpuplusSystemTarget-ALL',targets);cpu_target=find('cpuplusSystemTarget-CPU',targets)
all_art=find('apolloConsoleArtwork',all_target);center(all_art,all_target)
assert all_target.property('selected') and all_target.property('contentGlowSource')==all_art and all_art.property('artworkState')=='open'
assert not any(i.objectName()=='apolloConsoleArtwork' for i in walk(cpu_target))
click(cpu_target);assert targets.property('selectedKey')=='CPU' and not all_target.property('selected')
leave();all_idle=raster(all_art);pigment(all_idle)
press_and_release(all_target,all_art,all_idle,lambda:all_target.property('color').name())
assert targets.property('selectedKey')=='ALL' and not all_art.property('consoleOwnerOpen')
leave()
# Real shared ModeButton chrome (same primaryColor route as both actual SYSTEM owners).
mode=find('systemModePaintSpecimen');mode_art=find('apolloConsoleArtwork',mode)
mode_idle=raster(mode_art);pigment(mode_idle)
press_and_release(mode,mode_art,mode_idle,lambda:mode.property('color').name())
leave();assert mode_art.property('artworkState')=='open';mode.setProperty('selected',False);QTest.qWait(60)
assert raster(mode_art)==mode_idle
print('APOLLO_CONSOLE_HOLLOW_NATIVE_PASS 16/20/24/32/48 + actual dock and Favorites pointers/state')
