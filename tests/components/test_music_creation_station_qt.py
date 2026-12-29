#!/usr/bin/env python3
"""Native SVG, color-local aura and standard module interactions."""
import hashlib
import math
import os
from pathlib import Path
import re
import subprocess
import tempfile
import xml.etree.ElementTree as ET

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
os.environ.setdefault("QT_QUICK_BACKEND", "software")
from PySide6.QtCore import QObject, QUrl, Qt, QPoint, QPointF
from PySide6.QtGui import QImage, QPainter, QGuiApplication
from PySide6.QtSvg import QSvgRenderer
from PySide6.QtQml import QQmlComponent, QQmlEngine
from PySide6.QtQuick import QQuickWindow, QQuickItem
from PySide6.QtTest import QTest

ROOT = Path(__file__).resolve().parents[2]
ASSETS = ROOT / "assets/creation/music"
SHELL = (ROOT / "shell.qml").read_text()
OWNER = (ROOT / "widgets/MusicCreationStationW.qml").read_text()
MEDIA = (ROOT / "modules/Mediaplayer.qml").read_text()
BUTTON = (ROOT / "components/ProjectorButton.qml").read_text()
assert 'blueMode: sharedMediaDock.hubMpdPlaybackState === "playing"' in SHELL
assert 'readonly property string hubMpdPlaybackState: mediaDock.playbackState' in MEDIA
assert 'readonly property bool mpdPlaying: playbackState === "playing"' in MEDIA
assert 'readonly property color accentColor: mpdPlaying ? Colors.cyan : Colors.orange' in MEDIA
assert 'menuOpen: musicCreationStationWindow.menuOpen' in SHELL
assert 'onToggleRequested: musicCreationStationWindow.toggle()' in SHELL
assert 'widgetId: "music-creation-station"' in SHELL
assert 'anchors { bottom: true; right: true }' in OWNER
assert 'width: root.menuOpen ? panel.width : 0' in OWNER
assert 'height: root.menuOpen ? panel.height : 0' in OWNER
assert 'onCloseRequested: root.menuOpen = false' in OWNER
assert 'blurEnabled: true' in BUTTON
assert 'source: alternateLoader.item' in BUTTON
assert 'GraphicsInfo.api === GraphicsInfo.Software' in BUTTON

app = QGuiApplication([])


def render(path, size):
    renderer = QSvgRenderer(str(path))
    assert renderer.isValid(), path
    image = QImage(size, size, QImage.Format_ARGB32_Premultiplied)
    image.fill(Qt.transparent)
    painter = QPainter(image)
    painter.setRenderHint(QPainter.Antialiasing)
    renderer.render(painter)
    painter.end()
    return image.convertToFormat(QImage.Format_ARGB32)


palettes = {
    "": {"#E0E8EB", "#00D7EB", "#FF981F", "#FF27CD"},
    "-blue": {"#E0E8EB", "#FF981F", "#00D7EB", "#FF27CD"},
    "-open": {"#FF27CD"},
}
source = (ASSETS / "wand-v26.svg").read_text()
assert hashlib.sha256((ASSETS / "wand-v26.svg").read_bytes()).hexdigest() == "a30de6b5f01ccf52c7db8612023fccecc071d5be9b80ede1559b73ad11104101"


def shape_signature(svg_path):
    element = ET.parse(svg_path).getroot()
    return [(e.tag, {k: v for k, v in e.attrib.items() if k not in ("fill", "stroke")})
            for e in element.iter()]


def rgb(color):
    return tuple(int(color[i:i+2],16) for i in (1,3,5))


def near_tone(c, target):
    # Native premultiplied raster roundtrips may shift low-alpha pixels.
    return c.alpha() >= 20 and max(abs(a-b) for a,b in zip((c.red(),c.green(),c.blue()), target)) <= 24


