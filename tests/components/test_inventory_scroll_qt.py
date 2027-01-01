#!/usr/bin/env python3
"""Actual storage and loose Gear inventory rails, read-only synthetic fixtures."""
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
component=QQmlComponent(engine,QUrl.fromLocalFile(str(Path(__file__).with_name("inventory_scroll_harness.qml").resolve())))
assert not component.isError(),component.errors()
window=component.create()
assert window is not None,component.errors()
QTest.qWait(200)
for list_name, rail_name in (("angelSaveCardStorageRows","angelSaveCardStorageRail"),("apolloHubGearCatalogScroll","apolloHubGearCatalogRail")):
    pane=window.findChild(QObject,list_name)
    rail=window.findChild(QObject,rail_name)
    assert pane and rail and rail.property("visible"),rail_name
    assert rail.property("scrollable"),rail_name
    pos=rail.mapToScene(QPointF(rail.property("width")/2,rail.property("height")*.8))
    QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,pos.toPoint())
    QTest.qWait(250)
    assert pane.property("contentY")>pane.property("originY"),rail_name
    assert rail.handleKey(Qt.Key_End,0)
    QTest.qWait(100)
    assert rail.property("scrollRatio")>.95
    assert rail.handleKey(Qt.Key_Home,0)
    QTest.qWait(100)
    assert rail.property("scrollRatio")<.05
assert window.property("requests")==0
print("ANGEL and Gear actual inventory rails native Qt: PASS")
