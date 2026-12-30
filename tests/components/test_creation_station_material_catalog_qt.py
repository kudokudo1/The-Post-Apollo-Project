#!/usr/bin/env python3
"""Native source-aware material catalog with actual 2D and 3D pixel witnesses."""
import os,tempfile
from collections import Counter
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QObject,QPoint,QPointF,QUrl,Qt
from PySide6.QtGui import QGuiApplication,QWheelEvent,QPointingDevice
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickItem,QQuickWindow
from PySide6.QtTest import QTest

ROOT=Path(__file__).resolve().parents[2]
app=QGuiApplication([])
with tempfile.TemporaryDirectory(prefix="creation-material-lab-") as temp:
    stub=Path(temp)/"Quickshell";stub.mkdir()
    (stub/"qmldir").write_text("module Quickshell\nStub 1.0 Stub.qml\nLazyLoader 1.0 LazyLoader.qml\n")
    (stub/"Stub.qml").write_text("import QtQuick\nItem {}\n")
    (stub/"LazyLoader.qml").write_text("import QtQuick\nLoader { id: deferred; default property alias body: deferred.sourceComponent }\n")
    engine=QQmlApplicationEngine();engine.addImportPath(temp)
    engine.load(QUrl.fromLocalFile(str(ROOT/"tests/components/creation_station_mode_rail_native_harness.qml")))
    assert engine.rootObjects()
    window=engine.rootObjects()[0]
    window.resize(1340,600)
    window.setProperty("workshopHeight",450)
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





    window.resize(1340,900)
    window.setProperty("workshopWidth",980)
    window.setProperty("workshopHeight",740)
    QTest.qWait(100)
    frame=find(window,"creationStationWidgetFrame")
    click(find(window,"postApolloCreationStationButton"))
    click(find(frame,"creationStationMode_textures"))
    click(find(frame,"creationStationMagickMode_textures"))
    build=find(frame,"creationStationTextureBuild")
    draft=find(frame,"creationStationTextureDraft")
    specimen=find(build,"creationStationTextureSpecimen")
    catalog=find(frame,"creationStationMaterialCatalog")
    assert catalog.property("verticalCatalog")
    flat=find(build,"creationStationTexturePreview_flat")
    relief=find(build,"creationStationTexturePreview_relief")
    def recipe():return draft.property("recipe").toVariant()
    def image():
        QTest.qWait(160)
        p=specimen.mapToScene(QPointF(4,4))
        return window.grabWindow().copy(round(p.x()),round(p.y()),int(specimen.width())-8,int(specimen.height())-8)
    def changed(a,b):
        assert a.size()==b.size()
        return sum(a.pixel(x,y)!=b.pixel(x,y) for y in range(0,a.height(),2) for x in range(0,a.width(),2))
    def capture(img,name):
        if os.environ.get("MATERIAL_CATALOG_CAPTURE_DIR"):
            img.save(str(Path(os.environ["MATERIAL_CATALOG_CAPTURE_DIR"])/name))
    def wheel(item,delta=-120):
        p=item.mapToScene(QPointF(item.width()/2,item.height()/2))
        event=QWheelEvent(p,p,QPoint(),QPoint(0,delta),Qt.NoButton,Qt.NoModifier,Qt.ScrollUpdate,False,
            Qt.MouseEventNotSynthesized,QPointingDevice.primaryPointingDevice())
        QGuiApplication.sendEvent(window,event);QTest.qWait(140)
    def select_preset(name):
        listing=find(frame,"creationStationMaterialCatalogScroll")
        ids=[v["id"] for v in draft.property("presets").toVariant()]
        for _ in range(24):
            # A click while a native Flickable is still moving stops the
            # gesture rather than selecting. Measure the settled row.
            for _settle in range(20):
                if not listing.property("moving"):break
                QTest.qWait(50)
            candidate=frame.findChild(QObject,"creationStationTexturePreset_"+name) or visual_find(frame,"creationStationTexturePreset_"+name)
            top=listing.mapToScene(QPointF(0,0)).y();bottom=top+listing.height()
            if candidate is not None:
                y=candidate.mapToScene(QPointF(candidate.width()/2,candidate.height()/2)).y()
                if top+2<y<bottom-2:
                    click(candidate)
                    if draft.property("selectedPresetId")==name:return
                    QTest.qWait(120)
                    continue
                wheel(listing,120 if y<=top else -120)
            else:
                wheel(listing,120 if ids.index(name)*26<listing.property("contentY") else -120)
        raise AssertionError("No visible catalog entry via native scrolling: "+name)
    names=("water","honeycomb","viscous-drip","wood","rubber","aluminum","leather","paper",
           "apollo-purple-plastic","post-apollo-black-plastic")
    expected=("waves","cells","drips","wood","rubber","aluminum","leather","paper","plastic-purple","plastic-black")
    flat_images=[];mesh_images=[]
    for name,pattern in zip(names,expected):
        select_preset(name)
        assert draft.property("selectedPresetId")==name and draft.property("originPresetId")==name,(name,draft.property("selectedPresetId"),draft.property("originPresetId"))
        assert recipe()["layers"][0]["pattern"]==pattern
        assert "SOURCE" in find(frame,"creationStationMaterialCatalogSource").property("text")
        img=image();capture(img,name+"-flat.png")
        for other,prior in flat_images:
            assert changed(prior,img)>30,(name,other,"flat")
        flat_images.append((name,img))
        if pattern.startswith("plastic-"):
            source=find(build,"creationStationPlasticSource_layer-1")
            assert source.property("fillColor").name()==("#30143f" if pattern=="plastic-purple" else "#1b0623")
            assert find(source,"creationStationPlasticSourceGrain_layer-1").property("density")==.075
        click(relief)
        # Actual smooth top-down view, not only an angled low-poly surface.
        for key,fraction in (("tilt",.03),("height",.78),("gloss",.74)):
            slider=find(build,"creationStationReliefSlider_"+key)
            click(slider,slider.width()*fraction,slider.height()/2)
        actual=find(specimen,"creationStationMaterialRelief")
        scene=actual.property("scene").toVariant()
        assert scene and any(e.get("vertexColors") for e in scene["elements"])
        img=image();capture(img,name+"-top.png")
        for other,prior in mesh_images:
            assert changed(prior,img)>25,(name,other,"3D")
        mesh_images.append((name,img))
        # A tilted witness also demonstrates genuinely raised XYZ material.
        slider=find(build,"creationStationReliefSlider_tilt")
        click(slider,slider.width()*.64,slider.height()/2)
        capture(image(),name+"-tilt.png")
        click(flat)
    # Original copper progression: actual slider ink changes, not just
    # metadata. Compare measured RGB warmth/green balance through patina.
    select_preset("copper")
    copper=recipe()["layers"][0]
    assert copper["oxidation"]==0 and copper["pixelArt"] is False
    fresh=image();capture(fresh,"copper-fresh.png")
    def color_balance(img):
        # specimen interior away from any frame chrome
        samples=[img.pixelColor(x,y) for y in range(10,img.height()-10,4) for x in range(10,img.width()-10,4)]
        return sum(c.red()-c.green() for c in samples)/len(samples)
    oxid=find(build,"creationStationTextureSlider_oxidation")
    click(oxid,oxid.width()*.5,oxid.height()/2)
    halfway=image();capture(halfway,"copper-half.png")
    assert 350<recipe()["layers"][0]["oxidation"]<650 and changed(fresh,halfway)>100
    click(oxid,oxid.width()*.98,oxid.height()/2)
    patina=image();capture(patina,"copper-patina.png")
    assert recipe()["layers"][0]["oxidation"]>850 and changed(halfway,patina)>100
    assert color_balance(fresh)>25 and color_balance(halfway)<color_balance(fresh) and color_balance(patina)<-20
    pixel=find(build,"creationStationCopperPixelArt");click(pixel)
    pixelated=image();capture(pixelated,"copper-pixel.png")
    assert recipe()["layers"][0]["pixelArt"] and changed(patina,pixelated)>100
    def dominant_tile(img,horizontal):
        runs=Counter()
        for line in range(12,(img.height() if horizontal else img.width())-12,7):
            pixels=[img.pixel(k,line) if horizontal else img.pixel(line,k)
                for k in range(6,(img.width() if horizontal else img.height())-6)]
            lengths=[];n=1
            for a,b in zip(pixels,pixels[1:]):
                if a==b:n+=1
                else:lengths.append(n);n=1
            lengths.append(n)
            runs.update(v for v in lengths[1:-1] if v>=3)
        return runs.most_common(1)[0][0]
    tile_x,tile_y=dominant_tile(pixelated,True),dominant_tile(pixelated,False)
    assert abs(tile_x-tile_y)<=1,(tile_x,tile_y)
    click(pixel);assert not recipe()["layers"][0]["pixelArt"]
    click(relief)
    actual=find(specimen,"creationStationMaterialRelief")
    scene=actual.property("scene").toVariant()
    assert scene and any(e.get("vertexColors") for e in scene["elements"])
    oxid=find(build,"creationStationTextureSlider_oxidation")
    green_mesh=image()
    click(oxid,oxid.width()*.01,oxid.height()/2)
    fresh_mesh=image();capture(fresh_mesh,"copper-3d-fresh.png")
    assert changed(green_mesh,fresh_mesh)>50 and color_balance(fresh_mesh)>color_balance(green_mesh)
    click(flat)
    assert draft.property("originPresetId")=="copper"
    select_preset("copper");assert recipe()["layers"][0]==copper
    # Editable copy of an actual source; reloading source restores its exact
    # immutable recipe. Paper can go from a flat sheet to real crinkle.
    select_preset("paper")
    original=recipe()
    click(relief)
    height=find(build,"creationStationReliefSlider_height")
    click(height,height.width()/2,height.height()/2)
    value=draft.property("reliefSettings").toVariant()["height"]
    assert abs(value)<6
    for _ in range(int(abs(value))):QTest.keyClick(window,Qt.Key_Left if value>0 else Qt.Key_Right)
    QTest.qWait(120)
    assert draft.property("reliefSettings").toVariant()["height"]==0
    sheet=image()
    click(height,height.width()*.94,height.height()/2)
    crumpled=image();assert changed(sheet,crumpled)>100
    click(find(build,"creationStationTextureDetails"))
    scale=find(build,"creationStationTextureSlider_scale")
    previous=image()
    click(scale,scale.width()*.2,scale.height()/2)
    assert recipe()!=original and changed(previous,image())>60
    assert draft.property("originPresetId")=="paper" and draft.property("selectedPresetId")==""
    assert "EDITED COPY" in find(frame,"creationStationMaterialCatalogSource").property("text")
    select_preset("paper")
    assert recipe()==original
    click(flat)
    # Actual vertical catalog overflow, then horizontal rail when narrow.
    window.setProperty("workshopHeight",430);QTest.qWait(140)
    listing=find(frame,"creationStationMaterialCatalogScroll")
    listing.setProperty("contentY",0);QTest.qWait(60)
    wheel(listing)
    assert listing.property("contentY")>0
    persistent_catalog=catalog; persistent_listing=listing
    scroll_y=listing.property("contentY");selected=draft.property("selectedPresetId");before_recipe=recipe()
    for method in ("draw","generate","info","build"):
        click(find(frame,"creationStationTextureMode_"+method))
        assert find(frame,"creationStationMaterialCatalog") is persistent_catalog
        assert find(frame,"creationStationMaterialCatalogScroll") is persistent_listing
        assert abs(listing.property("contentY")-scroll_y)<1
        assert draft.property("selectedPresetId")==selected and recipe()==before_recipe
        assert frame.property("selectedTextureModeId")==method
    build=find(frame,"creationStationTextureBuild")
    window.setProperty("workshopWidth",620);QTest.qWait(160)
    catalog=find(frame,"creationStationMaterialCatalog")
    assert not catalog.property("verticalCatalog")
    listing=find(frame,"creationStationMaterialCatalogScroll")
    listing.setProperty("contentX",0);QTest.qWait(60)
    wheel(listing)
    assert listing.property("contentX")>0
    scroll_x=listing.property("contentX")
    for method in ("draw","generate","info","build"):
        click(find(frame,"creationStationTextureMode_"+method))
        assert find(frame,"creationStationMaterialCatalog") is persistent_catalog
        assert find(frame,"creationStationMaterialCatalogScroll") is persistent_listing
        assert abs(listing.property("contentX")-scroll_x)<1
        assert draft.property("selectedPresetId")==selected and recipe()==before_recipe
    window.close()
    # Exact unedited PX-6 brushed starting recipe compared against the
    # actual existing paint-only HifiBrushedCapTexture at identical size.
    engine.load(QUrl.fromLocalFile(str(ROOT/"tests/components/creation_station_aluminum_reference_harness.qml")))
    reference=engine.rootObjects()[-1]
    QTest.qWait(180)
    shot=reference.grabWindow()
    actual=shot.copy(8,8,160,108);draft_img=shot.copy(176,8,160,108)
    assert actual==draft_img,"unedited aluminum starting recipe must match its actual Hifi source"
    reference.close()
print("PASS: real named material catalog and source references, exact PX-6 aluminum pixels, actual 2D/3D fluid/wood/rubber/leather/paper shapes and source plastic, native scrolling and immutable edited copies")
