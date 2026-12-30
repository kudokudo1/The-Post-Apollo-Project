#!/usr/bin/env python3
"""Native existing Qt-local font inventory and session-only display preview."""
import os
import json
import subprocess
import sys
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
    assert scrollbar.property("handleStyle")=="star"
    section=find(catalog,"creationStationFontCatalogSection")
    def check_catalog_layout(tag):
        right=listing.mapToScene(QPointF(listing.width(),0)).x()
        left=scrollbar.mapToScene(QPointF(0,0)).x()
        top=listing.mapToScene(QPointF(0,0)).y()
        rail_top=scrollbar.mapToScene(QPointF(0,0)).y()
        edge=section.mapToScene(QPointF(section.width(),0)).x()
        preview_left=find(catalog,"creationStationFontPreview").mapToScene(QPointF(0,0)).x()
        assert listing.width()>20 and left-right>=2.5 and abs(top-rail_top)<.5
        assert abs(scrollbar.height()-listing.height())<.5
        assert left+scrollbar.width()<=edge+.5 and preview_left-edge>=11.5
        row=visual_find(listing,"creationStationFontRow_0") or visual_find(listing,"creationStationFontRow_1")
        assert row is not None and row.property("textOnly") and not row.property("bordered")
        assert row.height()==24 and row.property("labelFontSize")==10 and listing.property("spacing")==2
        print("FONT_CATALOG_LAYOUT",tag,section.width(),listing.width(),left-right,scrollbar.height(),preview_left-edge)
    check_catalog_layout("wide")
    assert scrollbar.property("accountForContentOrigin")
    divider=find(catalog,"creationStationFontDivider")
    divider_glow=find(divider,"creationStationFontDividerGlow")
    assert divider.width()==1 and divider.height()==catalog.height()-find(catalog,"creationStationFontControls").height()-5
    assert divider_glow.property("divider") and divider_glow.property("rotation")==90
    # User-reported regression: the actual ModeButton row consumes its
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
        raise AssertionError("no visible font ModeButton row")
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
    bold.forceActiveFocus();QTest.qWait(50);click(bold)
    italic.forceActiveFocus()
    QTest.keyClick(window,Qt.Key_Return);QTest.qWait(70)
    assert settings.property("bold") and settings.property("italic")
    assert sample.property("font").bold() and sample.property("font").italic()
    assert effects_sample.property("font").bold() and effects_sample.property("font").italic()
    info=QFontInfo(sample.property("font"))
    assert ("Bold" if info.bold() else "Regular") in resolved.property("text")
    assert ("Italic" if info.italic() else "Upright") in resolved.property("text")
    assert ("(fallback)" in resolved.property("text"))==(not info.bold() or not info.italic())
    # Separate halo color affects only the real spectral/solid stroke;
    # font foreground, family, size, weight and intensity are unchanged.
    assert settings.property("glowColorRole")=="default" and not effects_glow.property("solidColorEnabled")
    text_ink=sample.property("color")
    font_query=sample.property("font").toString()
    plain_before=crop(sample)
    QTest.qWait(200)
    spectral=crop(effects_sample)
    red=find(tools,"creationStationFontGlowColor_red")
    red.forceActiveFocus();QTest.qWait(50);click(red)
    assert settings.property("glowColorRole")=="red" and red.property("selected")
    assert effects_glow.property("solidColorEnabled") and effects_glow.property("solidColor")==settings.property("chosenGlowColor")
    red_ink=crop(effects_sample)
    assert red_ink!=spectral and crop(sample)==plain_before
    assert sample.property("color")==effects_sample.property("color")==text_ink
    assert sample.property("font").toString()==font_query and effects_sample.property("font").toString()==font_query
    green=find(tools,"creationStationFontGlowColor_green")
    green.forceActiveFocus();QTest.qWait(50)
    QTest.keyClick(window,Qt.Key_Return);QTest.qWait(70)
    assert settings.property("glowColorRole")=="green" and green.property("selected")
    green_ink=crop(effects_sample)
    assert green_ink!=red_ink and crop(sample)==plain_before
    assert sum(green_ink.pixelColor(x,y).green()>red_ink.pixelColor(x,y).green()+8
               for x in range(green_ink.width()) for y in range(green_ink.height()))>5
    assert settings.property("glow")==100 and effects_glow.property("strength")==1
    assert sample.property("color")==effects_sample.property("color")==text_ink
    assert not settings.setGlowColor("invalid")
    prism=find(tools,"creationStationFontGlowColor_default")
    prism.forceActiveFocus();QTest.qWait(50);click(prism)
    assert not effects_glow.property("solidColorEnabled")
    QTest.qWait(200)
    assert crop(effects_sample)!=green_ink and crop(sample)==plain_before
    assert effects_glow.property("palette") is not None
    # Select a non-default color again to exercise retention across views.
    green.forceActiveFocus();QTest.qWait(50);click(green)
    glow_slider=find(tools,"creationStationFontControl_glow")
    glow_plain=crop(sample)
    glow_effect=crop(effects_sample)
    glow_slider.forceActiveFocus();QTest.qWait(50)
    click(glow_slider,1)
    assert settings.property("glow")==0 and effects_glow.property("strength")==0
    assert crop(sample)==glow_plain, "glow must not change plain foreground"
    assert crop(effects_sample)!=glow_effect, "native spectral pixels must change"
    assert not settings.setNumber("size",49) and not settings.setNumber("glow",-1)
    assert not settings.setColor("invalid") and not settings.toggleStyle("unknown")
    window.setProperty("workshopWidth",300);QTest.qWait(100)
    check_catalog_layout("compact")
    # The selected font stays chosen and the visible list still scrolls at narrow width.
    prior_y=listing.property("contentY")
    wheel_on_visible_row(-120)
    assert listing.property("contentY")>prior_y and catalog.property("previewFamily")==families[1]
    wheel_on_visible_row(120)
    assert tools.property("contentWidth")>tools.width()
    first_color=find(tools,"creationStationFontColor_default")
    first_color.forceActiveFocus();QTest.qWait(70)
    old_x=tools.property("contentX")
    p=first_color.mapToScene(QPointF(first_color.width()/2,first_color.height()/2))
    QTest.mouseMove(window,QPoint(round(p.x()),round(p.y())))
    event=QWheelEvent(p,p,QPoint(),QPoint(0,-120),Qt.NoButton,Qt.NoModifier,Qt.ScrollPhase.NoScrollPhase,False)
    QCoreApplication.sendEvent(window,event);QTest.qWait(120)
    assert tools.property("contentX")>old_x, "wheel over actual color control scrolls shared rail"
    assert settings.property("colorRole")=="magenta" and settings.property("glowColorRole")=="green"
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
    assert find(catalog,"creationStationFontEffectsGlow").property("solidColorEnabled")
    assert find(catalog,"creationStationFontEffectsGlow").property("solidColor")==settings.property("chosenGlowColor")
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
    # The exact shared Palette owner supplies every visible color, not
    # a duplicate hard-coded list. A same-ID RGB edit updates both previews.
    effects_sample=find(catalog,"creationStationFontEffectsSample")
    effects_glow=find(catalog,"creationStationFontEffectsGlow")
    tools=find(catalog,"creationStationFontControls")
    def choices():
        return [item["id"] for item in variant(settings.property("colorChoices"))]
    assert choices()==["default"]+variant(palette.property("swatchNames"))
    assert palette.selectRole("magenta")
    old_color=sample.property("color")
    assert palette.editHsv(.18,.99,.82);QTest.qWait(100)
    assert settings.property("colorRole")=="magenta"
    assert sample.property("color").name().upper()==palette.colorFor("magenta")
    assert sample.property("color")!=old_color and effects_sample.property("color")==sample.property("color")
    assert palette.resetSelectedSwatch();QTest.qWait(70)
    # Custom swatch joins both picker models and is editable live.
    assert palette.selectRole("blue")
    custom=palette.addSwatch();QTest.qWait(100)
    assert custom in choices()
    def choose_swatch(prefix,which):
        button=find(tools,prefix+which)
        button.forceActiveFocus();QTest.qWait(50);click(button)
    choose_swatch("creationStationFontColor_",custom)
    choose_swatch("creationStationFontGlowColor_",custom)
    slider=find(tools,"creationStationFontControl_glow");slider.forceActiveFocus();QTest.qWait(50)
    click(slider,slider.width()*.6)
    assert effects_glow.property("strength")>0
    before_plain=crop(sample);before_effect=crop(effects_sample)
    assert palette.editHsv(.83,.9,.95);QTest.qWait(200)
    assert settings.property("colorRole")==settings.property("glowColorRole")==custom
    assert sample.property("color").name().upper()==palette.colorFor(custom)
    assert effects_sample.property("color")==sample.property("color")==effects_glow.property("solidColor")
    assert crop(sample)!=before_plain and crop(effects_sample)!=before_effect
    assert palette.removeSelectedSwatch();QTest.qWait(100)
    assert custom not in choices()
    assert settings.property("colorRole")==settings.property("glowColorRole")=="default"
    assert not effects_glow.property("solidColorEnabled")
    # Source-only catalog palettes expose only the actual source swatches.
    snapshot=subprocess.check_output([sys.executable,"-B",str(ROOT/"scripts/hologram/creation_catalog_read.py")],text=True)
    window.setProperty("paletteCatalogJson",snapshot);QTest.qWait(100)
    assert palette.selectCatalogEntry("bundled:dracula-oss");QTest.qWait(100)
    assert choices()==["default"]+variant(palette.property("swatchNames"))
    assert "magenta" not in choices() and "source-0" in choices()
    choose_swatch("creationStationFontColor_","source-0")
    choose_swatch("creationStationFontGlowColor_","source-0")
    assert sample.property("color").name().upper()==palette.colorFor("source-0")
    other=next(item["key"] for item in variant(palette.property("catalogEntries"))
               if item["kind"]=="bundled" and item["id"]!="dracula-oss")
    assert palette.selectCatalogEntry(other);QTest.qWait(100)
    assert "source-0" in choices()
    assert settings.property("colorRole")==settings.property("glowColorRole")=="default", "same numeric source ID is not a shared identity"
    picture={"kind":"hologram-picture-color-source-v1",
             "generator":{"id":"local-rgb-histogram","version":1,"decoder":"Pillow","decoderVersion":"13.0.0"},
             "source":{"imageSha256":"a"*64,"format":"PNG","width":10,"height":10,
                       "sampleWidth":10,"sampleHeight":10,"visibleSamples":100},
             "previewSha256":"b"*64,"swatches":[{"id":"s01","color":"#123456"},{"id":"s02","color":"#654321"}]}
    assert window.importArchivePicture(json.dumps(picture));QTest.qWait(100)
    assert choices()==["default","picture-s01","picture-s02"]
    choose_swatch("creationStationFontColor_","picture-s01")
    choose_swatch("creationStationFontGlowColor_","picture-s02")
    assert sample.property("color").name().upper()=="#123456"
    assert effects_glow.property("solidColor").name().upper()=="#654321"
    assert palette.selectRole("picture-s02") and palette.editHsv(.1,.8,.65);QTest.qWait(100)
    assert effects_glow.property("solidColor").name().upper()==palette.colorFor("picture-s02")
    assert sample.property("color").name().upper()=="#123456"
    assert sample.property("font").pixelSize()==selected_size
    assert sample.property("font").bold() and sample.property("font").italic()
    # Synthetic open font, no system install. Generate a distinctive square
    # glyph family locally rather than copying a font out of a private library.
    from fontTools.fontBuilder import FontBuilder
    from fontTools.pens.ttGlyphPen import TTGlyphPen
    family="Post Apollo Synthetic Font Witness"
    fb=FontBuilder(1000,isTTF=True)
    fb.setupGlyphOrder([".notdef","block","space"])
    fb.setupCharacterMap({ord(ch):"block" for ch in "AaBbCcDd0123456789/Quickfox"}|{32:"space"})
    blank=TTGlyphPen(None).glyph();pen=TTGlyphPen(None)
    pen.moveTo((100,0));pen.lineTo((700,0));pen.lineTo((700,730));pen.lineTo((100,730));pen.closePath()
    fb.setupGlyf({".notdef":blank,"block":pen.glyph(),"space":blank})
    fb.setupHorizontalMetrics({g:(800,0) for g in [".notdef","block","space"]})
    fb.setupHorizontalHeader(ascent=900,descent=-200)
    fb.setupNameTable({"familyName":family,"styleName":"Regular","uniqueFontIdentifier":family,
                       "fullName":family,"psName":"PostApolloSyntheticFontWitness"})
    fb.setupOS2(sTypoAscender=900,sTypoDescender=-200,usWinAscent=900,usWinDescent=200)
    fb.setupPost();path=Path(temp)/"selected.ttf";fb.save(path)
    sys.path.insert(0,str(ROOT/"scripts/hologram"))
    from creation_font_picker import inspect,read_font
    receipt=inspect(read_font(str(path)));assert family in receipt["aliases"]
    invalid=Path(temp)/"invalid.ttf";invalid.write_bytes(b"bad")
    symlink=Path(temp)/"alias.ttf";symlink.symlink_to(path)
    for candidate in (invalid,symlink):
        try:inspect(read_font(str(candidate)))
        except (OSError,ValueError):pass
        else:raise AssertionError("invalid selection accepted")
    panel=find(catalog,"creationStationFontImportPanel")
    original_family=frame.property("selectedFontFamily")
    assert panel.width()>0 and panel.x()>find(catalog,"creationStationFontPreview").x()
    # Use the captured helper bytes at the actual narrow picker-result
    # boundary. Production GTK transport has its own process reader.
    assert settings.acceptFontReceipt(json.dumps(receipt)),settings.property("importedStatus")
    assert not settings.property("importedActive") and family not in QFontDatabase.families()
    assert not settings.acceptFontReceipt('{"version":1}')
    before=crop(sample)
    click(find(panel,"creationStationFontImportPreview"));QTest.qWait(750)
    assert settings.property("importedActive"),settings.property("importedStatus")
    assert settings.property("importedFamily")==family
    assert QFontInfo(sample.property("font")).family()==family
    assert effects_sample.property("font").family()==family and crop(sample)!=before
    assert sample.property("color").name().upper()=="#123456"
    assert effects_glow.property("solidColor").name().upper()==palette.colorFor("picture-s02")
    assert frame.property("selectedFontFamily")==original_family
    assert family not in variant(catalog.property("familyRows"))
    # Cancel and refusal never activate a second font or alter default.
    panel.setProperty("picking",True);panel.settle(1,"");QTest.qWait(60)
    assert settings.property("importedStatus")=="SELECTION CANCELLED"
    assert settings.property("importedActive") and app.font().toString()==initial
    collision=dict(receipt);collision["sha256"]="0"*64
    assert not settings.acceptFontReceipt(json.dumps(collision))
    assert settings.property("importedActive")
    assert catalog.selectFamily("")
    assert not settings.property("importedActive") and sample.property("font").family()!=family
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
print("PASS: native Qt family inventory + actual default, row wheel and scrollbar, pointer/keyboard selection, real font sample size/color/bold/italic/glow and independent halo-color rendered pixels, live canonical/custom/bundled/picture palette identities and fallback, independent modes/session selection, synthetic imported Qt font pixels, invalid/symlink/collision refusal, cancellation and unchanged application font")
