#!/usr/bin/env python3
"""Native material pattern/layer laboratory with actual rendered pixel and Canvas recipe witnesses."""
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



    frame=find(window,"creationStationWidgetFrame")
    click(find(window,"postApolloCreationStationButton"))
    click(find(frame,"creationStationMode_textures"))
    click(find(frame,"creationStationMagickMode_textures"))
    texture=find(frame,"creationStationTextureDraft")
    build=find(frame,"creationStationTextureBuild")
    specimen=find(build,"creationStationTextureSpecimen")
    def recipe():return texture.property("recipe").toVariant()
    def pixels():
        QTest.qWait(140)
        p=specimen.mapToScene(QPointF(4,4))
        return window.grabWindow().copy(round(p.x()),round(p.y()),int(specimen.width())-8,int(specimen.height())-8)
    def difference(a,b):
        assert a.size()==b.size()
        return sum(a.pixel(x,y)!=b.pixel(x,y) for y in range(0,a.height(),2) for x in range(0,a.width(),2))
    # Preserve the canonical existing grain seed exactly, then choose each
    # actual pattern with pointer clicks and verify distinguishable pixels.
    assert recipe()["layers"][0]["pattern"]=="grain"
    original=pixels()
    for key,fraction in (("density",.84),("strength",.91),("mottle",.65)):
        slider=find(build,"creationStationTextureSlider_"+key)
        click(slider,slider.width()*fraction,slider.height()/2)
    images=[]
    for family in ("grain","fibers","waves","cells","speckles","scratches"):
        click(find(build,"creationStationTexturePatternMode_"+family))
        assert texture.property("pattern")==family
        image=pixels()
        for other,prior in images:
            assert difference(prior,image)>50,(family,other)
        images.append((family,image))
    assert difference(images[0][1],original)>50
    click(find(build,"creationStationTexturePatternMode_waves"))
    first=pixels()
    angle=find(build,"creationStationTextureSlider_angle")
    click(angle,angle.width()*.26,angle.height()/2)
    assert 60<texture.property("angle")<120
    rotated=pixels()
    assert difference(first,rotated)>50
    before_layer=recipe()["layers"][0]
    click(find(build,"creationStationTextureAddLayer"))
    assert len(recipe()["layers"])==2 and texture.property("selectedLayerId")=="layer-2",(recipe(),texture.property("selectedLayerId"),texture.property("nextLayer"))
    click(find(build,"creationStationTexturePatternMode_fibers"))
    assert recipe()["layers"][0]==before_layer
    combined=pixels()
    assert difference(rotated,combined)>50
    opacity=find(build,"creationStationTextureSlider_opacity")
    click(opacity,2,opacity.height()/2)
    assert texture.property("opacity")==0,texture.property("opacity")
    assert pixels()==rotated,"zero-opacity layer must contribute no pixels"
    click(opacity,opacity.width()*.75,opacity.height()/2)
    assert texture.property("opacity")>600 and difference(rotated,pixels())>50
    edited=recipe()
    click(find(build,"creationStationTextureLayer_layer-1"))
    assert texture.property("pattern")=="waves" and recipe()==edited
    click(find(build,"creationStationTextureLayer_layer-2"))
    assert texture.property("pattern")=="fibers"
    click(find(build,"creationStationTextureAddLayer"))
    click(find(build,"creationStationTextureAddLayer"))
    assert len(recipe()["layers"])==4 and not texture.addLayer()
    click(find(build,"creationStationTextureRemoveLayer"))
    click(find(build,"creationStationTextureRemoveLayer"))
    assert recipe()==edited
    assert not texture.setPattern("unimplemented-optics")
    assert not texture.setParameter("opacity",1001)
    # Independent Canvas recipe snapshot, same real renderer, no global apply.
    click(find(frame,"creationStationMode_surface"))
    click(find(frame,"creationStationCanvasMode_shape"))
    draft=find(frame,"creationStationCanvasDraft")
    click(find(frame,"creationStationCanvasCorner_chamfered"))
    specimen=find(frame,"creationStationCanvasSpecimen")
    before=window.grabWindow()
    p=specimen.mapToScene(QPointF(0,0))
    click(find(frame,"creationStationCanvasApplyTexture"))
    QTest.qWait(160)
    assert draft.property("appliedTexture").toVariant()==edited
    renderer=find(specimen,"creationStationCanvasAppliedTexture")
    assert renderer.property("normalized").toVariant()==edited
    after=window.grabWindow()
    x,y=round(p.x()),round(p.y());w,h=int(specimen.width()),int(specimen.height())
    assert difference(before.copy(x+14,y+14,w-28,h-28),after.copy(x+14,y+14,w-28,h-28))>50
    for xx,yy in ((x+1,y+1),(x+w-2,y+1),(x+1,y+h-2),(x+w-2,y+h-2)):
        assert before.pixel(xx,yy)==after.pixel(xx,yy)
    # Exact legacy recipe remains accepted into the new typed renderer.
    assert draft.applyTexture({"density":75,"strength":110,"mottle":40})
    assert draft.property("appliedTexture").toVariant()["layers"][0]["pattern"]=="grain"
    assert not draft.applyTexture({"version":1,"layers":[{"id":"bad"}]})
    click(find(frame,"creationStationMode_textures"))
    assert recipe()==edited
    click(find(frame,"creationStationTextureReset"))
    assert recipe()["layers"][0]["pattern"]=="grain" and len(recipe()["layers"])==1
    assert texture.property("density")==75
    # All six real starting recipes are selectable in the actual UI.
    window.resize(1340,900)
    window.setProperty("workshopHeight",740)
    QTest.qWait(160)
    build=find(frame,"creationStationTextureBuild")
    specimen=find(build,"creationStationTextureSpecimen")
    preset_images=[]
    for preset in ("plastic","fur","sand","metal","water","honeycomb"):
        click(find(build,"creationStationTexturePreset_"+preset))
        assert texture.property("selectedPresetId")==preset
        image=pixels()
        for other,prior in preset_images:
            assert difference(prior,image)>50,(preset,other)
        preset_images.append((preset,image))
    click(find(build,"creationStationTexturePreset_fur"))
    assert len(recipe()["layers"])==2
    untouched=recipe()["layers"][1]
    click(find(build,"creationStationTextureDetails"))
    assert texture.property("detailsOpen")
    for key,fraction in (("scale",.22),("bend",.93),("seed",.72),("tintHue",.64),("tintStrength",.96)):
        previous=recipe()
        prior=pixels()
        slider=find(build,"creationStationTextureSlider_"+key)
        assert slider.isVisible(),key
        click(slider,slider.width()*fraction,slider.height()/2)
        assert recipe()["layers"][0][key]!=previous["layers"][0][key],key
        assert recipe()["layers"][1]==untouched,key
        assert difference(prior,pixels())>50,key
    assert texture.property("selectedPresetId")==""
    assert not texture.setParameter("scale",301)
    assert not texture.setParameter("seed",10000)
    advanced=recipe()
    click(find(frame,"creationStationMode_surface"))
    click(find(frame,"creationStationCanvasMode_shape"))
    click(find(frame,"creationStationCanvasApplyTexture"))
    assert not draft.property("textureEnabled")
    click(find(frame,"creationStationCanvasApplyTexture"))
    assert draft.property("textureEnabled")
    assert draft.property("appliedTexture").toVariant()==advanced
    assert find(frame,"creationStationCanvasAppliedTexture").property("normalized").toVariant()==advanced
    click(find(frame,"creationStationMode_textures"))
    assert recipe()==advanced and texture.property("detailsOpen")
    build=find(frame,"creationStationTextureBuild")
    click(find(build,"creationStationTexturePreset_plastic"))
    assert recipe()["layers"][0]["pattern"]=="grain" and len(recipe()["layers"])==1
    assert texture.property("density")==75
    window.close()
print("PASS: six distinct native procedural patterns and material presets; scale, bend, seed, tint controls; independently editable alpha layers; shared Canvas recipe and legacy grain compatibility")
