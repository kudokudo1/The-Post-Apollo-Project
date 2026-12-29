#!/usr/bin/env python3
"""Native flat paint pigment and local-light sheen stops."""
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


    window.resize(1340,900);window.setProperty("workshopWidth",980);window.setProperty("workshopHeight",740)
    QTest.qWait(100)
    frame=find(window,"creationStationWidgetFrame");dock=find(window,"postApolloCreationStationButton")
    click(dock);click(find(frame,"creationStationMode_textures"));click(find(frame,"creationStationMagickMode_textures"))
    build=find(frame,"creationStationTextureBuild");draft=find(frame,"creationStationTextureDraft")
    specimen=find(build,"creationStationTextureSpecimen")
    click(find(build,"creationStationTexturePreset_paint"))
    assert draft.property("pattern")=="paint"
    def image():
        QTest.qWait(160)
        p=specimen.mapToScene(QPointF(3,3))
        return window.grabWindow().copy(round(p.x()),round(p.y()),int(specimen.width())-6,int(specimen.height())-6)
    def changed(a,b):
        return sum(a.pixel(x,y)!=b.pixel(x,y) for y in range(0,a.height(),2) for x in range(0,a.width(),2))
    def recipe():return draft.property("recipe").toVariant()
    solid=image()
    c=solid.pixelColor(solid.width()//2,solid.height()//2)
    assert c==solid.pixelColor(solid.width()//4,solid.height()//3)==solid.pixelColor(solid.width()*3//4,solid.height()*2//3)
    # Value zero is actual black paint, not an accidentally transparent layer.
    value=find(build,"creationStationPaintSlider_strength")
    click(value,2,value.height()/2);black=image()
    assert draft.property("strength")==0
    assert black.pixelColor(black.width()//2,black.height()//2).name()=="#000000"
    click(value,value.width()*.73,value.height()/2)
    hue=find(build,"creationStationPaintSlider_tintHue");old=image()
    click(hue,hue.width()*.13,hue.height()/2);assert changed(old,image())>100
    sat=find(build,"creationStationPaintSlider_tintStrength");old=image()
    click(sat,sat.width()*.85,sat.height()/2);assert changed(old,image())>100
    pigment=recipe()["layers"][0].copy()
    assert find(build,"creationStationTexturePreview_relief").property("labelText")=="3D Finish"
    click(find(build,"creationStationTexturePreview_relief"))
    actual=find(specimen,"creationStationMaterialRelief")
    assert not find(build,"creationStationReliefSlider_height").isVisible()
    assert not find(build,"creationStationReliefSlider_gloss").isVisible()
    # Position a finite light to make specular changes visible under same camera.
    tilt=find(build,"creationStationReliefSlider_tilt")
    click(tilt,2,tilt.height()/2)
    light=find(build,"creationStationReliefSlider_lightElevation");click(light,light.width()*.48,light.height()/2)
    def scene():return actual.property("scene").toVariant()
    frames=[]
    for val,label in ((0,"Flat"),(95,"Matte"),(250,"Eggshell"),(450,"Satin"),(720,"Semi-Gloss"),(1000,"Gloss")):
        button=find(build,"creationStationPaintSheen_"+str(val));assert button.property("labelText")==label
        click(button);assert button.property("selected") and draft.property("mottle")==val
        img=image()
        assert all(p["z"]==0 for row in scene()["points"] for p in row)
        if os.environ.get("PAINT_CAPTURE_DIR"):img.save(str(Path(os.environ["PAINT_CAPTURE_DIR"])/(label+".png")))
        frames.append(img)
    assert changed(frames[0],frames[-1])>100
    for a,b in zip(frames,frames[1:]):assert changed(a,b)>10
    # Continuous sheen between the named stops, not just six fixed images.
    slider=find(build,"creationStationPaintSlider_mottle")
    click(slider,slider.width()*.58,slider.height()/2)
    assert draft.property("mottle") not in (0,95,250,450,720,1000)
    prior=image();angle=find(build,"creationStationReliefSlider_lightAngle")
    click(angle,angle.width()*.24,angle.height()/2);assert changed(prior,image())>50
    changed_layer=recipe()["layers"][0]
    assert all(changed_layer[k]==pigment[k] for k in pigment if k!="mottle")
    # Actual shape/Form is still flat and preserves holes.
    click(find(frame,"creationStationMode_surface"));canvas=find(frame,"creationStationCanvasDraft")
    assert canvas.chooseCorners("ellipse") and canvas.addNegativeHole()
    click(find(frame,"creationStationMode_textures"));build=find(frame,"creationStationTextureBuild")
    specimen=find(build,"creationStationTextureSpecimen");actual=find(specimen,"creationStationMaterialRelief")
    click(find(build,"creationStationTexturePreview_form"));QTest.qWait(240)
    data=scene();assert len(data["domains"][0]["holes"])==1
    assert all(v["z"]==0 for e in data["elements"] if e["kind"]=="facet" for v in e["vertices"])
    print("PASS: real solid HSV pigment, black paint, six actual local-light finish stops, continuous sheen, moving light, exact zero height and true Form mask")
