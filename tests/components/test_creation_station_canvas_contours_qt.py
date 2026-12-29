#!/usr/bin/env python3
"""Native actual ellipse and regular polygon geometry across composed Canvas."""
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
with tempfile.TemporaryDirectory(prefix="creation-canvas-") as temp:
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



    import math
    frame=find(window,"creationStationWidgetFrame")
    click(find(window,"postApolloCreationStationButton"))
    click(find(frame,"creationStationMode_surface"))
    click(find(frame,"creationStationCanvasMode_shape"))
    draft=find(frame,"creationStationCanvasDraft")
    pane=find(frame,"creationStationCanvasPane")
    specimen=find(pane,"creationStationCanvasSpecimen")
    def records():return draft.property("shapes").toVariant()
    def ready(item):
        for _ in range(50):
            QTest.qWait(20)
            if item.property("ready"):break
        assert item.property("ready")
        QTest.qWait(80)
    def pixel(item,x,y):
        p=item.mapToScene(QPointF(x,y))
        return window.grabWindow().pixelColor(round(p.x()),round(p.y()))
    def centered(item):return pixel(item,item.width()/2,item.height()/2)
    def outside(item):return pixel(item,-2,-2)
    def assert_ellipse(item):
        ready(item)
        assert item.property("elliptical") and item.width()>item.height()*1.5
        assert pixel(item,item.width()*.12,item.height()*.15)==outside(item)
        assert centered(item)!=outside(item)
    # Exact unequal-axis ellipse samples differ from an ordinary capsule.
    assert draft.setRadius(90)
    assert specimen.width()>specimen.height()*1.5
    capsule=pixel(specimen,specimen.width()*.12,specimen.height()*.15)
    assert capsule!=outside(specimen)
    buttons=[find(pane,"creationStationCanvasCorner_"+key) for key in ("rounded","chamfered","ellipse","polygon","star")]
    assert [b.property("labelText") for b in buttons]==["Radius","Chamfered","Ellipse","Polygon","Star"]
    click(buttons[2]);assert draft.property("cornerMode")=="ellipse"
    assert_ellipse(specimen)
    assert not find(pane,"creationStationCanvasSlider_radius").isVisible()
    assert (draft.property("logicalWidth"),draft.property("logicalHeight"))==(320,180)
    # Full texture + Positive + Format still obey the actual outer mask.
    before=window.grabWindow()
    assert draft.applyTexture({"density":950,"strength":900,"mottle":700})
    ready(specimen)
    after=window.grabWindow()
    p=specimen.mapToScene(QPointF(0,0))
    x,y=round(p.x()),round(p.y());w,h=int(specimen.width()),int(specimen.height())
    assert before.copy(x+w//3,y+h//3,w//3,h//3)!=after.copy(x+w//3,y+h//3,w//3,h//3)
    assert_ellipse(specimen)
    assert draft.addPositiveLayer("#e12b41")
    assert draft.setPositiveParameter("insetX",0) and draft.setPositiveParameter("insetY",0)
    ready(specimen);assert centered(specimen).name()=="#e12b41"
    assert_ellipse(specimen)
    assert draft.addNegativeHole()
    ready(specimen);assert centered(specimen)==outside(specimen)
    assert pixel(specimen,specimen.width()*.12,specimen.height()*.15)==outside(specimen)
    click(find(frame,"creationStationCanvasMode_format"))
    tools=find(frame,"creationStationCanvasFormatPane")
    click(find(tools,"creationStationFormatHeader_top"))
    click(find(tools,"creationStationFormatDividerToggle"))
    ready(specimen)
    assert centered(specimen)==outside(specimen)
    assert pixel(specimen,specimen.width()*.12,specimen.height()*.15)==outside(specimen)
    assert find(frame,"creationStationFormatHeading_base").isVisible()
    assert draft.removeNegativeHole()
    click(find(tools,"creationStationFormatReset"))
    assert draft.clearTextureSnapshot()
    assert draft.removePositiveLayer()
    click(find(frame,"creationStationCanvasMode_shape"))
    # Real polygon topology, from 5–10, 12/13 and 64 sides.
    click(find(frame,"creationStationCanvasCorner_polygon"))
    assert draft.property("polygonSides")==6
    slider=find(frame,"creationStationCanvasSlider_sides")
    assert slider.property("minimumValue")==3 and slider.property("maximumValue")==64
    click(slider,slider.width()*.18,slider.height()/2)
    assert draft.property("polygonSides")>10
    def vertices(n,w,h):
        raw=[(math.cos(-math.pi/2+i*2*math.pi/n),math.sin(-math.pi/2+i*2*math.pi/n)) for i in range(n)]
        lo_x=min(x for x,y in raw);hi_x=max(x for x,y in raw)
        lo_y=min(y for x,y in raw);hi_y=max(y for x,y in raw)
        return [((x-lo_x)*w/(hi_x-lo_x),(y-lo_y)*h/(hi_y-lo_y)) for x,y in raw]
    for n in (3,4,5,6,7,8,9,10,12,13,64):
        assert draft.setPolygonSides(n)
        ready(specimen);assert specimen.property("effectivePolygonSides")==n
        w,h=specimen.width(),specimen.height()
        v=vertices(n,w,h)
        cx=sum(x for x,y in v)/n;cy=sum(y for x,y in v)/n
        back=outside(specimen)
        # Each exact geometric edge has filled pixels inward and transparent
        # pixels outward. The shared painter is tested, not only its count.
        for i,(ax,ay) in enumerate(v):
            bx,by=v[(i+1)%n];mx,my=(ax+bx)/2,(ay+by)/2
            dx,dy=cx-mx,cy-my;norm=math.hypot(dx,dy)
            dx,dy=dx/norm*5,dy/norm*5
            assert pixel(specimen,mx+dx,my+dy)!=back,(n,i,"inside")
            assert pixel(specimen,mx-dx,my-dy)==back,(n,i,"outside")
    assert not draft.setPolygonSides(65) and not draft.setPolygonSides(2)
    # Actual inset stroke is visible at the polygon edge as Format changes
    # width and ink; outside edge and inner fill retain their own pixels.
    assert draft.setPolygonSides(6)
    click(find(frame,"creationStationCanvasMode_format"))
    tools=find(frame,"creationStationCanvasFormatPane")
    border_width=find(tools,"creationStationFormatBorderWidth")
    click(border_width,border_width.width()*.76,border_width.height()/2)
    swatch=find(tools,"creationStationFormatBorderColor_red")
    swatch.forceActiveFocus();QTest.qWait(50);click(swatch)
    ready(specimen)
    frame_item=find(frame,"creationStationCanvasFormatFrame_base")
    ink=frame_item.property("borderColor")
    assert frame_item.property("borderWidth")>=5
    v=vertices(6,specimen.width(),specimen.height())
    mx,my=(v[0][0]+v[1][0])/2,(v[0][1]+v[1][1])/2
    cx,cy=specimen.width()/2,specimen.height()/2
    dx,dy=cx-mx,cy-my;norm=math.hypot(dx,dy);dx/=norm;dy/=norm
    assert any(abs(pixel(specimen,mx+dx*t,my+dy*t).red()-ink.red())<15 and
               abs(pixel(specimen,mx+dx*t,my+dy*t).green()-ink.green())<15 and
               abs(pixel(specimen,mx+dx*t,my+dy*t).blue()-ink.blue())<15 for t in (1,2,3,4))
    assert pixel(specimen,mx-dx*5,my-dy*5)==outside(specimen)
    click(find(tools,"creationStationFormatReset"))
    click(find(frame,"creationStationCanvasMode_shape"))
    assert draft.setPolygonSides(13)
    click(find(frame,"creationStationCanvasCorner_rounded"))
    assert draft.property("cornerRadius")==90
    click(find(frame,"creationStationCanvasCorner_polygon"))
    assert draft.property("polygonSides")==13
    # Independent shape remembers its own contour and side count.
    click(find(frame,"creationStationCanvasAddShape"))
    click(find(frame,"creationStationCanvasCorner_ellipse"))
    assert records()[0]["polygonSides"]==13 and records()[1]["ellipse"]
    assert draft.removeShape()
    assert records()[0]["polygonSides"]==13
    click(find(frame,"creationStationCanvasCorner_ellipse"))
    assert draft.property("ellipse") and not draft.property("polygonSides")
    # Shape and Form preview share the real contour, and Form includes holes.
    assert draft.addPositiveLayer("#e12b41")
    assert draft.addNegativeHole()
    click(find(frame,"creationStationMode_textures"))
    click(find(frame,"creationStationMagickMode_textures"))
    click(find(frame,"creationStationTexturePreview_shape"))
    preview=find(frame,"creationStationTextureGeometryShape_base")
    assert_ellipse(preview)
    click(find(frame,"creationStationTexturePreview_form"))
    preview=find(frame,"creationStationTextureGeometryShape_base")
    ready(preview)
    assert preview.property("elliptical") and centered(preview)==outside(preview)
    assert pixel(preview,preview.width()*.12,preview.height()*.15)==outside(preview)
    click(find(frame,"creationStationMode_surface"))
    assert draft.removeNegativeHole() and draft.removePositiveLayer()
    click(find(frame,"creationStationCanvasMode_shape"))
    specimen=find(frame,"creationStationCanvasSpecimen")
    click(find(frame,"creationStationCanvasCorner_star"))
    ready(specimen)
    assert records()[0]["starPoints"]==4 and records()[0]["starInner"]==453 and records()[0]["starCurved"]
    assert draft.applyTexture({"density":950,"strength":900,"mottle":700})
    assert draft.addPositiveLayer("#e12b41")
    assert draft.setPositiveParameter("insetX",0) and draft.setPositiveParameter("insetY",0)
    ready(specimen)
    w,h=specimen.width(),specimen.height()
    assert centered(specimen).name()=="#e12b41"
    assert pixel(specimen,w*.16,h*.16)==outside(specimen)
    # Weather curve has a specific shallow inward bowl: inside straight arm
    # tip, outside curved diagonal, unlike a regular 4-point polygon.
    assert pixel(specimen,w*.5,h*.10).name()=="#e12b41"
    curved=window.grabWindow()
    click(find(frame,"creationStationCanvasStarCurved"))
    ready(specimen)
    straight=window.grabWindow()
    assert straight!=curved and records()[0]["starCurved"] is False
    points=find(frame,"creationStationCanvasSlider_points")
    click(points,points.width()*.23,points.height()/2)
    assert records()[0]["starPoints"]>4
    inner=find(frame,"creationStationCanvasSlider_inner")
    click(inner,inner.width()*.7,inner.height()/2)
    assert records()[0]["starInner"]>550
    assert not draft.setStarPoints(33) and not draft.setStarInner(99)
    assert draft.setStarPoints(4) and draft.setStarInner(453) and draft.setStarCurved(True)
    click(find(frame,"creationStationCanvasMode_holes"))
    click(find(frame,"creationStationNegativeAddHole"))
    ready(specimen);assert centered(specimen)==outside(specimen)
    negative=find(frame,"creationStationNegativeTools")
    click(find(negative,"creationStationNegativeKind_polygon"))
    assert draft.setNegativeParameter("polygonSides",3)
    ready(specimen);assert centered(specimen)==outside(specimen)
    assert pixel(specimen,w*.39,h*.39).name()=="#e12b41"
    click(find(negative,"creationStationNegativeKind_star"))
    ready(specimen);assert centered(specimen)==outside(specimen)
    assert pixel(specimen,w*.39,h*.39).name()=="#e12b41"
    assert draft.setNegativeParameter("starPoints",7) and draft.setNegativeParameter("starInner",700)
    click(find(negative,"creationStationNegativeStarCurved"))
    ready(specimen);assert centered(specimen)==outside(specimen)
    assert records()[0]["negativeHoles"][0]["starCurved"] is False
    retained=records()[0]["negativeHoles"]
    click(find(frame,"creationStationMode_textures"))
    click(find(frame,"creationStationTexturePreview_form"))
    form=find(frame,"creationStationTextureGeometryShape_base")
    ready(form);assert centered(form)==outside(form)
    assert pixel(form,form.width()*.16,form.height()*.16)==outside(form)
    click(find(frame,"creationStationTexturePreview_shape"))
    form=find(frame,"creationStationTextureGeometryShape_base")
    ready(form);assert centered(form)!=outside(form)
    click(find(frame,"creationStationMode_surface"))
    assert records()[0]["negativeHoles"]==retained
    click(find(frame,"creationStationCanvasMode_shape"))
    click(find(frame,"creationStationCanvasAddShape"))
    assert records()[1]["starPoints"]==0 and records()[0]["starPoints"]==4
    assert draft.removeShape()
    assert draft.removeNegativeHole() and draft.removePositiveLayer() and draft.clearTextureSnapshot()
    # Existing look archive cannot silently serialize a new contour.
    assert frame.loadOriginalLook()
    assert draft.property("cornerMode")=="square"
    click(find(frame,"creationStationCanvasCorner_ellipse"))
    assert frame.property("lookSaveBlock")=="ELLIPSE/POLYGON NOT IN LOOK SCHEMA"
    assert frame.property("currentLookDocument") is None
    # Existing captured look path renders actual ellipse as well.
    specimen=find(frame,"creationStationCanvasSpecimen")
    ready(specimen)
    look=find(frame,"creationStationCanvasLookSpecimen")
    assert look.property("surfaceItem").property("elliptical")
    assert specimen.property("elliptical")
    assert pixel(specimen,specimen.width()*.12,specimen.height()*.15)==outside(specimen)
    # The canonical captured black fill is exactly the preview's background;
    # its real cyan border (not a center-color difference) witnesses geometry.
    border=[pixel(specimen,specimen.width()/2,y) for y in range(0,4)]
    assert any(c!=outside(specimen) for c in border)
    click(find(frame,"creationStationCanvasCorner_polygon"))
    ready(specimen)
    assert frame.property("lookSaveBlock")=="ELLIPSE/POLYGON NOT IN LOOK SCHEMA"
    assert specimen.property("effectivePolygonSides")==13
    click(find(frame,"creationStationCanvasCorner_star"))
    ready(specimen)
    assert frame.property("lookSaveBlock")=="STAR NOT IN LOOK SCHEMA"
    assert frame.property("currentLookDocument") is None
    assert look.property("surfaceItem").property("starContour")
    assert pixel(specimen,specimen.width()*.16,specimen.height()*.16)==outside(specimen)
    assert frame.loadOriginalLook() and draft.property("cornerMode")=="square"
    window.close()
print("PASS: true unequal-axis ellipse vs capsule, exact native n-gon edges 3–64, curved/straight Star and polygon/star Negative holes, full texture/Positive/Negative/Format alpha, independent shape state, Shape/Form and guarded Original")
