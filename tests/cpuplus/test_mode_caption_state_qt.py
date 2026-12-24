#!/usr/bin/env python3
"""Exercise actual ModeButton palette with the CPU++ production caption binding."""
import os
from pathlib import Path

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
os.environ.setdefault("QT_QUICK_BACKEND", "software")

from PySide6.QtCore import QPoint, QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlEngine, QQmlComponent
from PySide6.QtTest import QTest

root = Path(__file__).resolve().parents[2]
source = (root / "widgets/CpuPlusW.qml").read_text()
caption = source.split("id: modeCaption\n", 1)[1].split("quietOpacity:", 1)[0]
binding = caption[caption.index("color:"):].strip()
assert "telemetryLabel: cpuPlusWindow.cpuFluoroscopeObservation.label" in source

app = QGuiApplication([])
engine = QQmlEngine()
component = QQmlComponent(engine)
component.setData("""
import QtQuick
import "../../components"
Window {
    visible: true; width: 220; height: 110
    property bool chosen: false
    property bool highlighted: false
    ModeButton {
        id: modeButton
        x: 50; y: 15; width: 120; height: 75
        customArtwork: true
        selected: chosen
        keyboardActive: true
        keyboardSelected: highlighted
        readonly property bool isPressed: pressed
        readonly property bool isSelected: selected
        readonly property bool isHovered: hovered
        QuietText { id: caption; text: "KILL"; CAPTION_BINDING }
    }
    function ink() { return String(caption.color); }
    function whiteInk() { return String(Colors.white); }
    function orangeInk() { return String(Colors.orange); }
    function magentaInk() { return String(Colors.magenta); }
}
""".replace("CAPTION_BINDING", binding).encode(),
    QUrl.fromLocalFile(str(Path(__file__).with_name("ModeCaptionFixture.qml"))))
assert not component.isError(), [str(error) for error in component.errors()]
window = component.create()
assert window is not None, [str(error) for error in component.errors()]
try:
    QTest.mouseMove(window, QPoint(10, 7))
    QTest.qWait(100)
    assert window.ink() == window.whiteInk(), window.ink()
    window.setProperty("highlighted", True)
    QTest.qWait(50)
    assert window.ink() == window.orangeInk()
    window.setProperty("chosen", True)
    QTest.qWait(50)
    assert window.ink() == window.magentaInk()
    window.setProperty("highlighted", False)
    QTest.qWait(50)
    assert window.ink() == window.magentaInk()
    print("CPU++ captions: idle white, hover orange, selection magenta PASS")
finally:
    window.close()
