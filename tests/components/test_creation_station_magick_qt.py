#!/usr/bin/env python3
"""Native Magick subrail using the exact existing shared ModeButton family."""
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
with tempfile.TemporaryDirectory(prefix="creation-magick-") as temp:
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
    assert window.property("creationOpen")
    palette=find(frame,"creationStationPalettePane")
    draft=find(frame,"creationStationPaletteDraft")
    assert frame.property("selectedModeId")=="palette"
    assert frame.findChild(QObject,"creationStationMagickSubModeRail") is None
    click(find(palette,"creationStationSwatch_blue"))
    state=doc(draft)
    magick=find(frame,"creationStationMode_textures")
    assert magick.property("labelText")=="Magick"
    click(magick)
    assert frame.property("selectedModeId")=="textures"
    assert frame.findChild(QObject,"creationStationPalettePane") is None
    rail=find(frame,"creationStationMagickSubModeRail")
    texture=find(frame,"creationStationMagickMode_textures")
    effects=find(frame,"creationStationMagickMode_effects")
    fonts=find(frame,"creationStationMagickMode_fonts")
    icons=find(frame,"creationStationMagickMode_icons")
    assert texture.property("labelText")=="Textures" and effects.property("labelText")=="FX" and fonts.property("labelText")=="Fonts" and icons.property("labelText")=="Icons"
    for button in (texture,effects,fonts,icons):
        assert button.height()==28 and button.property("labelFontSize")==10
        assert button.property("textOnly") and not button.property("bordered")
    for left,right in ((texture,effects),(effects,fonts),(fonts,icons)):
        assert abs(left.mapToScene(QPointF(left.width(),0)).x()
                   -right.mapToScene(QPointF(0,0)).x()+5)<.1
    main=find(frame,"creationStationMainModeRail")
    assert rail.mapToScene(QPointF(0,0)).y()>main.mapToScene(QPointF(0,main.height())).y()
    content=find(frame,"creationStationMagickModeContent")
    assert content.mapToScene(QPointF(0,0)).y()>=main.mapToScene(QPointF(0,main.height())).y()+8
    assert abs(rail.mapToScene(QPointF(0,0)).y()-content.mapToScene(QPointF(0,content.height())).y()-8)<.1
    body=find(frame,"creationStationMagickBody")
    assert abs(rail.mapToScene(QPointF(0,rail.height())).y()-body.mapToScene(QPointF(0,body.height())).y())<.1
    assert content.findChild(QObject,"creationStationMagickEffectsSections") is None and content.property("modeId")=="textures"
    assert texture.property("selected") and not effects.property("selected")
    click(effects)
    assert content.property("modeId")=="effects" and effects.property("selected") and not texture.property("selected")
    sections=find(content,"creationStationMagickEffectsSections")
    animation=find(sections,"creationStationEffectSection_animation")
    sound=find(sections,"creationStationEffectSection_sound")
    assert animation.mapToScene(QPointF(animation.width(),0)).x()<sound.mapToScene(QPointF(0,0)).x()
    assert find(animation,"creationStationEffectHeading_animation").property("text")=="Animation"
    assert find(sound,"creationStationEffectHeading_sound").property("text")=="Sound Effects"
    assert find(animation,"creationStationEffectContent_animation").childItems()==[]
    assert find(sound,"creationStationEffectContent_sound").childItems()==[]
    click(fonts)
    assert fonts.property("selected") and not texture.property("selected") and not effects.property("selected")
    assert content.property("modeId")=="fonts"
    assert content.findChild(QObject,"creationStationMagickEffectsSections") is None
    click(icons)
    assert icons.property("selected") and not fonts.property("selected")
    assert content.property("modeId")=="icons"
    assert content.findChild(QObject,"creationStationMagickEffectsSections") is None
    click(find(frame,"creationStationMode_surface"))
    click(find(frame,"creationStationMode_textures"))
    assert find(frame,"creationStationMagickModeContent").property("modeId")=="icons"
    content=find(frame,"creationStationMagickModeContent")
    texture=find(frame,"creationStationMagickMode_textures")
    effects=find(frame,"creationStationMagickMode_effects")
    texture.forceActiveFocus()
    QTest.keyClick(window,Qt.Key_Return)
    assert frame.property("selectedMagickModeId")=="textures"
    assert content.findChild(QObject,"creationStationMagickEffectsSections") is None
    assert not frame.selectMagickMode("invalid")
    click(effects)
    click(find(frame,"creationStationMode_palette"))
    assert doc(draft)==state and draft.property("selectedRole")=="blue"
    assert frame.findChild(QObject,"creationStationMagickSubModeRail") is None
    assert not frame.selectMagickMode("textures")
    for mode in ("surface","actions","saved"):
        click(find(frame,"creationStationMode_"+mode))
        assert frame.findChild(QObject,"creationStationMagickSubModeRail") is None
        assert frame.findChild(QObject,"creationStationPalettePane") is None
    click(find(frame,"creationStationMode_textures"))
    assert find(frame,"creationStationMagickModeContent").property("modeId")=="effects"
    assert doc(draft)==state
    click(find(window,"postApolloMusicCreationStationButton"))
    music=find(window,"musicCreationStationWidgetFrame")
    assert music.findChild(QObject,"creationStationMagickSubModeRail") is None
    assert music.findChild(QObject,"creationStationPalettePane") is None
    assert not music.selectMagickMode("effects")
    assert window.property("creationOpen")
    frame.forceActiveFocus()
    QTest.keyClick(window,Qt.Key_Escape)
    assert not window.property("creationOpen") and window.property("musicOpen")
    click(find(window,"postApolloCreationStationButton"))
    assert find(frame,"creationStationMagickModeContent").property("modeId")=="effects"
    assert doc(draft)==state
    window.close()
print("PASS: native compact Magick Textures/FX/Fonts/Icons switching, independent Animation and Sound Effects empty slots, independent selection, Palette draft and other views preserved, Music blank, close/Escape")
