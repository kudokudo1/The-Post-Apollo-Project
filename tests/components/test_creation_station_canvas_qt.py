#!/usr/bin/env python3
"""Native Canvas subrail using the exact existing shared ModeButton family."""
import os,tempfile
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QObject,QPoint,QPointF,QUrl,Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickItem,QQuickWindow
from PySide6.QtTest import QTest

ROOT=Path(__file__).resolve().parents[2]
app=QGuiApplication([])
with tempfile.TemporaryDirectory(prefix="creation-canvas-") as temp:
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
        if owner.objectName()==name:return owner
        if isinstance(owner,QQuickItem):
            for child in owner.childItems():
                found=visual_find(child,name)
                if found is not None:return found
        return None
    def find(owner,name):
        item=owner.findChild(QObject,name)
        if item is None:item=visual_find(owner,name)
        assert item is not None,name
        return item
    def click(item):
        p=item.mapToScene(QPointF(item.width()/2,item.height()/2))
        QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,QPoint(round(p.x()),round(p.y())))
        QTest.qWait(70)
    def doc(state):
        value=state.property("document")
        return value.toVariant() if hasattr(value,"toVariant") else value

    frame=find(window,"creationStationWidgetFrame")
    click(find(window,"postApolloCreationStationButton"))
    draft=find(frame,"creationStationPaletteDraft")
    click(find(frame,"creationStationSwatch_blue"))
    click(find(frame,"creationStationPickerShape_star"))
    state=doc(draft)
    click(find(frame,"creationStationMode_actions"))
    click(find(frame,"creationStationMachineMode_special"))
    click(find(frame,"creationStationMode_textures"))
    click(find(frame,"creationStationMagickMode_effects"))
    click(find(frame,"creationStationMode_saved"))
    click(find(frame,"creationStationLibraryMode_archive"))
    assert not frame.selectCanvasMode("format")
    click(find(frame,"creationStationMode_surface"))
    assert frame.property("selectedModeId")=="surface"
    rail=find(frame,"creationStationCanvasSubModeRail")
    content=find(frame,"creationStationCanvasModeContent")
    main=find(frame,"creationStationMainModeRail")
    body=find(frame,"creationStationCanvasBody")
    assert content.mapToScene(QPointF(0,0)).y()>=main.mapToScene(QPointF(0,main.height())).y()+8
    assert abs(rail.mapToScene(QPointF(0,0)).y()-content.mapToScene(QPointF(0,content.height())).y()-8)<.1
    assert abs(rail.mapToScene(QPointF(0,rail.height())).y()-body.mapToScene(QPointF(0,body.height())).y())<.1
    buttons=[find(frame,"creationStationCanvasMode_"+mode) for mode in ("shape","layers","holes","format")]
    assert [b.property("labelText") for b in buttons]==["Shape","Positive","Negative","Format"]
    assert all(b.height()==28 and b.property("labelFontSize")==10 and b.property("textOnly") and not b.property("bordered") for b in buttons)
    for left,right in zip(buttons,buttons[1:]):
        assert abs(right.mapToScene(QPointF(0,0)).x()-left.mapToScene(QPointF(left.width(),0)).x()-5)<.1
    assert content.property("modeId")=="shape" and buttons[0].property("selected")
    for i,mode in enumerate(("shape","layers","holes","format")):
        click(buttons[i])
        assert content.property("modeId")==mode
        assert [b.property("selected") for b in buttons]==[i==j for j in range(4)]
        assert content.childItems()==[]
    buttons[1].forceActiveFocus()
    QTest.keyClick(window,Qt.Key_Return)
    assert content.property("modeId")=="layers"
    assert not frame.selectCanvasMode("invalid")
    click(find(frame,"creationStationMode_textures"))
    assert frame.findChild(QObject,"creationStationCanvasSubModeRail") is None
    assert find(frame,"creationStationMagickModeContent").property("modeId")=="effects"
    click(find(frame,"creationStationMode_actions"))
    assert find(frame,"creationStationMachineModeContent").property("modeId")=="special"
    click(find(frame,"creationStationMode_saved"))
    assert find(frame,"creationStationLibraryModeContent").property("modeId")=="archive"
    click(find(frame,"creationStationMode_palette"))
    assert doc(draft)==state and draft.property("selectedRole")=="blue"
    assert draft.property("pickerShape")=="star"
    click(find(frame,"creationStationMode_surface"))
    assert find(frame,"creationStationCanvasModeContent").property("modeId")=="layers"
    click(find(window,"postApolloMusicCreationStationButton"))
    music=find(window,"musicCreationStationWidgetFrame")
    assert music.findChild(QObject,"creationStationCanvasSubModeRail") is None
    assert not music.selectCanvasMode("format")
    frame.forceActiveFocus()
    QTest.keyClick(window,Qt.Key_Escape)
    assert not window.property("creationOpen") and window.property("musicOpen")
    click(find(window,"postApolloCreationStationButton"))
    assert find(frame,"creationStationCanvasModeContent").property("modeId")=="layers"
    assert doc(draft)==state
    window.close()
print("PASS: Canvas Shape/Positive/Negative/Format native bottom navigation, independent blank views, all other modes and Star preserved, Music blank, close/Escape")
