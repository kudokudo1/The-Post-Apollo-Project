#!/usr/bin/env python3
"""Native existing Qt-local font inventory and session-only display preview."""
import os
import tempfile
from pathlib import Path

os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QCoreApplication,QObject,QPoint,QPointF,QUrl,Qt
from PySide6.QtGui import QFontDatabase,QFontInfo,QGuiApplication,QWheelEvent
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickItem,QQuickWindow
from PySide6.QtTest import QTest

ROOT=Path(__file__).resolve().parents[2]
app=QGuiApplication([])
with tempfile.TemporaryDirectory(prefix="creation-font-catalog-") as temp:
    stub=Path(temp)/"Quickshell";stub.mkdir()
    (stub/"qmldir").write_text("module Quickshell\nStub 1.0 Stub.qml\nLazyLoader 1.0 LazyLoader.qml\n")
    (stub/"Stub.qml").write_text("import QtQuick\nItem {}\n")
    (stub/"LazyLoader.qml").write_text("import QtQuick\nLoader { id: deferred; default property alias body: deferred.sourceComponent }\n")
    engine=QQmlApplicationEngine();engine.addImportPath(temp)
    engine.load(QUrl.fromLocalFile(str(ROOT/"tests/components/creation_station_mode_rail_native_harness.qml")))
    assert engine.rootObjects()
    window=engine.rootObjects()[0]
    assert isinstance(window,QQuickWindow)
    window.resize(1340,600)
    window.setProperty("workshopWidth",1120)
    window.setProperty("workshopHeight",330)
    QTest.qWait(100)
    default=QFontInfo(app.font()).family()
    actual=set(QFontDatabase.families())
    assert actual
    initial=app.font().toString()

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
    def click(item,x=None,y=None):
        point=item.mapToScene(QPointF(item.width()/2 if x is None else x,item.height()/2 if y is None else y))
        QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,QPoint(round(point.x()),round(point.y())))
        QTest.qWait(70)
    def variant(value):
        return value.toVariant() if hasattr(value,"toVariant") else value

    frame=find(window,"creationStationWidgetFrame")
    click(find(window,"postApolloCreationStationButton"))
    assert window.property("creationOpen")
    palette=find(frame,"creationStationPaletteDraft")
    draft_before=variant(palette.property("document"))
    assert frame.findChild(QObject,"creationStationFontCatalog") is None
    click(find(frame,"creationStationMode_textures"))
    assert frame.property("selectedMagickModeId")=="textures"
    assert frame.findChild(QObject,"creationStationFontCatalog") is None
    click(find(frame,"creationStationMagickMode_fonts"))
    catalog=find(frame,"creationStationFontCatalog")
    listing=find(catalog,"creationStationFontList")
    sample=find(catalog,"creationStationFontSample")
    effects_sample=find(catalog,"creationStationFontEffectsSample")
    effects_glow=find(catalog,"creationStationFontEffectsGlow")
    assert effects_glow.width()==effects_sample.width() and effects_glow.height()==effects_sample.height()
    assert sample.property("text")==effects_sample.property("text")
    assert sample.property("font").family()==effects_sample.property("font").family()
    assert effects_sample.mapToScene(QPointF(0,0)).y()>sample.mapToScene(QPointF(0,sample.height())).y()
    assert effects_sample.property("color")!=sample.property("color")
    resolved=find(catalog,"creationStationFontResolvedFamily")
    families=variant(catalog.property("familyRows"))
    assert families[0]=="" and set(families[1:])==actual
    assert len(families)==len(set(families))==len(actual)+1
    assert listing.property("count")==len(families)
    assert catalog.property("defaultFamily")==default,(catalog.property("defaultFamily"), default)
    assert catalog.property("previewFamily")==""
    assert resolved.property("text")=="Qt match // "+QFontInfo(sample.property("font")).family()
    content=find(frame,"creationStationMagickModeContent")
    rail=find(frame,"creationStationMagickSubModeRail")
    assert catalog.mapToScene(QPointF(0,catalog.height())).y() <= rail.mapToScene(QPointF(0,0)).y()-8+.1
    assert catalog.width()==content.width() and catalog.height()==content.height()
    assert find(catalog,"creationStationFontRow_0").property("selected")
    assert listing.property("contentHeight")>=listing.height()
    scrollbar=find(catalog,"creationStationFontScrollRail")
    assert scrollbar.property("flickable")==listing
    assert scrollbar.property("handleStyle")=="bar"
    assert scrollbar.property("accountForContentOrigin")
    divider=find(catalog,"creationStationFontDivider")
    divider_glow=find(divider,"creationStationFontDividerGlow")
    assert divider.width()==1 and divider.height()==catalog.height()-find(catalog,"creationStationFontControls").height()-5
    assert divider_glow.property("divider") and divider_glow.property("rotation")==90
    # User-reported regression: the actual ActionButton row consumes its
    # MouseArea wheel event. Native QWheelEvent over a mounted row must move
    # the same list, not just work while hovering the scrollbar.
    assert listing.property("contentHeight")>listing.height()+25, "fixture needs scrolling font rows"
    top_y=listing.property("contentY")
    viewport_top=listing.mapToScene(QPointF(0,0)).y()
    def wheel_on_visible_row(delta):
        for index in range(1,len(families)):
            row=visual_find(listing,"creationStationFontRow_"+str(index))
            if row is None:
                continue
            point=row.mapToScene(QPointF(row.width()/2,row.height()/2))
            if viewport_top+2 < point.y() < viewport_top+listing.height()-2:
                QTest.mouseMove(window,QPoint(round(point.x()),round(point.y())))
                event=QWheelEvent(point,point,QPoint(),QPoint(0,delta),
                                  Qt.NoButton,Qt.NoModifier,Qt.ScrollPhase.NoScrollPhase,False)
                QCoreApplication.sendEvent(window,event)
                QTest.qWait(120)
                return
        raise AssertionError("no visible font ActionButton row")
    wheel_on_visible_row(-120)
    assert listing.property("contentY")>top_y+1, "wheel over font entry must scroll"
    assert frame.property("selectedFontFamily")=="" and catalog.property("previewFamily")==""
    wheel_on_visible_row(120)
    assert abs(listing.property("contentY")-top_y)<2, "reverse row wheel must return"
    if listing.property("contentHeight")>listing.height()+25:
        # Exercise the actual shared scrollbar track, not programmatic scrolling.
        initial_y=listing.property("contentY")
        point=scrollbar.mapToScene(QPointF(scrollbar.width()/2,scrollbar.height()-2))
        QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,QPoint(round(point.x()),round(point.y())))
        QTest.qWait(120)
        assert listing.property("contentY")>initial_y
        point=scrollbar.mapToScene(QPointF(scrollbar.width()/2,2))
        QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,QPoint(round(point.x()),round(point.y())))
        QTest.qWait(120)
        assert abs(listing.property("contentY")-initial_y)<2
    assert not catalog.selectFamily("Uninstalled invalid test family")
    assert frame.property("selectedFontFamily")=="" and not catalog.selectFamily(123)

    # Real pointer gesture selects the first actual installed family and
    # changes the native Text query without changing the app font.
    first=find(catalog,"creationStationFontRow_1")
    assert first.property("modelData")==families[1]
    click(first)
    assert frame.property("selectedFontFamily")==families[1]
    assert sample.property("font").family()==families[1]
    assert effects_sample.property("font").family()==families[1]
    assert first.property("selected")
    assert resolved.property("text")=="Qt match // "+QFontInfo(sample.property("font")).family()
    selected_y=listing.property("contentY")
    wheel_on_visible_row(-120)
    assert listing.property("contentY")>selected_y+1
    assert frame.property("selectedFontFamily")==families[1]
    assert sample.property("font").family()==effects_sample.property("font").family()==families[1]
    wheel_on_visible_row(120)
    assert abs(listing.property("contentY")-selected_y)<2
    assert app.font().toString()==initial
    assert variant(palette.property("document"))==draft_before
    # Native text actually rendered in the selected family.
    image=window.grabWindow()
    assert not image.isNull()
    top_left=sample.mapToScene(QPointF(0,0))
    x0,y0=round(top_left.x()),round(top_left.y())
    assert sample.width()>20 and sample.height()>10
    plain_colors={image.pixelColor(x,y).name() for x in range(x0,x0+round(sample.width()))
                 for y in range(y0,y0+round(sample.height()))}
    assert len(plain_colors)>5
    effects_top=effects_sample.mapToScene(QPointF(0,0))
    ex,ey=round(effects_top.x()),round(effects_top.y())
    effect_colors={image.pixelColor(x,y).name() for x in range(ex,ex+round(effects_sample.width()))
                  for y in range(ey,ey+round(effects_sample.height()))}
    assert len(effect_colors)>5 and effect_colors!=plain_colors
    assert any(image.pixelColor(x,y).green()>image.pixelColor(x,y).red()+20
               for x in range(ex,ex+round(effects_sample.width()))
               for y in range(ey,ey+round(effects_sample.height())))

    # Actual controls affect both native font specimens, except glow which
    # belongs only to the existing spectral effect, with truthful Qt match.
    settings=find(frame,"creationStationFontDraft")
    tools=find(catalog,"creationStationFontControls")
    assert settings.property("size")==14 and settings.property("glow")==100
    def crop(item):
        point=item.mapToScene(QPointF(0,0))
        return window.grabWindow().copy(round(point.x()),round(point.y()),int(item.width()),int(item.height()))
    original_plain=crop(sample)
    original_effect=crop(effects_sample)
    size_slider=find(tools,"creationStationFontControl_size")
    click(size_slider,size_slider.width()*.62)
    selected_size=settings.property("size")
    assert selected_size>14
    assert sample.property("font").pixelSize()==effects_sample.property("font").pixelSize()==selected_size
    assert crop(sample)!=original_plain
    assert crop(effects_sample)!=original_effect
    color=find(tools,"creationStationFontColor_magenta")
    click(color)
    assert settings.property("colorRole")=="magenta"
    assert color.property("selected")
    assert sample.property("color")==effects_sample.property("color")==settings.property("chosenColor")
    bold=find(tools,"creationStationFontControl_bold")
    italic=find(tools,"creationStationFontControl_italic")
    click(bold)
    italic.forceActiveFocus()
    QTest.keyClick(window,Qt.Key_Return);QTest.qWait(70)
    assert settings.property("bold") and settings.property("italic")
    assert sample.property("font").bold() and sample.property("font").italic()
    assert effects_sample.property("font").bold() and effects_sample.property("font").italic()
    info=QFontInfo(sample.property("font"))
    assert ("Bold" if info.bold() else "Regular") in resolved.property("text")
    assert ("Italic" if info.italic() else "Upright") in resolved.property("text")
    assert ("(fallback)" in resolved.property("text"))==(not info.bold() or not info.italic())
    glow_slider=find(tools,"creationStationFontControl_glow")
    glow_plain=crop(sample)
    glow_effect=crop(effects_sample)
    click(glow_slider,1)
    assert settings.property("glow")==0 and effects_glow.property("strength")==0
    assert crop(sample)==glow_plain, "glow must not change plain foreground"
    assert crop(effects_sample)!=glow_effect, "native spectral pixels must change"
    assert not settings.setNumber("size",49) and not settings.setNumber("glow",-1)
    assert not settings.setColor("invalid") and not settings.toggleStyle("unknown")
    window.setProperty("workshopWidth",300);QTest.qWait(100)
    assert tools.property("contentWidth")>tools.width()
    italic.forceActiveFocus();QTest.qWait(70)
    assert tools.property("contentX")>0
    window.setProperty("workshopWidth",1120);QTest.qWait(100)

    # Selection retained when the font pane unloads and remounts.
    click(find(frame,"creationStationMagickMode_effects"))
    assert frame.findChild(QObject,"creationStationFontCatalog") is None
    assert find(frame,"creationStationEffectSection_animation")
    click(find(frame,"creationStationMagickMode_fonts"))
    catalog=find(frame,"creationStationFontCatalog")
    sample=find(catalog,"creationStationFontSample")
    assert catalog.property("previewFamily")==families[1]
    assert sample.property("font").family()==families[1]
    assert sample.property("font").pixelSize()==selected_size
    assert sample.property("font").bold() and sample.property("font").italic()
    assert find(catalog,"creationStationFontEffectsGlow").property("strength")==0
    assert sample.property("color")==settings.property("chosenColor")
    assert find(catalog,"creationStationFontEffectsSample").property("font").family()==families[1]
    # Existing focused keyboard activation restores the system default.
    row=find(catalog,"creationStationFontRow_0")
    row.forceActiveFocus()
    QTest.keyClick(window,Qt.Key_Return);QTest.qWait(70)
    assert frame.property("selectedFontFamily")==""
    assert catalog.property("previewFamily")==""
    assert QFontInfo(sample.property("font")).family()==default
    assert QFontInfo(find(catalog,"creationStationFontEffectsSample").property("font")).family()==default
    for mode in ("icons","textures"):
        click(find(frame,"creationStationMagickMode_"+mode))
        assert frame.findChild(QObject,"creationStationFontCatalog") is None
    click(find(frame,"creationStationMagickMode_fonts"))
    click(find(window,"postApolloMusicCreationStationButton"))
    music=find(window,"musicCreationStationWidgetFrame")
    assert music.findChild(QObject,"creationStationFontCatalog") is None
    assert music.findChild(QObject,"creationStationFontDraft") is None
    assert window.property("creationOpen") and window.property("musicOpen")
    frame.forceActiveFocus()
    QTest.keyClick(window,Qt.Key_Escape);QTest.qWait(70)
    assert not window.property("creationOpen") and window.property("musicOpen")
    assert frame.findChild(QObject,"creationStationFontCatalog") is None
    assert app.font().toString()==initial
    window.close()
print("PASS: native Qt family inventory + actual default, row wheel and scrollbar, pointer/keyboard selection, real font sample size/color/bold/italic/glow and rendered pixels, independent modes/session selection and unchanged application font")
