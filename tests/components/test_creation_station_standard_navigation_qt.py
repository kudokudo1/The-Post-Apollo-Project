#!/usr/bin/env python3
"""Real shared ModeButton rail and independent blank Music workspace."""
import os
from pathlib import Path
import tempfile

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
os.environ.setdefault("QT_QUICK_BACKEND", "software")
from PySide6.QtCore import QObject, QPoint, QPointF, QUrl, Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickItem, QQuickWindow
from PySide6.QtTest import QTest, QSignalSpy

ROOT=Path(__file__).resolve().parents[2]
app=QGuiApplication([])
with tempfile.TemporaryDirectory(prefix="creation-mode-rail-") as temp:
    stub=Path(temp)/"Quickshell";stub.mkdir()
    (stub/"qmldir").write_text("module Quickshell\nStub 1.0 Stub.qml\nLazyLoader 1.0 LazyLoader.qml\n")
    (stub/"Stub.qml").write_text("import QtQuick\nItem {}\n")
    (stub/"LazyLoader.qml").write_text("import QtQuick\nLoader { id: deferred; default property alias body: deferred.sourceComponent }\n")
    engine=QQmlApplicationEngine();engine.addImportPath(temp)
    engine.load(QUrl.fromLocalFile(str(ROOT/"tests/components/creation_station_mode_rail_native_harness.qml")))
    assert engine.rootObjects()
    window=engine.rootObjects()[0]
    QTest.qWait(100)

    def visual_find(owner,name):
        if owner.objectName()==name:
            return owner
        if isinstance(owner,QQuickItem):
            for child in owner.childItems():
                found=visual_find(child,name)
                if found is not None: return found
        return None

    def find(owner,name):
        item=owner.findChild(QObject,name)
        if item is None: item=visual_find(owner,name)
        assert item is not None,name
        return item

    def click(item):
        p=item.mapToScene(QPointF(item.width()/2,item.height()/2))
        QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,QPoint(round(p.x()),round(p.y())))
        QTest.qWait(50)

    frame=find(window,"creationStationWidgetFrame")
    music=find(window,"musicCreationStationWidgetFrame")
    click(find(window,"postApolloCreationStationButton"))
    assert window.property("creationOpen") and frame.property("visible")
    QTest.qWait(150)
    frame.forceActiveFocus()
    QTest.qWait(60)
    assert frame.property("standardNavigationAvailable")
    def key(k,mods=Qt.NoModifier):
        QTest.keyClick(window,k,mods);QTest.qWait(80)
    def mode(id):assert frame.property("selectedModeId")==id,frame.property("selectedModeId")
    def sub(prop,id):assert frame.property(prop)==id,frame.property(prop)
    mode("palette")
    key(Qt.Key_Tab);mode("surface")
    key(Qt.Key_Right,Qt.ControlModifier);sub("selectedCanvasModeId","layers")
    key(Qt.Key_Left,Qt.ControlModifier);sub("selectedCanvasModeId","shape")
    key(Qt.Key_Tab);mode("actions")
    key(Qt.Key_Right,Qt.ControlModifier);sub("selectedMachineModeId","action")
    key(Qt.Key_Left,Qt.ControlModifier);sub("selectedMachineModeId","universal")
    key(Qt.Key_Tab);mode("textures")
    key(Qt.Key_Right,Qt.ShiftModifier);sub("selectedTextureModeId","generate")
    key(Qt.Key_Right,Qt.ShiftModifier);sub("selectedTextureModeId","info")
    key(Qt.Key_Right,Qt.ShiftModifier);sub("selectedTextureModeId","build")
    key(Qt.Key_Left,Qt.ShiftModifier);sub("selectedTextureModeId","info")
    key(Qt.Key_Right,Qt.ShiftModifier);sub("selectedTextureModeId","build")
    key(Qt.Key_Right,Qt.ControlModifier);sub("selectedMagickModeId","effects")
    key(Qt.Key_Right,Qt.ShiftModifier);sub("selectedEffectModeId","sound")
    key(Qt.Key_Right,Qt.ControlModifier);sub("selectedMagickModeId","fonts")
    key(Qt.Key_Tab);mode("saved")
    key(Qt.Key_Right,Qt.ControlModifier);sub("selectedLibraryModeId","archive")
    key(Qt.Key_Right,Qt.ShiftModifier);sub("archiveKind","looks")
    key(Qt.Key_Left,Qt.ShiftModifier);sub("archiveKind","colors")
    field=find(frame,"creationStationArchiveName")
    field.forceActiveFocus()
    QTest.qWait(30)
    assert not frame.property("standardNavigationAvailable")
    key(Qt.Key_H);mode("saved")
    frame.forceActiveFocus()
    key(Qt.Key_Tab);mode("palette")
    key(Qt.Key_Tab,Qt.ShiftModifier);mode("saved")
    key(Qt.Key_Tab);mode("palette")
    # Use the expanded working surface for the catalog-navigation witness.
    # Compact mode remains independently exercised below.
    window.resize(1340,650);window.setProperty("workshopHeight",450);QTest.qWait(100)
    nav=find(frame,"creationStationContentKeyboardNavigator")
    def selected():return nav.property("selectedItem")
    QTest.mouseMove(window,QPoint(1310,375))
    QTest.qWait(20)
    key(Qt.Key_Left)
    first=selected()
    assert first is not None and nav.property("keyboardPrimaryActive")
    assert first.property("contentKeyboardPrimary")
    key(Qt.Key_L)
    second=selected()
    assert second is not None and second.property("contentKeyboardPrimary")
    mode("palette")
    # Select a real catalog choice using shared cursor and Enter rather than
    # directly invoking its action. Traverse to the first visible catalog row.
    found=False
    for direction in [Qt.Key_J,Qt.Key_J,Qt.Key_H,Qt.Key_H,Qt.Key_J,Qt.Key_K,Qt.Key_K]:
        key(direction)
        current=selected()
        if current is not None and current.objectName().startswith("creationStationCatalogEntry_"):
            assert current.property("contentKeyboardPrimary")
            spy=QSignalSpy(current.triggered)
            key(Qt.Key_Return);mode("palette");assert spy.count()==1;found=True;break
    assert found,selected().objectName() if selected() else "none"
    window.setProperty("workshopHeight",240)
    window.setProperty("workshopWidth",330);QTest.qWait(80)
    key(Qt.Key_Tab,Qt.ShiftModifier);mode("saved")
    rail=find(frame,"creationStationMainModeRail")
    assert rail.property("contentX")>0
    window.setProperty("workshopWidth",860);QTest.qWait(80)
    cube=find(frame,"managedHeaderCube")
    cp=cube.mapToScene(QPointF(cube.width()/2,cube.height()/2)).toPoint()
    QTest.mouseClick(window,Qt.MiddleButton,pos=cp)
    QTest.qWait(80)
    assert frame.property("managedContextualMenuOpen")
    frame.forceActiveFocus()
    key(Qt.Key_Tab);mode("saved")
    # The fixture also mounts both dock buttons in this same QQuickWindow.
    # Restore the actual scoped frame focus to test its existing Escape route.
    frame.forceActiveFocus()
    key(Qt.Key_Escape)
    assert window.property("creationOpen") and not frame.property("managedContextualMenuOpen"),(window.property("creationOpen"),frame.property("managedContextualMenuOpen"),window.activeFocusItem().objectName())
    key(Qt.Key_Escape)
    assert not window.property("creationOpen")
    window.close()
print("PASS actual Syntagma main/submode, content cursor and safe catalog activation, text and compact boundary")
