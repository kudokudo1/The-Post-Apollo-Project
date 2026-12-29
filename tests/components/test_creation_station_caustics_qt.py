#!/usr/bin/env python3
"""Native shallow water optical light, moving seams and actual masks."""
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


    def wait_until(predicate,what):
        for _ in range(70):
            if predicate():return
            QTest.qWait(70)
        assert predicate(),what
    window.resize(1340,900);window.setProperty("workshopWidth",980);window.setProperty("workshopHeight",740)
    QTest.qWait(100)
    frame=find(window,"creationStationWidgetFrame");dock=find(window,"postApolloCreationStationButton")
    click(dock);click(find(frame,"creationStationMode_textures"));click(find(frame,"creationStationMagickMode_textures"))
    build=find(frame,"creationStationTextureBuild");draft=find(frame,"creationStationTextureDraft")
    specimen=find(build,"creationStationTextureSpecimen")
    click(find(build,"creationStationTexturePreset_shallow-water"))
    recipe=draft.property("recipe").toVariant()
    assert recipe["layers"][0]["pattern"]=="caustics"
    def phase():return draft.property("causticPhase")
    def image():
        p=specimen.mapToScene(QPointF(3,3))
        return window.grabWindow().copy(round(p.x()),round(p.y()),int(specimen.width())-6,int(specimen.height())-6)
    def changed(a,b):
        return sum(a.pixel(x,y)!=b.pixel(x,y) for y in range(0,a.height(),2) for x in range(0,a.width(),2))
    QTest.qWait(200);static=image()
    # Actual blue field with a thin range of bright/cyan seams.
    blue=light=0
    for y in range(2,static.height()-2,2):
        for x in range(2,static.width()-2,2):
            c=static.pixelColor(x,y)
            blue+=c.blue()>c.red()+40 and c.green()>c.red()+20
            light+=c.red()>95 and c.green()>170 and c.blue()>180
    assert blue>static.width()*static.height()*.13 and light>100,(blue,light)
    if os.environ.get("CAUSTIC_CAPTURE"):static.save(os.environ["CAUSTIC_CAPTURE"])
    optical=find(build,"creationStationTexturePreview_relief")
    assert optical.property("labelText")=="Optical Light"
    click(optical)
    assert visual_find(specimen,"creationStationMaterialRelief") is None
    play=find(build,"creationStationCausticPlay")
    click(play);assert build.property("causticClockRunning")
    wait_until(lambda:phase()>.2,"optical clock")
    prior=image();start=phase();QTest.qWait(600)
    assert phase()>start and changed(prior,image())>100
    click(play);QTest.qWait(250);paused=image();stop=phase();QTest.qWait(500)
    assert phase()==stop and image()==paused and not build.property("causticClockRunning")
    for key,fraction in (("amplitude",.24),("flow",.14),("speed",.85)):
        slider=find(build,"creationStationCausticSlider_"+key)
        value=draft.property("causticSettings").toVariant()[key]
        before=image();click(slider,slider.width()*fraction,slider.height()/2);QTest.qWait(120)
        assert draft.property("causticSettings").toVariant()[key]!=value and phase()==stop
        if key!="speed":assert changed(before,image())>50,key
    assert draft.property("recipe").toVariant()==recipe and draft.property("waterPhase")==0
    click(play)
    wait_until(lambda:phase()>stop+.15,"resume")
    click(find(frame,"creationStationMode_surface"));stop=phase();QTest.qWait(500);assert phase()==stop
    canvas=find(frame,"creationStationCanvasDraft")
    assert canvas.chooseCorners("ellipse") and canvas.addNegativeHole()
    click(find(frame,"creationStationMode_textures"))
    build=find(frame,"creationStationTextureBuild");specimen=find(build,"creationStationTextureSpecimen")
    wait_until(lambda:phase()>stop+.15,"reenter Build")
    click(find(build,"creationStationTexturePreview_shape"))
    geom=find(specimen,"creationStationTextureGeometryPreview")
    shape=find(geom,"creationStationTextureGeometryShape_base")
    wait_until(lambda:shape.property("ready"),"actual shape mask")
    prior=image();QTest.qWait(650)
    assert changed(prior,image())>30
    click(find(build,"creationStationTexturePreview_form"))
    shape=find(geom,"creationStationTextureGeometryShape_base")
    wait_until(lambda:shape.property("ready"),"actual Form mask")
    def pixel(localx,localy):
        p=shape.mapToScene(QPointF(shape.width()*localx,shape.height()*localy))
        return window.grabWindow().pixelColor(round(p.x()),round(p.y()))
    back=pixel(.02,.02)
    assert pixel(.5,.5)==back and pixel(.25,.5)!=back
    prior=image()
    for _ in range(7):
        QTest.qWait(90)
        assert shape.property("ready"),"optical frame must retain last valid mask, not blink during capture"
        assert pixel(.5,.5)==back
    assert changed(prior,image())>30
    click(dock);stop=phase();QTest.qWait(550);assert phase()==stop and not window.property("creationOpen")
    click(dock);build=find(frame,"creationStationTextureBuild");specimen=find(build,"creationStationTextureSpecimen")
    wait_until(lambda:phase()>stop+.15,"reopen resumes only while visible")
    click(find(build,"creationStationCausticStatic"));QTest.qWait(250)
    assert not build.property("causticClockRunning") and not draft.property("causticMotionEnabled")
    assert draft.property("recipe").toVariant()==recipe
    print("PASS: shallow blue caustic light and thin curved network, actual moving pixels, pause/controls, independent water state, Shape/Form holes, hidden timer suspension")
