#!/usr/bin/env python3
"""Test the real candidate composition in a disposable Qt Quick GL window."""
from pathlib import Path
from PySide6.QtCore import QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlEngine, QQmlComponent
from PySide6.QtTest import QTest
app = QGuiApplication([])
engine = QQmlEngine()
comp = QQmlComponent(engine)
comp.setData(b"""
import QtQuick
import "../../components"
Window {
    visible: true; width: 140; height: 140
    color: "black"
    property bool opened: false
    property bool night: false
    WeatherCandidateArtwork {
        id: candidate
        width: 90; height: 90
        dockArtwork: true
        dockOpen: opened
        legacyMode: night ? "night-weather" : "sun"
        conditionState: ({label:"SUNNY / CLEAR"})
        reading: ({uvIndex: 2})
        cycle: ({solar:night ? "night" : "day", moonPhase:"full"})
    }
    function state() { return [candidate.candidate,candidate.available,candidate.dockTintActive].join(","); }
}
""", QUrl.fromLocalFile(str(Path(__file__).with_name("WeatherMagentaFixture.qml"))))
assert not comp.isError(), [str(e) for e in comp.errors()]
window = comp.create()
assert window is not None
try:
    def wait(expected):
        for _ in range(25):
            QTest.qWait(100)
            if window.state() == expected:
                return
        raise AssertionError((expected, window.state()))
    wait("sun-uv-low,true,false")
    window.setProperty("opened", True)
    wait("sun-uv-low,true,true")
    window.setProperty("night", True)
    wait("moon-full,true,true")
    window.setProperty("opened", False)
    wait("moon-full,true,false")
    print("Weather dock GL tint active only on open for solar and lunar artwork")
finally:
    window.close()