with tempfile.TemporaryDirectory(prefix="music-wand-derivatives-") as d:
    subprocess.run(["python3", str(ROOT / "scripts/creation/compile-wand-glow.py"),
                    str(ASSETS / "wand-v26.svg"), d], check=True)
    for generated in Path(d).iterdir():
        assert generated.read_bytes() == (ASSETS / generated.name).read_bytes()

for suffix, palette in palettes.items():
    crisp = ASSETS / f"wand-v26{suffix}.svg"
    glow = ASSETS / f"wand-v26{suffix}-glow.svg"
    assert shape_signature(crisp) == shape_signature(ASSETS / "wand-v26.svg")
    assert set(re.findall(r'fill="(#[0-9A-F]{6})"', crisp.read_text())) == palette
    assert set(re.findall(r'stroke="(#[0-9A-F]{6})"', glow.read_text())) == palette
    large = render(crisp, 1120)
    for x,y in ((79.5,11),(71.5,46),(52,34),(8,8),(104,104)):
        assert large.pixelColor(round(x*10),round(y*10)).alpha() == 0,(suffix,x,y)
    small = render(crisp,48)
    aura = render(glow,48)
    assert sum(small.pixelColor(x,y).alpha() > 0 for x in range(48) for y in range(48)) > 70
    for ink in palette:
        assert any(near_tone(aura.pixelColor(x,y),rgb(ink))
                   for x in range(48) for y in range(48)
                   if small.pixelColor(x,y).alpha() == 0), (suffix,ink)
    print(f"PASS: 48px native crisp SVG and separate RGB halo {suffix or 'warm'}; true foreground ring holes")


# The dock rendition is deterministic, separately mounted and selectively
# compensated. The original artwork SHA above must remain unchanged.
dock_base = ASSETS / "wand-v26-dock.svg"
dock_source = dock_base.read_text()
assert 'viewBox="5 -8 108 108"' in dock_source
assert (ASSETS / "wand-v26-dock-blue.svg").read_text() == re.sub(
    r'#FF981F|#00D7EB', lambda m: {'#FF981F':'#00D7EB','#00D7EB':'#FF981F'}[m.group()], dock_source)
assert (ASSETS / "wand-v26-dock-open.svg").read_text() == re.sub(
    r'#E0E8EB|#FF981F|#00D7EB','#FF27CD',dock_source)


def at_world(img, x, y, viewport=(5,-8,108)):
    ox,oy,w=viewport
    return img.pixelColor(round((x-ox)*img.width()/w),round((y-oy)*img.height()/w))


def strong_area(img, viewport, region, ink):
    ox,oy,w=viewport
    target=rgb(ink)
    count=0
    for x in range(img.width()):
        for y in range(img.height()):
            wx=ox+(x+0.5)*w/img.width()
            wy=oy+(y+0.5)*w/img.height()
            c=img.pixelColor(x,y)
            if region(wx,wy) and c.alpha() >= 128 and near_tone(c,target):
                count+=1
    return count


def collar_region(x,y):
    a=math.radians(-39)
    u=(x-14)*math.cos(a)+(y-84)*math.sin(a)
    v=-(x-14)*math.sin(a)+(y-84)*math.cos(a)
    return 20 < u < 31 and abs(v) < 4


