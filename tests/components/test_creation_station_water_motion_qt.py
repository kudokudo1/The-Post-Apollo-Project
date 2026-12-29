#!/usr/bin/env python3
"""Native moving water surface, actual frames and timer lifecycle."""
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
    window.resize(1340,900)
    window.setProperty("workshopWidth",980)
    window.setProperty("workshopHeight",740)
    QTest.qWait(100)
    frame=find(window,"creationStationWidgetFrame")
    dock=find(window,"postApolloCreationStationButton")
    click(dock)
    click(find(frame,"creationStationMode_textures"))
    click(find(frame,"creationStationMagickMode_textures"))
    build=find(frame,"creationStationTextureBuild")
    draft=find(frame,"creationStationTextureDraft")
    specimen=find(build,"creationStationTextureSpecimen")
    click(find(build,"creationStationTexturePreset_water"))
    recipe=draft.property("recipe").toVariant()
    click(find(build,"creationStationTexturePreview_relief"))
    actual=find(specimen,"creationStationMaterialRelief")
    def phase():return draft.property("waterPhase")
    def scene():return actual.property("scene").toVariant()
    def image():
        p=specimen.mapToScene(QPointF(3,3))
        return window.grabWindow().copy(round(p.x()),round(p.y()),int(specimen.width())-6,int(specimen.height())-6)
    def changed(a,b):
        return sum(a.pixel(x,y)!=b.pixel(x,y) for y in range(0,a.height(),2) for x in range(0,a.width(),2))
    wait_until(lambda:bool(scene()),"static surface")
    assert not actual.property("waterClockRunning")
    assert scene()["waterPhase"] is None
    play=find(build,"creationStationWaterPlay")
    click(play)
    assert actual.property("waterClockRunning")
    wait_until(lambda:phase()>.12 and scene() and scene()["waterPhase"] is not None,"first actual moving frame")
    before=scene();before_image=image()
    wait_until(lambda:scene() and scene()["waterPhase"]>before["waterPhase"]+.25,"actual wave frame advances")
    later=scene();later_image=image()
    assert before["points"]!=later["points"]
    assert before["bounds"]==later["bounds"]
    assert changed(before_image,later_image)>60
    click(play)
    assert not actual.property("waterClockRunning")
    QTest.qWait(230)
    stopped=phase();paused=scene();paused_image=image();count=actual.property("frameCount")
    QTest.qWait(540)
    assert phase()==stopped and actual.property("frameCount")==count and scene()==paused and image()==paused_image
    # Paused controls move a real snapshot but not its time. Speed changes
    # the rate when running; amplitude and Flow change actual surface.
    for key,fraction in (("amplitude",.22),("flow",.14),("speed",.82)):
        slider=find(build,"creationStationWaterSlider_"+key)
        old=draft.property("waterSettings").toVariant()[key]
        prev=scene()["points"]
        click(slider,slider.width()*fraction,slider.height()/2)
        assert draft.property("waterSettings").toVariant()[key]!=old
        QTest.qWait(180)
        assert phase()==stopped
        if key!="speed":assert scene()["points"]!=prev,key
    assert draft.property("recipe").toVariant()==recipe
    click(play)
    wait_until(lambda:phase()>stopped+.15,"resume moves from retained phase")
    # Leaving either the 3D dimension or the workspace retires the timer.
    click(find(build,"creationStationTexturePreview_flat"))
    stopped=phase();QTest.qWait(550);assert phase()==stopped
    assert visual_find(specimen,"creationStationMaterialRelief") is None
    click(find(build,"creationStationTexturePreview_relief"))
    actual=find(specimen,"creationStationMaterialRelief")
    wait_until(lambda:phase()>stopped+.15,"reenter 3D resumes")
    click(find(frame,"creationStationMode_surface"))
    stopped=phase();QTest.qWait(500);assert phase()==stopped
    canvas=find(frame,"creationStationCanvasDraft")
    assert canvas.chooseCorners("ellipse") and canvas.addNegativeHole() and canvas.addShape() and canvas.setPolygonSides(5)
    assert canvas.selectShape("base")
    click(find(frame,"creationStationMode_textures"))
    build=find(frame,"creationStationTextureBuild")
    specimen=find(build,"creationStationTextureSpecimen")
    actual=find(specimen,"creationStationMaterialRelief")
    wait_until(lambda:phase()>stopped+.15,"reenter Build resumes")
    click(find(build,"creationStationTexturePreview_shape"))
    wait_until(lambda:scene() and scene().get("domains") and len(scene()["domains"])==1,"moving selected shape")
    assert scene()["domains"][0]["id"]=="base"
    shapeframe=scene()["elements"];stopped=scene()["waterPhase"]
    wait_until(lambda:scene() and scene()["waterPhase"]>stopped+.15,"Shape renders new flow frame")
    assert scene()["elements"]!=shapeframe
    click(find(build,"creationStationTexturePreview_form"))
    wait_until(lambda:scene() and scene().get("domains") and len(scene()["domains"])==2,"moving Form")
    assert len(scene()["domains"][0]["holes"])==1 and actual.property("waterClockRunning")
    stopped=scene()["waterPhase"];form=scene()["elements"]
    wait_until(lambda:scene() and scene()["waterPhase"]>stopped+.15,"Form renders new flow frame")
    assert scene()["elements"]!=form
    click(dock)
    assert not window.property("creationOpen")
    stopped=phase();QTest.qWait(650);assert phase()==stopped
    click(dock)
    build=find(frame,"creationStationTextureBuild")
    specimen=find(build,"creationStationTextureSpecimen")
    actual=find(specimen,"creationStationMaterialRelief")
    wait_until(lambda:phase()>stopped+.15,"visible station resumes")
    click(find(build,"creationStationWaterStatic"))
    QTest.qWait(350);assert not draft.property("waterMotionEnabled") and not actual.property("waterClockRunning")
    assert scene()["waterPhase"] is None
    assert draft.property("recipe").toVariant()==recipe
    print("PASS: real moving 3D surface and pixels, pause/resume, controls, stable frame, selected Shape/Form, zero hidden work and unchanged static recipe")
