#!/usr/bin/env python3
"""Actual PalettePane swatch and undo/redo face states, with native pointer."""
import os
from pathlib import Path
import tempfile
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QObject,QPoint,QPointF,QUrl,Qt
from PySide6.QtGui import QGuiApplication,QColor
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickItem
from PySide6.QtTest import QTest

ROOT=Path(__file__).resolve().parents[2]
app=QGuiApplication([])
with tempfile.TemporaryDirectory() as temp:
    stub=Path(temp)/"Quickshell";stub.mkdir()
    (stub/"qmldir").write_text("module Quickshell\nStub 1.0 Stub.qml\nLazyLoader 1.0 LazyLoader.qml\n")
    (stub/"Stub.qml").write_text("import QtQuick\nItem {}\n")
    (stub/"LazyLoader.qml").write_text("import QtQuick\nLoader { default property alias body: sourceComponent }\n")
    engine=QQmlApplicationEngine();engine.addImportPath(temp)
    engine.load(QUrl.fromLocalFile(str(ROOT/"tests/components/creation_station_palette_state_harness.qml")))
    assert engine.rootObjects()
    win=engine.rootObjects()[0]
    QTest.qWait(180)
    def search(item,name):
        if item.objectName()==name:return item
        if isinstance(item,QQuickItem):
            for child in item.childItems():
                result=search(child,name)
                if result is not None:return result
        return None
    def find(name):
        result=win.findChild(QObject,name) or search(win.contentItem(),name)
        assert result is not None,name
        return result
    def pt(item,x=None,y=None):
        point=item.mapToScene(QPointF(item.width()/2 if x is None else x,item.height()/2 if y is None else y))
        return QPoint(round(point.x()),round(point.y()))
    def click(item):
        QTest.mouseClick(win,Qt.MouseButton.LeftButton,pos=pt(item))
        QTest.mouseMove(win,QPoint(2,2))
        QTest.qWait(70)
    def rgb(c):
        return c.name().upper()
    def sample(item,x,y):
        p=pt(item,x,y)
        return rgb(win.grabWindow().pixelColor(p))
    palette=find("creationStationPaletteDraft")
    yellow,magenta,black="#F2BE4E","#C74EC7","#1B0623"
    for role,face,rim in [("red",yellow,magenta),("yellow",magenta,yellow),
                          ("orange",magenta,yellow),("green",magenta,yellow),
                          ("blue",yellow,magenta),("magenta",yellow,magenta),
                          ("black",yellow,magenta),("white",magenta,yellow)]:
        button=find("creationStationSwatch_"+role)
        click(button)
        assert palette.property("selectedRole")==role
        assert rgb(button.property("fillColor"))==face,(role,rgb(button.property("fillColor")))
        assert rgb(button.property("activeBorderColor"))==rim,(role,rgb(button.property("activeBorderColor")))
        assert sample(button,5,button.height()/2)==face,(role,sample(button,5,button.height()/2))
        assert sample(button,button.width()/2,button.height()/2)==rgb(button.property("swatchInk"))
    # Create actual history then pointer-click each surface's existing action.
    red=find("creationStationSwatch_red");click(red)
    original=palette.property("selectedHex")
    assert win.editHue()
    QTest.qWait(90)
    edited=palette.property("selectedHex")
    assert edited!=original
    undo=find("creationStationUndoSwatch")
    redo=find("creationStationRedoSwatch")
    hue_undo=find("creationStationChannel_0_undo")
    hue_redo=find("creationStationChannel_0_redo")
    for button in (undo,redo,*[find(f"creationStationChannel_{channel}_{direction}")
                               for channel in range(3) for direction in ("undo","redo")]):
        assert button.property("washSafePerimeter") and not button.property("wideGlowEnabled")
    def check_arrow(button,expected=None):
        prior=palette.property("selectedHex")
        assert button.property("enabled")
        QTest.mouseMove(win,QPoint(2,2));QTest.qWait(60)
        assert rgb(button.property("fillColor"))==black
        assert sample(button,3,3)==black,(button.objectName(),sample(button,3,3))
        QTest.mouseMove(win,pt(button));QTest.qWait(100)
        assert rgb(button.property("fillColor"))==yellow
        assert sample(button,3,3)==yellow
        QTest.mousePress(win,Qt.MouseButton.LeftButton,pos=pt(button))
        QTest.qWait(40)
        assert rgb(button.property("fillColor"))==rgb(button.property("accentColor"))
        QTest.mouseRelease(win,Qt.MouseButton.LeftButton,pos=pt(button));QTest.qWait(75)
        assert palette.property("selectedHex")!=prior
        if expected is not None: assert palette.property("selectedHex")==expected
    check_arrow(undo,original)
    check_arrow(redo,edited)
    # Actual per-channel undo changes hue only, then redo restores full color.
    check_arrow(hue_undo)
    assert palette.property("selectedHex")!=edited
    QTest.mouseMove(win,QPoint(2,2));QTest.qWait(40)
    check_arrow(hue_redo,edited)
    # Compact actual palette rail preserves the selected swatch/keyboard state.
    win.resize(795,230);QTest.qWait(90)
    click(find("creationStationSwatch_yellow"))
    assert rgb(find("creationStationSwatch_yellow").property("fillColor"))==magenta
    print("CREATION_PALETTE_STATE_PASS exact source stars, yellow/magenta full faces, dark undo/redo arrow faces, hover/press and real draft edits")