for suffix,palette in palettes.items():
    crisp=ASSETS / f"wand-v26-dock{suffix}.svg"
    halo=ASSETS / f"wand-v26-dock{suffix}-glow.svg"
    assert shape_signature(crisp)==shape_signature(dock_base)
    assert set(re.findall(r'(?:fill|stroke)="(#[0-9A-F]{6})"',crisp.read_text()))==palette
    assert set(re.findall(r'stroke="(#[0-9A-F]{6})"',halo.read_text()))==palette
    large=render(crisp,1080)
    # Both shaped rings, disconnected cross center, three enclosed clef
    # apertures and both sides of the thin wand shaft remain actual alpha.
    for x,y in ((79.5,11),(71.5,46),(52,34),(69.4,57.7),(67.2,75.6),
                (72.1,76.4),(62.75,40.92),(66.28,45.27)):
        assert at_world(large,x,y).alpha()==0,(suffix,x,y)
    assert at_world(large,64.51,43.09).alpha()==255
    # Every independent four-point sparkle retains all four tips, with
    # transparent diagonal valleys: no diamond, round dot or filled square.
    for x,y,r in ((67,21,11),(91.67,8.89,6),(87,39.5,5.1),(40,39,5.1),(28,57,6.25)):
        for dx,dy in ((1,0),(-1,0),(0,1),(0,-1)):
            assert at_world(large,x+dx*r*.7,y+dy*r*.7).alpha()==255,(suffix,x,y,dx,dy)
        for dx,dy in ((1,1),(1,-1),(-1,1),(-1,-1)):
            assert at_world(large,x+dx*r*.6,y+dy*r*.6).alpha()==0,(suffix,x,y,dx,dy)
    small=render(crisp,48)
    aura=render(halo,48)
    old=render(ASSETS / f"wand-v26{suffix}.svg",48)
    # No clipping; center native ink vertically rather than leaving a
    # nine-pixel dead band at the bottom of the button.
    occupied=[(x,y) for x in range(48) for y in range(48)
              if small.pixelColor(x,y).alpha()>32]
    assert min(x for x,y in occupied)>=1 and max(x for x,y in occupied)<=46
    assert min(y for x,y in occupied)>=4 and max(y for x,y in occupied)<=44
    for ink in palette:
        assert any(near_tone(aura.pixelColor(x,y),rgb(ink))
                   for x in range(48) for y in range(48)
                   if small.pixelColor(x,y).alpha()==0),(suffix,ink)
    if suffix != "-open":
        collar="#FF981F" if suffix=="-blue" else "#00D7EB"
        old_collar=strong_area(old,(0,0,112),collar_region,collar)
        new_collar=strong_area(small,(5,-8,108),collar_region,collar)
        assert old_collar==0 and new_collar>=5,(suffix,old_collar,new_collar)
        clef_region=lambda x,y: 60<x<77 and 50<y<93
        old_clef=strong_area(old,(0,0,112),clef_region,"#FF27CD")
        new_clef=strong_area(small,(5,-8,108),clef_region,"#FF27CD")
        assert new_clef>=old_clef*1.8,(suffix,old_clef,new_clef)
        for cx,cy,r in ((87,39.5,6),(40,39,6),(52,34,4),(49,68,4),(82,61,4)):
            area=lambda x,y: abs(x-cx)<=r and abs(y-cy)<=r
            before=strong_area(old,(0,0,112),area,"#E0E8EB")
            after=strong_area(small,(5,-8,108),area,"#E0E8EB")
            assert after>=before+2,(suffix,cx,cy,before,after)
        print(f"PASS: optical {suffix or 'warm'} collar {old_collar}->{new_collar}, clef {old_clef}->{new_clef} strong 48px ink; all star tips and holes preserved")

# Verify exact substitution positions independently of shape geometry.
expected = re.sub(r'#FF981F|#00D7EB', lambda m: {
    '#FF981F':'#00D7EB','#00D7EB':'#FF981F'}[m.group()],source)
assert (ASSETS / "wand-v26-blue.svg").read_text() == expected
assert (ASSETS / "wand-v26-open.svg").read_text() == re.sub(
    r'#E0E8EB|#FF981F|#00D7EB','#FF27CD',source)

