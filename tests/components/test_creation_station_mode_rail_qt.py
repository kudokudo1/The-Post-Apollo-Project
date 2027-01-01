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
from PySide6.QtTest import QTest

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
    rail=find(frame,"creationStationMainModeRail")
    content=find(frame,"creationStationModeContent")
    names=[("palette","Palette"),("surface","Canvas"),("actions","Machine"),
           ("textures","Magick"),("saved","Library")]
    buttons=[find(frame,"creationStationMode_"+mode) for mode,label in names]
    assert [button.property("labelText") for button in buttons]==[label for mode,label in names]
    assert all(button.property("textOnly") and button.property("labelFontSize")==12 for button in buttons)
    assert all(not button.property("bordered") for button in buttons)
    assert [b.property("magickArtwork") for b in buttons]==[False,False,False,True,False]
    art=visual_find(buttons[3],"magickArtwork")
    assert art and art.property("participating")
    assert all(button.height()==38 for button in buttons)
    assert not rail.property("interactive")
    assert frame.property("selectedModeId")=="palette"
    assert content.property("modeId")=="palette"
    assert content.findChild(QObject,"creationStationPalettePane") is not None
    assert [button.property("selected") for button in buttons]==[True,False,False,False,False]
    header=find(frame,"managedHeaderClose")
    railtop=rail.mapToScene(QPointF(0,0)).y()
    assert header.mapToScene(QPointF(0,header.height())).y() < railtop
    assert content.mapToScene(QPointF(0,0)).y()>=railtop+rail.height()+8
    for left,right in zip(buttons,buttons[1:]):
        leftedge=left.mapToScene(QPointF(left.width(),0)).x()
        rightedge=right.mapToScene(QPointF(0,0)).x()
        assert abs(rightedge-leftedge-6)<.1
    capture=os.environ.get("CREATION_STATION_RAIL_CAPTURE")
    if capture:
        image=window.grabWindow()
        p=frame.mapToScene(QPointF(0,0))
        assert image.copy(round(p.x()),round(p.y()),round(frame.width()),round(frame.height())).save(capture)

    for i,(mode,_) in enumerate(names):
        click(buttons[i])
        assert frame.property("selectedModeId")==mode
        assert content.property("modeId")==mode
        assert [button.property("selected") for button in buttons]==[j==i for j in range(5)]
        assert (content.findChild(QObject,"creationStationPalettePane") is not None)==(mode=="palette")
    # Keyboard activation still uses the same shared button.
    buttons[2].forceActiveFocus()
    QTest.keyClick(window,Qt.Key_Return)
    assert frame.property("selectedModeId")=="actions"
    assert not frame.selectWorkshopMode("invalid")
    assert frame.property("selectedModeId")=="actions"

    # At smaller footprints, the same single horizontal rail scrolls
    # instead of squeezing labels together or introducing new controls.
    window.setProperty("workshopWidth",330)
    QTest.qWait(80)
    assert rail.property("interactive")
    assert rail.property("contentWidth")>rail.width()
    buttons[-1].forceActiveFocus()
    QTest.qWait(30)
    assert rail.property("contentX")>0
    p=buttons[-1].mapToScene(QPointF(buttons[-1].width()/2,0)).x()
    left=rail.mapToScene(QPointF(0,0)).x()
    assert left<p<left+rail.width()
    click(buttons[-1])
    assert frame.property("selectedModeId")=="saved"
    window.setProperty("workshopWidth",860)
    QTest.qWait(80)

    # Open Music beside the general workshop: same shared frame, no modes,
    # no selected controls or active tool container inherited.
    click(find(window,"postApolloMusicCreationStationButton"))
    assert window.property("musicOpen") and window.property("creationOpen")
    assert music.property("visible") and not music.property("modeRailEnabled")
    assert music.findChild(QObject,"creationStationMainModeRail") is None
    assert music.findChild(QObject,"creationStationModeContent") is None
    assert not music.selectWorkshopMode("palette")
    assert frame.property("selectedModeId")=="saved"
    assert frame.mapToScene(QPointF(frame.width(),0)).x() < music.mapToScene(QPointF(0,0)).x()
    click(find(music,"managedHeaderClose"))
    assert not window.property("musicOpen") and window.property("creationOpen")
    # Shared contextual buttons have not moved; native close and Escape
    # must still operate on the general workshop itself.
    for name in ("managedHeaderSoul","managedHeaderPrism","managedHeaderCube","managedHeaderClose"):
        find(frame,name)
    frame.forceActiveFocus()
    QTest.keyClick(window,Qt.Key_Escape)
    assert not window.property("creationOpen")
    click(find(window,"postApolloCreationStationButton"))
    assert window.property("creationOpen")
    click(find(frame,"managedHeaderClose"))
    assert not window.property("creationOpen")
    window.close()
print("PASS: shared five-mode top rail; native pointer/keyboard selection, narrow-scroll/no overlap, empty body, Music stays blank, independent close/Escape")
