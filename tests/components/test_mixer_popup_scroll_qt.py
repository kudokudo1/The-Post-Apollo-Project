#!/usr/bin/env python3
"""Real popup ListView/Neon rail test; no system audio owner or request."""
import os
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
os.environ.setdefault("QT_QUICK_BACKEND", "software")
from PySide6.QtCore import QObject, QPoint, QPointF, Qt, QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlComponent, QQmlEngine
from PySide6.QtTest import QTest
from PySide6.QtQuick import QQuickItem

app = QGuiApplication([])
engine = QQmlEngine()
component = QQmlComponent(engine, QUrl.fromLocalFile(str(Path(__file__).with_name("mixer_popup_scroll_harness.qml").resolve())))
assert not component.isError(), component.errors()
window = component.create()
assert window is not None, component.errors()
QTest.qWait(100)
for name, point in (("outputpicker", QPoint(100,105)), ("sourcepicker", QPoint(545,445))):
    QTest.mouseClick(window, Qt.LeftButton, Qt.NoModifier, point)
    QTest.qWait(150)
    pane=window.findChild(QObject, "mixer-"+name+"-list")
    rail=window.findChild(QObject, "mixer-"+name+"-rail")
    assert pane and rail and rail.property("visible"), name
    assert rail.property("scrollable"), name
    assert rail.property("accountForContentOrigin"), name
    assert rail.property("reservedExtent") >= rail.property("width"), name
    assert rail.parentItem() == pane.parentItem(), name
    # Click the actual rail below its initial thumb to page down.
    pos=rail.mapToScene(QPointF(rail.property("width") / 2, rail.property("height") * .8))
    QTest.mouseClick(window, Qt.LeftButton, Qt.NoModifier, pos.toPoint())
    QTest.qWait(250)
    assert pane.property("contentY") > pane.property("originY"), name
    assert rail.handleKey(Qt.Key_End,0), name
    QTest.qWait(100)
    assert rail.property("scrollRatio") > .95, name
    assert rail.handleKey(Qt.Key_Home,0), name
    QTest.qWait(100)
    assert rail.property("scrollRatio") < .05, name
    QTest.keyClick(window,Qt.Key_Escape)
    QTest.qWait(100)
    assert not rail.property("visible"), name
assert window.property("outputRequests")==window.property("sourceRequests")==0
print("Mixer real popup scroll native Qt: PASS")