with tempfile.TemporaryDirectory(prefix="music-creation-station-qt-") as temp:
    stub=Path(temp)/"Quickshell";stub.mkdir()
    (stub/"qmldir").write_text("module Quickshell\nStub 1.0 Stub.qml\nLazyLoader 1.0 LazyLoader.qml\n")
    (stub/"Stub.qml").write_text("import QtQuick\nItem {}\n")
    (stub/"LazyLoader.qml").write_text("import QtQuick\nLoader { id: deferred; default property alias body: deferred.sourceComponent }\n")
    engine=QQmlEngine();engine.addImportPath(temp)
    component=QQmlComponent(engine,QUrl.fromLocalFile(str(ROOT/"tests/components/music_creation_station_native_harness.qml")))
    assert not component.isError(),component.errorString()
    window=component.create()
    assert window is not None,component.errorString()
    QTest.qWait(300)
    music=window.findChild(QObject,"postApolloMusicCreationStationButton")
    dock=window.findChild(QObject,"musicCreationStationDock")
    projector=window.findChild(QObject,"postApolloProjectorButton")
    creation=window.findChild(QObject,"postApolloCreationStationButton")
    frame=window.findChild(QObject,"musicCreationStationWidgetFrame")
    chair=window.findChild(QObject,"creationStationWidgetFrame")
    assert music and dock and projector and creation and frame and chair
    for prop in ("width","height","idleBorderColor","color","softGlowEnabled","wideGlowEnabled","perimeterGlowEnabled"):
        assert projector.property(prop)==music.property(prop),prop
    art=music.findChild(QObject,"alternateProjectorArtwork")
    assert art and art.property("width")==48 and art.property("height")==48
    assert music.property("keyboardActivationSignal")=="leftClicked"
    assert music.property("interactive")
    for other in (projector,creation):
        assert not other.property("alternateArtworkGlowReady")
    assert window.findChild(QObject,"musicCreationStationDockSpectralRear")
    assert window.findChild(QObject,"musicCreationStationDockSpectralFront")

    def variant(suffix):
        QTest.qWait(120)
        assert music.property("alternateArtworkReady")
        assert music.property("alternateArtworkGlowReady")
        assert music.property("alternateArtworkSource").toString().endswith(f"wand-v26-dock{suffix}.svg")
        assert music.property("alternateArtworkGlowSource").toString().endswith(f"wand-v26-dock{suffix}-glow.svg")
        assert music.findChild(QObject,"alternateProjectorArtworkGlowVector") is not None
    variant("")
    window.setProperty("playbackState","playing")
    variant("-blue")
    QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,QPoint(270,50))
    assert window.property("musicClicks")==1 and window.property("musicOpen")
    assert not window.property("creationOpen")
    assert frame.property("visible") and frame.property("managed")
    variant("-open")
    window.setProperty("playbackState","paused")
    variant("-open")
    for name in ("managedHeaderClose","managedHeaderSoul","managedHeaderPrism","managedHeaderCube"):
        assert frame.findChild(QObject,name),name
    close=frame.findChild(QObject,"managedHeaderClose")
    center=close.mapToScene(QPointF(close.width()/2,close.height()/2))
    QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,QPoint(round(center.x()),round(center.y())))
    assert not window.property("musicOpen")
    variant("")
    dock.forceActiveFocus()
    QTest.keyClick(window,Qt.Key_Return)
    assert window.property("musicOpen")
    window.setProperty("playbackState","playing")
    variant("-open")
    frame.forceActiveFocus()
    QTest.keyClick(window,Qt.Key_Escape)
    assert not window.property("musicOpen")
    variant("-blue")
    QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,QPoint(160,50))
    assert window.property("creationOpen") and not window.property("musicOpen")
    assert chair.property("visible")
    QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,QPoint(270,50))
    assert window.property("creationOpen") and window.property("musicOpen")
    QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,QPoint(270,50))
    assert window.property("creationOpen") and not window.property("musicOpen")
    QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,QPoint(50,50))
    assert window.property("projectorClicks")==1 and window.property("creationOpen")
    window.close()
print("PASS: native 48px dock/artwork, independently owned blank managed surface, mouse/focused-key activation, close/Escape, palette override and restoration")
