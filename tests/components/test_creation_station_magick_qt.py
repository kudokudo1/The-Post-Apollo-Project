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
    def click(item,x=None,y=None):
        p=item.mapToScene(QPointF(item.width()/2 if x is None else x,item.height()/2 if y is None else y))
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
    # Actual main-rail icon and caption share the vertical optical centre;
    # default top alignment used to put the smaller caption against the
    # wand's upper edge. Assert actual mounted positions, not only props.
    def verify_main_alignment():
        label=find(magick,"modeButtonRenderedLabel");wand=find(magick,"magickArtwork")
        cy=lambda item:item.mapToItem(magick,QPointF(item.width()/2,item.height()/2)).y()
        assert abs(cy(label)-cy(wand))<=1 and abs(cy(wand)-magick.height()/2)<=1,(cy(label),cy(wand),magick.height())
        l=wand.mapToItem(magick,QPointF(0,0)).x();r=label.mapToItem(magick,QPointF(label.width(),0)).x()
        assert abs((l+r)/2-magick.width()/2)<=1.5,(l,r,magick.width())
    verify_main_alignment()
    title=find(frame,"creationStationHeading");halo=find(frame,"creationStationHeadingGlow")
    border=find(frame,"projectorFamilyInnerGlow")
    assert title.property("text")=="CREATION STATION //" and title.property("color")==frame.property("borderColor")
    assert halo.property("strength")==border.property("strength") and halo.property("palette").toVariant()==border.property("palette").toVariant()
    # Actual spectral light from the shared title renderer is non-monochrome,
    # not a white caption-only repaint or a replacement perimeter.
    QTest.qWait(180)
    result=halo.grabToImage();QTest.qWait(150);image=result.image()
    assert not image.isNull()
    spectral=[image.pixelColor(x,y) for y in range(image.height()) for x in range(image.width())]
    assert sum(c.alpha()>12 and max(c.red(),c.green(),c.blue())-min(c.red(),c.green(),c.blue())>20 for c in spectral)>20
    assert sum(c.alpha()>8 for c in spectral)<len(spectral)*.55
    if os.environ.get("CREATION_OPTICAL_PREVIEW"):
        origin=frame.mapToScene(QPointF(0,0))
        window.grabWindow().copy(max(0,round(origin.x())-8),max(0,round(origin.y())-8),round(frame.width())+16,96).save(os.environ["CREATION_OPTICAL_PREVIEW"])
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
    texture_sections=find(content,"creationStationMagickTextureSections")
    texture_rail=find(texture_sections,"creationStationTextureModeRail")
    texture_ids=("build","generate","info")
    texture_labels=("Build","Generate","Info")
    texture_controls=[find(texture_sections,"creationStationTextureMode_"+mode) for mode in texture_ids]
    assert texture_rail.mapToScene(QPointF(0,0)).y()==content.mapToScene(QPointF(0,0)).y()
    for control,label in zip(texture_controls,texture_labels):
        assert control.property("labelText")==label
        assert control.height()==28 and control.property("labelFontSize")==10
        assert control.property("textOnly") and not control.property("bordered")
    assert texture_sections.findChild(QObject,"creationStationTextureMode_import") is None
    assert texture_sections.findChild(QObject,"creationStationTextureMode_draw") is None
    import_panel=find(texture_sections,"creationStationTextureImportPanel")
    assert import_panel.property("visible")
    def verify_texture(mode):
        assert frame.property("selectedTextureModeId")==mode
        for other,control in zip(texture_ids,texture_controls):
            assert control.property("selected")==(other==mode)
            assert (texture_sections.findChild(QObject,"creationStationTextureContent_"+other) is not None)==(other==mode)
        editor=find(texture_sections,"creationStationTextureContent_"+mode)
        assert editor.property("modeId")==mode and editor.childItems()==[]
        assert import_panel.property("visible") and import_panel.mapToScene(QPointF(0,0)).x()>=editor.mapToScene(QPointF(editor.width(),0)).x()+7.9
        assert editor.mapToScene(QPointF(0,0)).y()>=texture_rail.mapToScene(QPointF(0,texture_rail.height())).y()+8
        assert editor.mapToScene(QPointF(0,editor.height())).y()<=rail.mapToScene(QPointF(0,0)).y()-8+.1
        assert doc(draft)==state
    verify_texture("build")
    window.resize(1340,600);window.setProperty("workshopHeight",450);QTest.qWait(100)
    build=find(texture_sections,"creationStationTextureBuild")
    material=find(frame,"creationStationTextureDraft")
    specimen=find(build,"creationStationTextureSpecimen")
    grain=find(build,"creationStationTextureGrain")
    def material_values():
        return tuple(material.property(key) for key in ("density","strength","mottle"))
    def specimen_pixels():
        origin=specimen.mapToScene(QPointF(4,4))
        return window.grabWindow().copy(round(origin.x()),round(origin.y()),int(specimen.width())-8,int(specimen.height())-8)
    assert material_values()==(75,110,40)
    before=specimen_pixels()
    for name,fraction in (("density",.85),("strength",.92),("mottle",.80)):
        slider=find(build,"creationStationTextureSlider_"+name)
        click(slider,slider.width()*fraction,slider.height()/2)
    changed=material_values()
    assert all(a>b for a,b in zip(changed,(75,110,40))),changed
    assert abs(grain.property("density")-changed[0]/1000)<.0001
    assert abs(grain.property("strength")-changed[1]/1000)<.0001
    assert abs(grain.property("mottleStrength")-changed[2]/1000)<.0001
    assert specimen_pixels()!=before,"actual grain preview did not change"
    assert not material.setParameter("strength",1001) and not material.setParameter("unknown",1)
    assert material_values()==changed
    click(texture_controls[1]);verify_texture("generate")
    assert texture_sections.findChild(QObject,"creationStationTextureBuild") is None
    click(texture_controls[0])
    assert material_values()==changed
    click(find(texture_sections,"creationStationTextureReset"))
    assert material_values()==(75,110,40)
    specimen=find(texture_sections,"creationStationTextureSpecimen")
    assert specimen_pixels()==before,"reset did not restore exact visual grain"
    window.resize(1340,380);window.setProperty("workshopHeight",240);QTest.qWait(100)
    for mode,control in zip(texture_ids[1:],texture_controls[1:]):
        click(control);verify_texture(mode)
    assert not frame.selectTextureMode("invalid")
    window.setProperty("workshopWidth",220);QTest.qWait(100)
    verify_main_alignment()
    assert texture_rail.property("contentWidth")>texture_rail.width()
    texture_controls[0].forceActiveFocus();QTest.qWait(50)
    texture_controls[-1].forceActiveFocus();QTest.qWait(50)
    assert texture_rail.property("contentX")>0
    QTest.keyClick(window,Qt.Key_Space);QTest.qWait(70)
    verify_texture("info")
    window.setProperty("workshopWidth",860);QTest.qWait(100)
    click(effects)
    assert content.property("modeId")=="effects" and effects.property("selected") and not texture.property("selected")
    assert content.findChild(QObject,"creationStationMagickTextureSections") is None
    assert not frame.selectTextureMode("build")
    sections=find(content,"creationStationMagickEffectsSections")
    fx_rail=find(sections,"creationStationEffectModeRail")
    fx_ids=("animation","sound","glow","glitter")
    fx_labels=("Animation","Sound","Glow","Glitter")
    controls=[find(sections,"creationStationEffectMode_"+mode) for mode in fx_ids]
    assert frame.property("selectedEffectModeId")=="animation"
    assert fx_rail.mapToScene(QPointF(0,0)).y()==content.mapToScene(QPointF(0,0)).y()
    assert fx_rail.mapToScene(QPointF(0,fx_rail.height())).y()<rail.mapToScene(QPointF(0,0)).y()
    for control,label in zip(controls,fx_labels):
        assert control.property("labelText")==label
        assert control.height()==28 and control.property("labelFontSize")==10
        assert control.property("textOnly") and not control.property("bordered")
    for left,right in zip(controls,controls[1:]):
        assert abs(left.mapToScene(QPointF(left.width(),0)).x()
                   -right.mapToScene(QPointF(0,0)).x()+5)<.1

    def verify_fx(mode):
        assert frame.property("selectedEffectModeId")==mode
        for other,control in zip(fx_ids,controls):
            assert control.property("selected")==(other==mode)
            assert (sections.findChild(QObject,"creationStationEffectContent_"+other) is not None)==(other==mode)
        editor=find(sections,"creationStationEffectContent_"+mode)
        assert editor.property("modeId")==mode
        assert find(editor,"creationStationFxCatalog") and find(editor,"creationStationFxPreview") and find(editor,"creationStationFxImport")
        assert find(editor,"creationStationFxCatalogList").property("count")=={"animation":16,"sound":4,"glow":6,"glitter":3}[mode]
        assert not sections.property("importAvailable")
        assert editor.property("eventId")==frame.property("selectedEffectEventId")
        assert editor.mapToScene(QPointF(0,0)).y()>=fx_rail.mapToScene(QPointF(0,fx_rail.height())).y()+8
        assert editor.mapToScene(QPointF(0,editor.height())).y()<=rail.mapToScene(QPointF(0,0)).y()-8+.1
        assert variant_doc_unchanged()
    def variant_doc_unchanged():
        return doc(draft)==state
    verify_fx("animation")
    event_pane=find(sections,"creationStationEffectEvents")
    event_rail=find(event_pane,"creationStationEffectEventRail")
    open_event,close_event,move_event,resize_event=[find(event_pane,"creationStationEffectEvent_"+event)
        for event in ("open","close","move","resize")]
    assert frame.property("selectedEffectEventId")=="open"
    assert open_event.property("selected") and not close_event.property("selected")
    assert event_rail.mapToScene(QPointF(0,0)).y()>fx_rail.mapToScene(QPointF(0,fx_rail.height())).y()
    assert event_rail.mapToScene(QPointF(0,event_rail.height())).y()<=rail.mapToScene(QPointF(0,0)).y()-8+.1
    click(close_event)
    assert frame.property("selectedEffectEventId")=="close" and close_event.property("selected")
    move_event.forceActiveFocus();QTest.keyClick(window,Qt.Key_Return);QTest.qWait(70)
    assert frame.property("selectedEffectEventId")=="move" and move_event.property("selected")
    assert not frame.selectEffectEvent("invalid")
    assert variant_doc_unchanged()
    click(controls[1])
    verify_fx("sound")
    assert frame.property("selectedEffectEventId")=="move"
    click(resize_event)
    assert frame.property("selectedEffectEventId")=="resize" and resize_event.property("selected")
    click(controls[0]);verify_fx("animation")
    assert find(sections,"creationStationEffectEvent_resize").property("selected")
    click(controls[1]);verify_fx("sound")
    click(controls[2])
    verify_fx("glow")
    controls[3].forceActiveFocus()
    QTest.keyClick(window,Qt.Key_Return);QTest.qWait(70)
    verify_fx("glitter")
    assert not frame.selectEffectMode("invalid")
    verify_fx("glitter")
    window.setProperty("workshopWidth",300);QTest.qWait(100)
    assert fx_rail.property("contentWidth")>fx_rail.width()
    controls[0].forceActiveFocus();QTest.qWait(50)
    controls[3].forceActiveFocus();QTest.qWait(50)
    assert fx_rail.property("contentX")>0
    QTest.keyClick(window,Qt.Key_Space);QTest.qWait(70)
    verify_fx("glitter")
    window.setProperty("workshopWidth",860);window.setProperty("workshopHeight",450);QTest.qWait(100)
    wear_button=find(sections,"creationStationEffectMode_wear")
    wear_button.forceActiveFocus();QTest.qWait(80)
    click(wear_button)
    wear=find(sections,"creationStationWearPane")
    wear_draft=find(frame,"creationStationWearDraft")
    assert wear.property("eventId")=="resize" and wear_draft.property("affectedCells")==0
    click(find(wear,"creationStationWearTouch"))
    local_total=wear_draft.property("totalWear")
    assert local_total>0 and wear_draft.exposureAt(.9,.9)==0 and variant_doc_unchanged()
    click(controls[3]);verify_fx("glitter")
    wear_button.forceActiveFocus();QTest.qWait(80)
    click(wear_button)
    assert wear_draft.property("totalWear")==local_total
    click(controls[3]);verify_fx("glitter")
    window.setProperty("workshopHeight",240);QTest.qWait(100)
    click(fonts)
    assert fonts.property("selected") and not texture.property("selected") and not effects.property("selected")
    assert content.property("modeId")=="fonts"
    assert content.findChild(QObject,"creationStationMagickEffectsSections") is None
    assert not frame.selectEffectEvent("open")
    assert not frame.selectEffectMode("animation")
    assert frame.property("selectedEffectModeId")=="glitter"
    click(icons)
    assert icons.property("selected") and not fonts.property("selected")
    assert content.property("modeId")=="icons"
    assert content.findChild(QObject,"creationStationMagickEffectsSections") is None
    icon_catalog=find(content,"creationStationIconCatalog")
    icon_draft=find(frame,"creationStationIconDraft")
    art=find(icon_catalog,"creationStationIconSpecimen")
    from PySide6.QtSvg import QSvgRenderer
    rows=icon_draft.property("catalog").toVariant()
    assert len(set(row["id"] for row in rows))==len(rows)
    artwork=[r for r in rows if r["group"]=="artwork"]
    assert len(artwork)>=20
    for row in artwork:
        if row.get("path"):
            assert QSvgRenderer(str(ROOT/"assets"/row["path"])).isValid(),row
        else:
            # Actual native component specimens added by the visual inventory.
            assert row.get("specimen") in ("bottles","toolbox","combi","thermal","volume","weather"),row
            assert row.get("source") and (ROOT/row["source"]).is_file(),row
            if row["specimen"]=="weather":assert row.get("expectedCandidate") and row.get("reading"),row
    assert icon_draft.property("selectedId")=="chair"
    assert art.property("previewReady")
    p=art.mapToScene(QPointF(0,0))
    before=window.grabWindow().copy(round(p.x()),round(p.y()),int(art.width()),int(art.height()))
    wand=find(icon_catalog,"creationStationIconRow_wand")
    l=find(icon_catalog,"creationStationIconList")
    # The grouped catalog is only 33px tall in this compact workspace.
    # Focus invokes the actual shared ListView reveal without selecting;
    # prove the whole row is exposed before the real pointer gesture.
    assert wand.mapToItem(l,QPointF(0,wand.height())).y()>l.height()
    wand.forceActiveFocus();QTest.qWait(100)
    assert icon_draft.property("selectedId")=="chair"
    assert wand.mapToItem(l,QPointF(0,0)).y()>=-.1
    assert wand.mapToItem(l,QPointF(0,wand.height())).y()<=l.height()+.1
    click(wand)
    QTest.qWait(100)
    assert icon_draft.property("selectedId")=="wand"
    assert art.property("previewReady")
    assert before!=window.grabWindow().copy(round(p.x()),round(p.y()),int(art.width()),int(art.height()))
    for w in (860,620):
        window.setProperty("workshopWidth",w);QTest.qWait(100)
        a=find(icon_catalog,"creationStationIconListPanel")
        b=find(icon_catalog,"creationStationIconPreviewPanel")
        c=find(icon_catalog,"creationStationIconImportPanel")
        assert a.mapToScene(QPointF(a.width(),0)).x()<b.mapToScene(QPointF(0,0)).x()
        assert b.mapToScene(QPointF(b.width(),0)).x()<c.mapToScene(QPointF(0,0)).x()
        l=find(icon_catalog,"creationStationIconList")
        rail=find(icon_catalog,"creationStationIconScrollRail")
        assert l.mapToScene(QPointF(l.width(),0)).x()<rail.mapToScene(QPointF(0,0)).x()
    window.setProperty("workshopWidth",860);QTest.qWait(100)

    click(find(frame,"creationStationMode_surface"))
    click(find(frame,"creationStationMode_textures"))
    assert find(frame,"creationStationMagickModeContent").property("modeId")=="icons"
    assert icon_draft.property("selectedId")=="wand"
    content=find(frame,"creationStationMagickModeContent")
    texture=find(frame,"creationStationMagickMode_textures")
    effects=find(frame,"creationStationMagickMode_effects")
    texture.forceActiveFocus()
    QTest.keyClick(window,Qt.Key_Return)
    assert frame.property("selectedMagickModeId")=="textures"
    assert content.findChild(QObject,"creationStationMagickEffectsSections") is None
    assert not frame.selectMagickMode("invalid")
    assert frame.property("selectedTextureModeId")=="info"
    assert find(content,"creationStationTextureMode_info").property("selected")
    click(effects)
    assert frame.property("selectedEffectModeId")=="glitter"
    assert find(frame,"creationStationEffectMode_glitter").property("selected")
    assert find(find(frame,"creationStationEffectContent_glitter"),"creationStationFxCatalogList").property("count")==3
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
    assert not music.selectEffectMode("sound")
    assert not music.selectTextureMode("build")
    assert music.findChild(QObject,"creationStationTextureDraft") is None
    assert window.property("creationOpen")
    frame.forceActiveFocus()
    QTest.keyClick(window,Qt.Key_Escape)
    assert not window.property("creationOpen") and window.property("musicOpen")
    click(find(window,"postApolloCreationStationButton"))
    assert find(frame,"creationStationMagickModeContent").property("modeId")=="effects"
    assert frame.property("selectedEffectModeId")=="glitter"
    assert doc(draft)==state
    window.close()
print("PASS: actual Magick caption/wand center and spectral matching title glow; native compact Magick Textures/FX/Fonts/Icons switching, selectable Texture Build/Generate/Info with independent Import panel; actual local grain draft, changes/reset native pixels; FX verified-source catalogs, independent selection, Palette draft and other views preserved, Music blank, close/Escape")
