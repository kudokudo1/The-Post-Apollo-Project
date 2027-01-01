#!/usr/bin/env python3
"""Actual Publisher access/template scroll views; no file, network or grant owner."""
import os
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QObject, QPoint, QPointF, Qt, QUrl
from PySide6.QtGui import QGuiApplication, QWheelEvent
from PySide6.QtQml import QQmlComponent, QQmlEngine
from PySide6.QtQuick import QQuickItem
from PySide6.QtTest import QTest
app=QGuiApplication([])
engine=QQmlEngine()
folder=Path(__file__).resolve().parent
engine.addImportPath(str(folder/"fixtures/publisher-scroll-stubs"))
component=QQmlComponent(engine,QUrl.fromLocalFile(str(folder/"publisher_scroll_harness.qml")))
assert not component.isError(),component.errors()
window=component.create()
assert window is not None,component.errors()
QTest.qWait(200)
for name in ("AccessPane-scroll","TemplatePane-templateScroll","TemplatePane-savedScroll"):
    pane=window.findChild(QObject,"publisherScroll"+name)
    rail=window.findChild(QObject,"publisherRail"+name)
    assert pane and rail and rail.property("visible"),name
    assert rail.property("scrollable"),name
    if name.endswith("savedScroll"):
        outer=window.findChild(QObject,"publisherScrollTemplatePane-templateScroll")
        # Ensure nested viewport is visible before real pointer interaction.
        outer.setProperty("contentY", max(0,pane.mapToItem(outer,QPointF(0,0)).y()-35))
        QTest.qWait(100)
        outer_y=outer.property("contentY")
        assert rail.property("nestedPaneDetected"),name
    pos=rail.mapToScene(QPointF(rail.property("width")/2,rail.property("height")*.8))
    QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,pos.toPoint())
    QTest.qWait(250)
    assert pane.property("contentY")>pane.property("originY"),name
    assert rail.handleKey(Qt.Key_End,0)
    QTest.qWait(100)
    assert rail.property("scrollRatio")>.95
    if name.endswith("savedScroll"):
        pos=pane.mapToScene(QPointF(30,30))
        event=QWheelEvent(pos,pos,QPoint(),QPoint(0,-120),Qt.NoButton,Qt.NoModifier,Qt.ScrollUpdate,False)
        QGuiApplication.sendEvent(window,event)
        QTest.qWait(100)
        assert outer.property("contentY")==outer_y,"nested wheel leaked into outer form"
    assert rail.handleKey(Qt.Key_Home,0)
    QTest.qWait(100)
    assert rail.property("scrollRatio")<.05
assert window.property("ownerRequests")==0
print("Publisher real access/template and nested list native Qt: PASS")
