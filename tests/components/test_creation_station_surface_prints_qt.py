#!/usr/bin/env python3
"""Native original animal print, natural wood and matte angular paper surface fields."""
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
    def image():
        QTest.qWait(170)
        p=specimen.mapToScene(QPointF(3,3))
        return window.grabWindow().copy(round(p.x()),round(p.y()),int(specimen.width())-6,int(specimen.height())-6)
    def changed(a,b):
        return sum(a.pixel(x,y)!=b.pixel(x,y) for y in range(0,a.height(),2) for x in range(0,a.width(),2))
    def capture(img,name):
        if os.environ.get("SURFACE_CAPTURE_DIR"):img.save(str(Path(os.environ["SURFACE_CAPTURE_DIR"])/name))
    flat=find(build,"creationStationTexturePreview_flat");relief=find(build,"creationStationTexturePreview_relief")
    prior=[]
    for pattern in ("leopard","zebra","tiger","cow","wood","paper"):
        click(find(build,"creationStationTexturePreset_"+pattern))
        assert draft.property("pattern")==pattern
        img=image();capture(img,pattern+"-flat.png")
        for other,old in prior:assert changed(old,img)>200,(pattern,other)
        prior.append((pattern,img))
        click(relief)
        actual=find(specimen,"creationStationMaterialRelief")
        tilt=find(build,"creationStationReliefSlider_tilt")
        click(tilt,2,tilt.height()/2)
        img=image();capture(img,pattern+"-top.png")
        scene=actual.property("scene").toVariant()
        assert scene and any(e.get("vertexColors") for e in scene["elements"])
        if pattern in ("leopard","zebra","tiger","cow"):
            assert relief.property("labelText")=="3D Print"
            assert all(p["z"]==0 for row in scene["points"] for p in row)
            assert len(scene["strands"])==0 and not find(build,"creationStationReliefSlider_height").isVisible()
            assert len({e["color"] for e in scene["elements"] if e.get("vertexColors")})>20
        else:
            assert any(p["z"]>0 for row in scene["points"] for p in row)
            click(tilt,tilt.width()*.58,tilt.height()/2);capture(image(),pattern+"-tilt.png")
        if pattern=="paper":
            gloss=find(build,"creationStationReliefSlider_gloss")
            click(gloss,2,gloss.height()/2);matte=image()
            click(gloss,gloss.width()*.98,gloss.height()/2)
            assert image()==matte,"paper stays matte at any general gloss"
            height=find(build,"creationStationReliefSlider_height")
            click(height,height.width()*.94,height.height()/2)
            assert changed(matte,image())>100
        click(flat)
    # Actual color, direction and density adjustments change the shared
    # print field; scale/seed/tint are not decorative-only controls.
    click(find(build,"creationStationTexturePreset_leopard"))
    before=image()
    density=find(build,"creationStationTextureSlider_density")
    click(density,density.width()*.24,density.height()/2);assert changed(before,image())>100
    click(find(build,"creationStationTextureDetails"))
    for key,fraction in (("scale",.18),("seed",.39),("tintHue",.77),("tintStrength",.9)):
        slider=find(build,"creationStationTextureSlider_"+key);prior=image()
        click(slider,slider.width()*fraction,slider.height()/2)
        assert changed(prior,image())>100,key
    direction=find(build,"creationStationTextureSlider_angle");prior=image()
    click(direction,direction.width()*.72,direction.height()/2)
    assert changed(prior,image())>100
    # Shared composed geometry still retains actual fills/cuts.
    click(find(frame,"creationStationMode_surface"));canvas=find(frame,"creationStationCanvasDraft")
    assert canvas.chooseCorners("ellipse") and canvas.addPositiveLayer("#e12b41") and canvas.addNegativeHole()
    click(find(frame,"creationStationMode_textures"));build=find(frame,"creationStationTextureBuild")
    specimen=find(build,"creationStationTextureSpecimen")
    click(find(build,"creationStationTexturePreview_relief"));click(find(build,"creationStationTexturePreview_form"));QTest.qWait(250)
    actual=find(specimen,"creationStationMaterialRelief");scene=actual.property("scene").toVariant()
    assert len(scene["domains"][0]["holes"])==1 and len(scene["domains"][0]["positive"])==1
    assert all(v["z"]==0 for e in scene["elements"] if e["kind"]=="facet" for v in e["vertices"])
    print("PASS: four distinct original animal pigment prints, flat real 3D print, color/density/scale/direction/seed controls; layered longitudinal wood and angular matte paper, true Form composition")
