#!/usr/bin/env python3
"""Native concave Star relief, exact Form apertures and Positive pigment."""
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
        for _ in range(90):
            if predicate():return
            QTest.qWait(70)
        assert predicate(),what
    def inside(poly,p):
        result=False;x,y=p
        for a,b in zip(poly,poly[1:]+poly[:1]):
            if (a[1]>y)!=(b[1]>y) and x<(b[0]-a[0])*(y-a[1])/(b[1]-a[1])+a[0]:result=not result
        return result
    window.resize(1340,900);window.setProperty("workshopWidth",980);window.setProperty("workshopHeight",740)
    QTest.qWait(100)
    frame=find(window,"creationStationWidgetFrame");dock=find(window,"postApolloCreationStationButton")
    click(dock);click(find(frame,"creationStationMode_surface"))
    canvas=find(frame,"creationStationCanvasDraft")
    assert canvas.chooseCorners("star") and canvas.setStarPoints(4) and canvas.setStarInner(453) and canvas.setStarCurved(True)
    assert canvas.addPositiveLayer("#e12b41")
    for key,v in (("contour","star"),("starPoints",5),("starInner",480),("starCurved",False),("insetX",100),("insetY",100)):
        assert canvas.setPositiveParameter(key,v),key
    assert canvas.addNegativeHole()
    for key,v in (("kind","star"),("starPoints",4),("starInner",380),("starCurved",True),("width",260),("height",260),("rotation",37)):
        assert canvas.setNegativeParameter(key,v),key
    click(find(frame,"creationStationMode_textures"));click(find(frame,"creationStationMagickMode_textures"))
    build=find(frame,"creationStationTextureBuild");draft=find(frame,"creationStationTextureDraft")
    specimen=find(build,"creationStationTextureSpecimen")
    click(find(build,"creationStationTexturePreset_honeycomb"));click(find(build,"creationStationTexturePreview_relief"))
    actual=find(specimen,"creationStationMaterialRelief")
    def scene():
        value=actual.property("scene")
        return value.toVariant() if hasattr(value,"toVariant") else value
    click(find(build,"creationStationTexturePreview_shape"))
    wait_until(lambda:scene() and scene().get("domains"),"actual concave 3D shape")
    d=scene()["domains"][0]
    assert len(d["outer"]["poly"])==64 and len(d["outer"]["pieces"])>1 and not d["holes"]
    height=find(build,"creationStationReliefSlider_height");click(height,height.width()/2,height.height()/2)
    val=draft.property("reliefSettings").toVariant()["height"]
    for _ in range(int(abs(val))):QTest.keyClick(window,Qt.Key_Left if val>0 else Qt.Key_Right)
    tilt=find(build,"creationStationReliefSlider_tilt");click(tilt,2,tilt.height()/2);QTest.qWait(220)
    assert draft.property("reliefSettings").toVariant()["height"]==0
    def pixel(x,y):
        p=actual.mapToScene(QPointF(actual.property("renderOffsetX")+x*actual.property("renderScale"),
                                      actual.property("renderOffsetY")+y*actual.property("renderScale")))
        return window.grabWindow().pixelColor(round(p.x()),round(p.y()))
    d=scene()["domains"][0];back=pixel(d["x"]+.07*d["width"],d["y"]+.07*d["height"])
    assert pixel(d["centerX"],d["centerY"])!=back
    assert pixel(d["centerX"],d["y"]+.13*d["height"])!=back
    click(find(build,"creationStationTexturePreview_form"))
    wait_until(lambda:scene() and scene().get("domains") and len(scene()["domains"][0]["holes"])==1,"concave Form actual holes")
    d=scene()["domains"][0];assert len(d["holes"][0]["poly"])==64 and len(d["positive"][0]["poly"])==10
    import math
    tip=d["holes"][0]["poly"][0]
    # First star tip points upward before rotation; positive clockwise 37°
    # in y-down coordinates places it right of its own unchanged center.
    assert tip[0]>d["centerX"] and tip[1]<d["centerY"]
    assert abs(math.degrees(math.atan2(tip[0]-d["centerX"],d["centerY"]-tip[1]))-37)<1e-6
    back=pixel(d["x"]+.07*d["width"],d["y"]+.07*d["height"])
    assert pixel(d["centerX"],d["centerY"])==back,"true star aperture"
    assert pixel(d["centerX"],d["y"]+.13*d["height"])!=back
    red=[e for e in scene()["elements"] if e["kind"]=="facet" and e["pigment"]=="#e12b41"]
    assert len(red)>20
    assert any(pixel(sum(v["x"] for v in e["vertices"])/3,sum(v["y"] for v in e["vertices"])/3).red()>
               pixel(sum(v["x"] for v in e["vertices"])/3,sum(v["y"] for v in e["vertices"])/3).blue()+20 for e in red)
    if os.environ.get("STAR_RELIEF_CAPTURE"):
        p=specimen.mapToScene(QPointF(2,2))
        window.grabWindow().copy(round(p.x()),round(p.y()),int(specimen.width())-4,int(specimen.height())-4).save(os.environ["STAR_RELIEF_CAPTURE"])
    # Actual raised strands are clipped by the concave outer and hole
    # contours before projection; their endpoints cannot cross cutouts.
    click(find(build,"creationStationTexturePreset_fur"))
    height=find(build,"creationStationReliefSlider_height");click(height,height.width()*.82,height.height()/2)
    wait_until(lambda:scene() and scene().get("strands") and len(scene()["strands"])>100,"actual clipped 3D fibres")
    d=scene()["domains"][0]
    for a,b in scene()["strands"]:
        p=((a["x"]+b["x"])/2,(a["y"]+b["y"])/2)
        assert inside(d["outer"]["poly"],p) and not inside(d["holes"][0]["poly"],p),p
    # More than ten points remains a true concave geometric contour.
    click(find(frame,"creationStationMode_surface"))
    assert canvas.setStarPoints(32) and canvas.setStarCurved(True)
    click(find(frame,"creationStationMode_textures"))
    build=find(frame,"creationStationTextureBuild");specimen=find(build,"creationStationTextureSpecimen")
    click(find(build,"creationStationTexturePreset_honeycomb"))
    actual=find(specimen,"creationStationMaterialRelief")
    click(find(build,"creationStationTexturePreview_shape"))
    wait_until(lambda:scene() and scene().get("domains") and len(scene()["domains"][0]["outer"]["poly"])==512,"32-point curved 3D geometry")
    assert len(scene()["elements"])>1000
    print("PASS: actual concave 3D Star silhouette, true Negative aperture, independent Positive Star pigment, clipped actual fibres, 32-point curved geometry")
