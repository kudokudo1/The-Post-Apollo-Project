#!/usr/bin/env python3
"""Native SVG, color-local aura and standard module interactions."""
import hashlib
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
    return [(e.tag, {k: v for k, v in e.attrib.items() if k != "fill"})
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
        assert music.property("alternateArtworkSource").toString().endswith(f"wand-v26{suffix}.svg")
        assert music.property("alternateArtworkGlowSource").toString().endswith(f"wand-v26{suffix}-glow.svg")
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
