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
    host=pane.parentItem()
    original_width=host.width()
    for probe_width in (140,280,360,original_width):
        host.setWidth(probe_width)
        QTest.qWait(80)
        inner,outer=rail.property("gutterInnerEdge"),rail.property("gutterOuterEdge")
        assert rail.property("centeredGutter") and abs((rail.x()-inner)-(outer-rail.x()-rail.width()))<.6,(name,probe_width,inner,rail.x(),outer)
        assert rail.x()>=inner-.1 and rail.x()+rail.width()<=outer+.1,name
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
    start=rail.mapToScene(QPointF(rail.width()/2,rail.handleY()+rail.activeHandleExtent()/2)).toPoint()
    end=rail.mapToScene(QPointF(rail.width()/2,rail.height()*.7)).toPoint()
    QTest.mousePress(window,Qt.LeftButton,Qt.NoModifier,start)
    QTest.mouseMove(window,end,100)
    QTest.mouseRelease(window,Qt.LeftButton,Qt.NoModifier,end)
    QTest.qWait(150)
    assert rail.property("scrollRatio")>.2,(name,rail.property("scrollRatio"))
assert window.property("selections")==window.property("ownerRequests")==0
print("CPU++ three real settings rails native Qt compact/wide center and pointer/key: PASS")
