#!/usr/bin/env python3
"""Native opt-in geometric 3D material relief test; actual software Canvas pixels."""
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




    window.resize(1340,900)
    window.setProperty("workshopHeight",740)
    QTest.qWait(100)
    frame=find(window,"creationStationWidgetFrame")
    click(find(window,"postApolloCreationStationButton"))
    click(find(frame,"creationStationMode_textures"))
    click(find(frame,"creationStationMagickMode_textures"))
    build=find(frame,"creationStationTextureBuild")
    draft=find(frame,"creationStationTextureDraft")
    specimen=find(build,"creationStationTextureSpecimen")
    flat=find(build,"creationStationTexturePreview_flat")
    relief=find(build,"creationStationTexturePreview_relief")
    assert flat.property("selected") and not relief.property("selected")
    assert visual_find(specimen,"creationStationMaterialRelief") is None
    click(find(frame,"creationStationTexturePreset_honeycomb"))
    recipe=draft.property("recipe").toVariant()
    def image():
        QTest.qWait(130)
        p=specimen.mapToScene(QPointF(4,4))
        return window.grabWindow().copy(round(p.x()),round(p.y()),int(specimen.width())-8,int(specimen.height())-8)
    def changed(a,b):
        assert a.size()==b.size()
        return sum(a.pixel(x,y)!=b.pixel(x,y) for y in range(0,a.height(),2) for x in range(0,a.width(),2))
    flat_image=image()
    click(relief)
    assert relief.property("selected")
    actual=find(specimen,"creationStationMaterialRelief")
    def scene():return actual.property("scene").toVariant()
    def zero_height():
        slider=find(build,"creationStationReliefSlider_height")
        click(slider,slider.width()/2,slider.height()/2)
        value=draft.property("reliefSettings").toVariant()["height"]
        assert abs(value)<6,value
        for _ in range(int(abs(value))):
            QTest.keyClick(window,Qt.Key_Left if value>0 else Qt.Key_Right)
        QTest.qWait(120)
        assert draft.property("reliefSettings").toVariant()["height"]==0
    assert len(scene()["points"])==33 and len(scene()["elements"])>1700
    raised=image()
    assert changed(flat_image,raised)>150
    for key,fraction in (("height",.91),("tilt",.85),("lightAngle",.25),("lightElevation",.21),("gloss",.95)):
        before=draft.property("reliefSettings").toVariant()
        previous=image()
        slider=find(build,"creationStationReliefSlider_"+key)
        assert slider.isVisible(),key
        click(slider,slider.width()*fraction,slider.height()/2)
        assert draft.property("reliefSettings").toVariant()[key]!=before[key],key
        assert changed(previous,image())>35,key
    assert draft.property("recipe").toVariant()==recipe
    assert not draft.setReliefParameter("height",101) and not draft.setReliefParameter("height",-101)
    height=find(build,"creationStationReliefSlider_height")
    assert height.property("minimumValue")==-100 and height.property("maximumValue")==100
    assert find(build,"creationStationReliefReadout_height").property("text").startswith("+")
    above=image()
    click(height,height.width()*.08,height.height()/2)
    assert draft.property("reliefSettings").toVariant()["height"]<0
    assert find(build,"creationStationReliefReadout_height").property("text").startswith("-")
    assert min(p["z"] for row in scene()["points"] for p in row)<-.1
    below=image();assert changed(above,below)>150
    zero_height()
    assert find(build,"creationStationReliefReadout_height").property("text")=="0%"
    assert all(p["z"]==0 for row in scene()["points"] for p in row)
    assert changed(below,image())>150
    # Fur uses true 3D strands rather than only a sampled height surface.
    click(find(frame,"creationStationTexturePreset_fur"))
    assert draft.property("pattern")=="fibers"
    height=find(build,"creationStationReliefSlider_height")
    click(height,height.width()*.08,height.height()/2)
    assert not scene()["strands"] and min(p["z"] for row in scene()["points"] for p in row)<-.1
    # Responsive fader travel differs from the outer item width. Select
    # an exact short positive height using the native step keyboard,
    # then physically click the maximum end; compare actual strand geometry.
    zero_height()
    for _ in range(5):
        QTest.keyClick(window,Qt.Key_Right)
    QTest.qWait(120)
    assert draft.property("reliefSettings").toVariant()["height"]==5
    short=scene()["strands"];short_image=image()
    click(height,height.width()-2,height.height()/2)
    assert draft.property("reliefSettings").toVariant()["height"]==100
    long=scene()["strands"];long_image=image()
    assert len(short)==len(long)>100
    assert max(s[-1]["z"]-s[0]["z"] for s in long)>max(s[-1]["z"]-s[0]["z"] for s in short)*10
    assert changed(short_image,long_image)>150
    current=draft.property("recipe").toVariant()
    # This is a selected-layer inspector only. Flat recipe remains intact,
    # and an ordinary Canvas texture application still uses that exact recipe.
    click(flat)
    assert not draft.property("reliefEnabled") and visual_find(specimen,"creationStationMaterialRelief") is None
    assert draft.property("recipe").toVariant()==current
    # Register an actual unequal ellipse + a polygon, Positive color and
    # a real Negative opening, then inspect selected and composed geometry.
    click(find(frame,"creationStationMode_surface"))
    click(find(frame,"creationStationCanvasMode_shape"))
    canvas=find(frame,"creationStationCanvasDraft")
    assert canvas.chooseCorners("ellipse")
    assert canvas.addPositiveLayer("#e12b41") and canvas.addNegativeHole()
    assert canvas.addShape() and canvas.setPolygonSides(5)
    assert canvas.selectShape("base")
    assembly=canvas.property("shapes").toVariant()
    click(find(frame,"creationStationMode_textures"))
    build=find(frame,"creationStationTextureBuild")
    specimen=find(build,"creationStationTextureSpecimen")
    flat=find(build,"creationStationTexturePreview_flat")
    relief=find(build,"creationStationTexturePreview_relief")
    click(relief)
    click(find(build,"creationStationTexturePreview_shape"))
    assert draft.property("reliefEnabled") and relief.property("selected")
    assert build.property("previewTarget")=="shape"
    actual=find(specimen,"creationStationMaterialRelief")
    assert actual.property("target")=="shape"
    assert visual_find(specimen,"creationStationTextureGeometryPreview") is None
    scene_data=scene()
    assert len(scene_data["domains"])==1 and scene_data["domains"][0]["id"]=="base"
    assert not scene_data["domains"][0]["holes"]
    assert any(v["z"]>.1 for e in scene_data["elements"] for v in e["vertices"])
    assert not canvas.property("textureEnabled")
    # Top-down projection of the actual mesh gives transparent silhouette
    # corners. Set height/tilt via actual controls, not a 2D mask.
    zero_height()
    slider=find(build,"creationStationReliefSlider_tilt")
    click(slider,2,slider.height()/2)
    assert draft.property("reliefSettings").toVariant()["height"]==0
    assert draft.property("reliefSettings").toVariant()["tilt"]==0
    def world_pixel(x,y):
        QTest.qWait(80)
        p=actual.mapToScene(QPointF(actual.property("renderOffsetX")+x*actual.property("renderScale"),
                                      actual.property("renderOffsetY")+y*actual.property("renderScale")))
        return window.grabWindow().pixelColor(round(p.x()),round(p.y()))
    d=scene()["domains"][0]
    # Sample well outside the ellipse rather than barely beyond its
    # antialiased edge; the narrower catalog layout changes pixel scale.
    back=world_pixel(d["x"]+.04*d["width"],d["y"]+.05*d["height"])
    assert world_pixel(d["centerX"],d["centerY"])!=back
    click(find(build,"creationStationTexturePreview_form"))
    assert draft.property("reliefEnabled") and relief.property("selected")
    assert build.property("previewTarget")=="form" and actual.property("target")=="form"
    composed=scene()
    assert [v["id"] for v in composed["domains"]]==["base","shape-1"]
    assert len(composed["domains"][0]["holes"])==1
    assert len(composed["domains"][0]["positive"])==1
    assert any(e.get("pigment")=="#e12b41" for e in composed["elements"])
    d=composed["domains"][0]
    # Sample well outside the ellipse rather than barely beyond its
    # antialiased edge; the narrower catalog layout changes pixel scale.
    back=world_pixel(d["x"]+.04*d["width"],d["y"]+.05*d["height"])
    assert world_pixel(d["centerX"],d["centerY"])==back
    assert world_pixel(composed["domains"][1]["centerX"],composed["domains"][1]["centerY"])!=back
    height=find(build,"creationStationReliefSlider_height")
    click(height,height.width()*.09,height.height()/2)
    recessed=scene()
    assert build.property("previewTarget")=="form" and draft.property("reliefEnabled")
    assert all(v["z"]<=0 for e in recessed["elements"] for v in e["vertices"])
    assert any(v["z"]<-.1 for e in recessed["elements"] for v in e["vertices"])
    assert not recessed["strands"] and len(recessed["domains"][0]["holes"])==1
    # Change view dimension without losing current target; toggle target
    # off without changing the current dimension.
    click(flat)
    assert not draft.property("reliefEnabled") and flat.property("selected")
    assert build.property("previewTarget")=="form"
    assert find(specimen,"creationStationTextureGeometryPreview")
    click(relief)
    assert draft.property("reliefEnabled") and build.property("previewTarget")=="form"
    assert find(specimen,"creationStationMaterialRelief")
    click(find(build,"creationStationTexturePreview_form"))
    assert draft.property("reliefEnabled") and build.property("previewTarget")==""
    assert draft.property("recipe").toVariant()==current
    assert canvas.property("shapes").toVariant()==assembly
    # Same actual Form with copper pigment, at zero invented relief.
    assert draft.loadPreset("copper") and draft.setParameter("oxidation",730)
    click(find(build,"creationStationTexturePreview_shape"))
    actual=find(specimen,"creationStationMaterialRelief")
    assert len(scene()["domains"])==1 and not scene()["domains"][0]["holes"]
    assert all(v["z"]==0 for e in scene()["elements"] if e["kind"]=="facet" for v in e["vertices"])
    click(find(build,"creationStationTexturePreview_form"))
    composed=scene();assert len(composed["domains"])==2 and len(composed["domains"][0]["holes"])==1
    d=composed["domains"][0]
    back=world_pixel(d["x"]+.04*d["width"],d["y"]+.05*d["height"])
    assert world_pixel(d["centerX"],d["centerY"])==back
    assert world_pixel(composed["domains"][1]["centerX"],composed["domains"][1]["centerY"])!=back
    click(flat)
    form=find(specimen,"creationStationTextureGeometryPreview")
    shape=find(form,"creationStationTextureGeometryShape_base")
    QTest.qWait(220)
    def shape_pixel(x,y):
        p=shape.mapToScene(QPointF(x*shape.width(),y*shape.height()))
        return window.grabWindow().pixelColor(round(p.x()),round(p.y()))
    bg=shape_pixel(.04,.05)
    assert shape_pixel(.5,.5)==bg and shape_pixel(.5,.2)!=bg
    click(find(build,"creationStationTexturePreview_form"))
    assert draft.loadPreset("fur") and draft.property("recipe").toVariant()==current
    assert canvas.property("shapes").toVariant()==assembly
    click(flat)
    click(find(frame,"creationStationMode_surface"))
    click(find(frame,"creationStationCanvasMode_shape"))
    click(find(frame,"creationStationCanvasApplyTexture"))
    assert canvas.property("appliedTexture").toVariant()==current
    window.close()
print("PASS: actual swatch/Shape/Form 3D geometry, independent target and dimension, visible holes/fills and retained recipe; native height/light/tilt/gloss and 3D strands")
