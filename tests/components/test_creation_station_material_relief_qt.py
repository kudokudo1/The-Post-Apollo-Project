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
    click(find(build,"creationStationTexturePreset_honeycomb"))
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
    assert not draft.setReliefParameter("height",101)
    # Fur uses true 3D strands rather than only a sampled height surface.
    click(find(build,"creationStationTexturePreset_fur"))
    assert draft.property("pattern")=="fibers"
    height=find(build,"creationStationReliefSlider_height")
    click(height,height.width()*.06,height.height()/2)
    short=scene()["strands"];short_image=image()
    click(height,height.width()*.97,height.height()/2)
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
    # Existing Apply Shape/Form are real separate read-only preview targets.
    click(relief)
    click(find(build,"creationStationTexturePreview_shape"))
    assert not draft.property("reliefEnabled") and build.property("previewTarget")=="shape"
    assert visual_find(specimen,"creationStationMaterialRelief") is None
    click(find(build,"creationStationTexturePreview_form"))
    assert build.property("previewTarget")=="form"
    click(flat)
    assert build.property("previewTarget")=="" and flat.property("selected")
    assert draft.property("recipe").toVariant()==current
    click(find(frame,"creationStationMode_surface"))
    click(find(frame,"creationStationCanvasMode_shape"))
    click(find(frame,"creationStationCanvasApplyTexture"))
    canvas=find(frame,"creationStationCanvasDraft")
    assert canvas.property("appliedTexture").toVariant()==current
    click(find(frame,"creationStationMode_textures"))
    build=find(frame,"creationStationTextureBuild")
    click(find(build,"creationStationTexturePreview_relief"))
    assert draft.property("reliefSettings").toVariant()["height"]>90
    assert draft.property("recipe").toVariant()==current
    window.close()
print("PASS: real projected XYZ relief, actual height/light/tilt/gloss pixel changes and 3D fiber strands; flat recipe and Canvas unaffected")
