#!/usr/bin/env python3
"""Native Library subrail using the exact existing shared ModeButton family."""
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
with tempfile.TemporaryDirectory(prefix="creation-library-") as temp:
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
    state=doc(draft)
    click(find(frame,"creationStationMode_actions"))
    click(find(frame,"creationStationMachineMode_special"))
    click(find(frame,"creationStationMode_textures"))
    click(find(frame,"creationStationMagickMode_effects"))
    assert not frame.selectLibraryMode("archive")
    click(find(frame,"creationStationMode_saved"))
    assert frame.property("selectedModeId")=="saved"
    rail=find(frame,"creationStationLibrarySubModeRail")
    content=find(frame,"creationStationLibraryModeContent")
    main=find(frame,"creationStationMainModeRail")
    assert rail.mapToScene(QPointF(0,0)).y()>main.mapToScene(QPointF(0,main.height())).y()
    assert content.mapToScene(QPointF(0,0)).y()>=main.mapToScene(QPointF(0,main.height())).y()+8
    assert abs(rail.mapToScene(QPointF(0,0)).y()-content.mapToScene(QPointF(0,content.height())).y()-8)<.1
    body=find(frame,"creationStationLibraryBody")
    assert abs(rail.mapToScene(QPointF(0,rail.height())).y()-body.mapToScene(QPointF(0,body.height())).y())<.1
    buttons=[find(frame,"creationStationLibraryMode_"+mode) for mode in ("workshop","archive")]
    assert [b.property("labelText") for b in buttons]==["Workshop","Archive"]
    assert all(b.height()==28 and b.property("labelFontSize")==10 and b.property("textOnly") and not b.property("bordered") for b in buttons)
    assert abs(buttons[1].mapToScene(QPointF(0,0)).x()-buttons[0].mapToScene(QPointF(buttons[0].width(),0)).x()-5)<.1
    assert content.property("modeId")=="workshop" and buttons[0].property("selected")
    for i,mode in enumerate(("workshop","archive")):
        click(buttons[i])
        assert content.property("modeId")==mode
        assert [b.property("selected") for b in buttons]==[i==j for j in range(2)]
        assert (content.findChild(QObject,"creationStationArchivePane") is not None)==(mode=="archive")
        assert content.findChild(QObject,"creationStationLoadoutPane") is None
    assert frame.findChild(QObject,"creationStationLibraryMode_loadout") is None
    click(find(content,"creationStationArchiveKind_loadouts"))
    assert find(content,"creationStationLoadoutPane")
    assert content.findChild(QObject,"creationStationArchivePane") is None
    assert not find(content,"creationStationLoadoutSave").property("enabled")
    for key, name in [("forms","creationStationFormArchivePane"),("looks","creationStationLookArchivePane"),("colors","creationStationArchivePane")]:
        click(find(content,"creationStationArchiveKind_"+key))
        assert find(content,name),key
        assert content.findChild(QObject,"creationStationLoadoutPane") is None
    buttons[0].forceActiveFocus()
    QTest.keyClick(window,Qt.Key_Return)
    assert content.property("modeId")=="workshop"
    assert not frame.selectLibraryMode("invalid")
    click(buttons[1])
    click(find(frame,"creationStationMode_textures"))
    assert frame.findChild(QObject,"creationStationLibrarySubModeRail") is None
    assert find(frame,"creationStationMagickModeContent").property("modeId")=="effects"
    click(find(frame,"creationStationMode_actions"))
    assert find(frame,"creationStationMachineModeContent").property("modeId")=="special"
    click(find(frame,"creationStationMode_palette"))
    assert doc(draft)==state and draft.property("selectedRole")=="blue"
    click(find(frame,"creationStationMode_surface"))
    assert frame.findChild(QObject,"creationStationLibrarySubModeRail") is None
    click(find(frame,"creationStationMode_saved"))
    assert find(frame,"creationStationLibraryModeContent").property("modeId")=="archive"
    click(find(window,"postApolloMusicCreationStationButton"))
    music=find(window,"musicCreationStationWidgetFrame")
    assert music.findChild(QObject,"creationStationLibrarySubModeRail") is None
    assert not music.selectLibraryMode("archive")
    frame.forceActiveFocus()
    QTest.keyClick(window,Qt.Key_Escape)
    assert not window.property("creationOpen") and window.property("musicOpen")
    click(find(window,"postApolloCreationStationButton"))
    assert find(frame,"creationStationLibraryModeContent").property("modeId")=="archive"
    assert doc(draft)==state
    window.close()
print("PASS: Library Workshop/Archive selection, four Archive types including live Loadout, one visible catalog, native pointer/keyboard, independent Machine/Magick/Palette, Music blank, close/Escape")
