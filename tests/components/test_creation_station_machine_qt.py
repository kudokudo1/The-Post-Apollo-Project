#!/usr/bin/env python3
"""Native Machine subrail using the exact existing shared ModeButton family."""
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
with tempfile.TemporaryDirectory(prefix="creation-machine-") as temp:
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
    palette=find(frame,"creationStationPalettePane")
    draft=find(frame,"creationStationPaletteDraft")
    click(find(palette,"creationStationSwatch_blue"))
    state=doc(draft)
    click(find(frame,"creationStationMode_textures"))
    click(find(frame,"creationStationMagickMode_effects"))
    assert not frame.selectMachineMode("action")
    click(find(frame,"creationStationMode_actions"))
    assert frame.property("selectedModeId")=="actions"
    rail=find(frame,"creationStationMachineSubModeRail")
    content=find(frame,"creationStationMachineModeContent")
    main=find(frame,"creationStationMainModeRail")
    assert rail.mapToScene(QPointF(0,0)).y()>main.mapToScene(QPointF(0,main.height())).y()
    assert content.mapToScene(QPointF(0,0)).y()>=main.mapToScene(QPointF(0,main.height())).y()+8
    assert abs(rail.mapToScene(QPointF(0,0)).y()-content.mapToScene(QPointF(0,content.height())).y()-8)<.1
    body=find(frame,"creationStationMachineBody")
    assert abs(rail.mapToScene(QPointF(0,rail.height())).y()-body.mapToScene(QPointF(0,body.height())).y())<.1
    buttons=[find(frame,"creationStationMachineMode_"+mode) for mode in ("universal","action","special","actuators")]
    assert [b.property("labelText") for b in buttons]==["Universal","Action","Special","Actuators"]
    assert all(b.height()==28 and b.property("labelFontSize")==10 and b.property("textOnly") and not b.property("bordered") for b in buttons)
    for left,right in zip(buttons,buttons[1:]):
        assert abs(right.mapToScene(QPointF(0,0)).x()-left.mapToScene(QPointF(left.width(),0)).x()-5)<.1
    assert content.property("modeId")=="universal" and buttons[0].property("selected")
    for i,mode in enumerate(("universal","action","special","actuators")):
        click(buttons[i])
        assert content.property("modeId")==mode
        assert [b.property("selected") for b in buttons]==[i==j for j in range(4)]
        if mode=="universal":
            specimen=visual_find(content,"creationStationUniversalPane")
            assert specimen is not None and specimen.isVisible()
            assert visual_find(specimen,"creationStationUniversalCloseSpecimen") is not None
        else:
            assert visual_find(content,"creationStationUniversalPane") is None
    buttons[1].forceActiveFocus()
    QTest.keyClick(window,Qt.Key_Return)
    assert content.property("modeId")=="action"
    assert not frame.selectMachineMode("invalid")
    assert content.property("modeId")=="action"
    click(find(frame,"creationStationMode_textures"))
    assert frame.findChild(QObject,"creationStationMachineSubModeRail") is None
    assert find(frame,"creationStationMagickModeContent").property("modeId")=="effects"
    click(find(frame,"creationStationMode_palette"))
    assert doc(draft)==state and draft.property("selectedRole")=="blue"
    for mode in ("surface","saved"):
        click(find(frame,"creationStationMode_"+mode))
        assert frame.findChild(QObject,"creationStationMachineSubModeRail") is None
    click(find(frame,"creationStationMode_actions"))
    assert find(frame,"creationStationMachineModeContent").property("modeId")=="action"
    click(find(window,"postApolloMusicCreationStationButton"))
    music=find(window,"musicCreationStationWidgetFrame")
    assert music.findChild(QObject,"creationStationMachineSubModeRail") is None
    assert not music.selectMachineMode("action")
    assert window.property("creationOpen")
    frame.forceActiveFocus()
    QTest.keyClick(window,Qt.Key_Escape)
    assert not window.property("creationOpen") and window.property("musicOpen")
    click(find(window,"postApolloCreationStationButton"))
    assert find(frame,"creationStationMachineModeContent").property("modeId")=="action"
    assert doc(draft)==state
    window.close()
print("PASS: Machine shared compact Universal/Action/Special/Actuators navigation, native pointer/keyboard, independent selections, Universal specimen only, Palette and Magick preserved, Music blank, close/Escape")
