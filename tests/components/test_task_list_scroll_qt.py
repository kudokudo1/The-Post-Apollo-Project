#!/usr/bin/env python3
"""Actual TASKS Today list, using only synthetic read-only records."""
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
component=QQmlComponent(engine,QUrl.fromLocalFile(str(Path(__file__).with_name("task_list_scroll_harness.qml").resolve())))
assert not component.isError(),component.errors()
window=component.create()
assert window is not None,component.errors()
QTest.qWait(200)
for name in ("todaypane-dueList","plannerpane-agendaList","projectspane-projectList","projectspane-taskList","plannerschedulepane-taskList"):
    if name.startswith("plannerschedule"):
        schedule=window.findChild(QObject,"task-schedule-fixture")
        assert schedule.setProperty("visible",True)
        schedule.setProperty("z",20)
        QTest.qWait(100)
    pane=window.findChild(QObject,"task-"+name)
    # There are two scheduling panes (standalone fixture and Planner's
    # hidden child); resolve the exact visible fixture ownership.
    if name.startswith("plannerschedule"):
        pane=schedule.findChild(QObject,"task-"+name)
        rail=schedule.findChild(QObject,"task-"+name+"-rail")
    else:
        rail=window.findChild(QObject,"task-"+name+"-rail")
    assert pane and rail and rail.property("visible"), name
    assert rail.property("reservedExtent")==12, name
    assert rail.property("scrollable"), name
    assert rail.parentItem()==pane.parentItem(), name
    assert rail.property("x")+rail.property("width") <= pane.parentItem().property("width"), name
    pos=rail.mapToScene(QPointF(rail.property("width")/2,rail.property("height")*.8))
    QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,pos.toPoint())
    QTest.qWait(250)
    assert pane.property("contentY")>pane.property("originY"), name
    assert rail.handleKey(Qt.Key_End,0), name
    QTest.qWait(100)
    assert rail.property("scrollRatio")>.95, name
    assert rail.handleKey(Qt.Key_Home,0), name
    QTest.qWait(100)
    assert rail.property("scrollRatio")<.05, name
assert window.property("opened")==0
print("TASKS five real list rails native Qt: PASS")
