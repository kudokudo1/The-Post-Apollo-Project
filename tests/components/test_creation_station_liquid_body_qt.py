#!/usr/bin/env python3
"""Native closed deforming liquid body and actual 3D droplets."""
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
        for _ in range(75):
            if predicate():return
            QTest.qWait(70)
        assert predicate(),what
    window.resize(1340,900);window.setProperty("workshopWidth",980);window.setProperty("workshopHeight",740)
    QTest.qWait(100)
    frame=find(window,"creationStationWidgetFrame");dock=find(window,"postApolloCreationStationButton")
    click(dock);click(find(frame,"creationStationMode_textures"));click(find(frame,"creationStationMagickMode_textures"))
    build=find(frame,"creationStationTextureBuild");draft=find(frame,"creationStationTextureDraft")
    specimen=find(build,"creationStationTextureSpecimen")
    click(find(frame,"creationStationTexturePreset_water"));recipe=draft.property("recipe").toVariant()
    click(find(build,"creationStationTexturePreview_relief"));actual=find(specimen,"creationStationMaterialRelief")
    def phase():return draft.property("waterPhase")
    def scene():return actual.property("scene").toVariant()
    def image():
        p=specimen.mapToScene(QPointF(3,3))
        return window.grabWindow().copy(round(p.x()),round(p.y()),int(specimen.width())-6,int(specimen.height())-6)
    def changed(a,b):
        return sum(a.pixel(x,y)!=b.pixel(x,y) for y in range(0,a.height(),2) for x in range(0,a.width(),2))
    body=find(build,"creationStationWaterGeometry_body");surface=find(build,"creationStationWaterGeometry_surface")
    assert surface.property("selected")
    click(body);assert body.property("selected") and actual.property("bodyActive")
    wait_until(lambda:scene() and scene().get("liquidBody"),"actual closed body")
    a=scene()
    assert len(a["meshes"])==7 and len(a["droplets"])==6
    assert any(v["z"]>.8 for row in a["meshes"][0]["rows"] for v in row)
    assert any(v["z"]<-.8 for row in a["meshes"][0]["rows"] for v in row)
    assert not actual.property("waterClockRunning")
    # Higher gloss under an actual local directional light; capture the
    # true native rounded geometry rather than a composited illustration.
    gloss=find(build,"creationStationReliefSlider_gloss")
    click(gloss,gloss.width()*.77,gloss.height()/2)
    wait_until(lambda:bool(scene()),"lit body")
    QTest.qWait(180)
    static=image()
    if os.environ.get("LIQUID_BODY_CAPTURE"):static.save(os.environ["LIQUID_BODY_CAPTURE"])
    background=static.pixelColor(3,3)
    assert static.pixelColor(static.width()//2,static.height()//2)!=background
    assert static.pixelColor(3,static.height()//2)==background
    play=find(build,"creationStationWaterPlay");click(play)
    wait_until(lambda:scene() and scene().get("liquidBody") and scene()["waterPhase"]>.2,"moving body")
    old=scene();old_img=image()
    wait_until(lambda:scene() and scene()["waterPhase"]>old["waterPhase"]+.22,"body frame advances")
    new=scene();assert old["meshes"]!=new["meshes"] and old["droplets"]!=new["droplets"] and old["bounds"]==new["bounds"]
    assert changed(old_img,image())>75
    click(play);QTest.qWait(250)
    stopped=phase();still=scene();img=image();QTest.qWait(500)
    assert phase()==stopped and scene()==still and image()==img
    # Body deformation is distinct from a flat surface: zero is a smooth
    # closed sphere, negative and positive alter actual radial geometry.
    height=find(build,"creationStationReliefSlider_height")
    click(height,height.width()/2,height.height()/2)
    val=draft.property("reliefSettings").toVariant()["height"]
    for _ in range(int(abs(val))):QTest.keyClick(window,Qt.Key_Left if val>0 else Qt.Key_Right)
    QTest.qWait(180);assert draft.property("reliefSettings").toVariant()["height"]==0
    assert all(abs((v["x"]**2+v["y"]**2+v["z"]**2)**.5-.88)<1e-6 for row in scene()["meshes"][0]["rows"] for v in row)
    click(height,height.width()*.1,height.height()/2);QTest.qWait(180);recessed=scene()["meshes"][0]
    click(height,height.width()*.88,height.height()/2);QTest.qWait(180);assert scene()["meshes"][0]!=recessed
    # Existing registered Shape/Form targets use their genuine surface
    # geometry, never a fake clipped orb. Body choice remains retained.
    click(find(build,"creationStationTexturePreview_shape"))
    wait_until(lambda:scene() and scene().get("domains"),"actual selected shape surface")
    assert not actual.property("bodyActive") and not body.isEnabled() and draft.property("waterGeometry")=="body"
    click(find(build,"creationStationTexturePreview_form"))
    wait_until(lambda:scene() and scene().get("domains"),"actual Form surface")
    assert not actual.property("bodyActive")
    click(find(build,"creationStationTexturePreview_form"))
    wait_until(lambda:scene() and scene().get("liquidBody"),"return to retained body")
    assert actual.property("bodyActive") and body.property("selected")
    click(play);wait_until(lambda:phase()>stopped+.2,"resumed body")
    click(dock);stop=phase();QTest.qWait(550);assert phase()==stop and not window.property("creationOpen")
    assert draft.property("recipe").toVariant()==recipe
    print("PASS: actual closed deforming liquid body mesh, visible 3D moving droplets and pixels, signed deformation, pause, retained independent target/surface selection, hidden clock retired")
