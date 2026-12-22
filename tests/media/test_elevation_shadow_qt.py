"""Offscreen raster check for the same passive painter mounted by MediaDeckW."""
import os, sys
from pathlib import Path

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
os.environ.setdefault("QT_QUICK_BACKEND", "software")
from PySide6.QtCore import QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickView

root = Path(__file__).resolve().parents[2]
app = QGuiApplication([])
view = QQuickView()
url = QUrl.fromLocalFile(str(root / "widgets" / "ElevationWitness.qml"))
from PySide6.QtQml import QQmlComponent
component = QQmlComponent(view.engine())
component.setData(b"""
import QtQuick
Item {
    width: 120; height: 95
    property real elevation: 0
    property real seamGap: 0
    property real shift: 0
    Rectangle { anchors.fill: parent; color: "#d9d9d9" }
    Item {
        x: parent.shift
        anchors.top: parent.top; anchors.bottom: parent.bottom
        width: parent.width
        MediaDeckElevationShadow {
            anchors.fill: parent
            body: Qt.rect(25, 25, 70, 32)
            elevation: parent.parent.elevation
        }
        Rectangle { x: 25; y: 25; width: 70; height: 32; color: "#918b9a" }
        MediaDeckElevationShadow {
            anchors.fill: parent
            body: Qt.rect(25, 25, 70, 32)
            elevation: parent.parent.elevation
            gap: parent.parent.seamGap
            occlusionOnly: true
            occludedEdge: "left"
            receivesDeckShade: true
        }
    }
}
""", url)
item = component.create()
assert item is not None, [e.toString() for e in component.errors()]
view.setContent(url, component, item)
view.resize(120, 95)
view.show()
from time import sleep
def frame():
    for _ in range(14):
        app.processEvents()
        sleep(.012)
    result = view.grabWindow()
    assert not result.isNull(), "Qt did not produce a frame"
    return result
def light(img, x, y): return img.pixelColor(x,y).red()
low = frame()
item.setProperty("elevation", 1)
high = frame()
assert light(low, 26, 40) < light(high, 26, 40), "raised face retains dock shade"
assert light(low, 60, 66) > light(high, 60, 66), "raised cast did not spread"
assert light(low, 60, 57) < light(high, 60, 57), "raised shadow did not soften"
item.setProperty("shift", 4)
shifted = frame()
assert light(shifted, 64, 66) == light(high, 60, 66), "cast did not follow module"
print("PASS Qt raster: dock shade fades, raised shadow spreads/softens, translated as a unit")
