#!/usr/bin/env python3
"""Actual CPU++ settings panes; only a synthetic passive registry, no real provider."""
import os
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QObject, QPointF, Qt, QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlComponent, QQmlEngine
from PySide6.QtQuick import QQuickItem
from PySide6.QtTest import QTest
app=QGuiApplication([])
engine=QQmlEngine()
folder=Path(__file__).resolve().parent
engine.addImportPath(str(folder/"fixtures/scroll-owner-stubs"))
component=QQmlComponent(engine,QUrl.fromLocalFile(str(folder/"cpuplus_settings_scroll_harness.qml")))
assert not component.isError(),component.errors()
window=component.create()
assert window is not None,component.errors()
QTest.qWait(200)
for name in ("SettingsAiConnectionsPane","SettingsConnectionsOverviewPane","SettingsConnectionsListPane"):
    pane=window.findChild(QObject,"cpuplusScroll"+name)
    rail=window.findChild(QObject,"cpuplusRail"+name)
    assert pane and rail and rail.property("visible"),name
    assert rail.property("scrollable"),name
    pos=rail.mapToScene(QPointF(rail.property("width")/2,rail.property("height")*.8))
    QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,pos.toPoint())
    QTest.qWait(250)
    assert pane.property("contentY")>pane.property("originY"),name
    assert rail.handleKey(Qt.Key_End,0)
    QTest.qWait(100)
    assert rail.property("scrollRatio")>.95
    assert rail.handleKey(Qt.Key_Home,0)
    QTest.qWait(100)
    assert rail.property("scrollRatio")<.05
assert window.property("selections")==window.property("ownerRequests")==0
print("CPU++ three real settings rails native Qt: PASS")
