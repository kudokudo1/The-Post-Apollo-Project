#!/usr/bin/env python3
"""Native independent surface assembly with actual pointer and rendered geometry."""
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


    frame=find(window,"creationStationWidgetFrame")
    click(find(window,"postApolloCreationStationButton"))
    click(find(frame,"creationStationMode_surface"))
    click(find(frame,"creationStationCanvasMode_shape"))
    draft=find(frame,"creationStationCanvasDraft")
    pane=find(frame,"creationStationCanvasPane")
    preview=find(pane,"creationStationCanvasPreviewArea")
    base=find(pane,"creationStationCanvasSpecimen")
    def shapes():return draft.property("shapes").toVariant()
    original=shapes()[0]
    assert len(shapes())==1 and draft.property("selectedShapeId")=="base"
    assert not find(pane,"creationStationCanvasRemoveShape").isEnabled()
    assert not draft.removeShape() and draft.setOffset("x",40) and draft.setOffset("x",0)
    click(find(pane,"creationStationCanvasAddShape"))
    assert draft.property("selectedShapeId")=="shape-1" and len(shapes())==2
    right=find(pane,"creationStationCanvasSpecimen_shape-1")
    assert right.x()>base.x()+base.width()
    before=shapes()[1]
    for key,fraction in (("width",.24),("height",.37),("x",.78),("y",.38)):
        slider=find(pane,"creationStationCanvasSlider_"+key)
        click(slider,slider.width()*fraction,slider.height()/2)
    edited=shapes()[1]
    assert all(edited[k]!=before[k] for k in ("logicalWidth","logicalHeight","centerX","centerY"))
    assert shapes()[0]==original
    # Exact equal width/height, then the actual native Radius slider reaches
    # half the dimension: the independently registered surface is a circle.
    assert draft.setDimension("width",180) and draft.setDimension("height",180)
    slider=find(pane,"creationStationCanvasSlider_radius")
    click(slider,slider.width()-2,slider.height()/2)
    assert draft.property("cornerRadius")==90
    assert abs(right.width()-right.height())<.1
    assert abs(right.property("radius")-right.width()/2)<.1
    # Distinct left shape defaults opposite the base and is independently editable.
    click(find(pane,"creationStationCanvasAddShape"))
    assert draft.property("selectedShapeId")=="shape-2" and len(shapes())==3
    left=find(pane,"creationStationCanvasSpecimen_shape-2")
    assert left.x()+left.width()<base.x()
    assert draft.setDimension("width",160) and draft.setDimension("height",160)
    click(find(pane,"creationStationCanvasCorner_chamfered"))
    assert left.property("chamfered")
    left_state=shapes()[2]
    # Back to radius, then use the true circle on the other side.
    click(find(pane,"creationStationCanvasCorner_rounded"))
    slider=find(pane,"creationStationCanvasSlider_radius")
    click(slider,slider.width()-2,slider.height()/2)
    assert draft.property("cornerRadius")==80 and not left.property("chamfered")
    assert shapes()[0]==original and shapes()[1]["cornerRadius"]==90
    shot=window.grabWindow()
    def pixel(item,x,y):
        p=item.mapToScene(QPointF(x,y));return shot.pixelColor(round(p.x()),round(p.y()))
    for shape in (left,right):
        c=shape.width()/2
        assert pixel(shape,c,c)!=pixel(shape,1,1)
        assert pixel(shape,1,1)==pixel(shape,-2,-2),"circle corner must be actual backdrop"
    # All three use one preview scale and their logical offsets agree.
    scale=preview.property("previewScale")
    for record,rendered in zip(shapes(),(base,right,left)):
        assert abs(rendered.width()-record["logicalWidth"]*scale)<.1
        assert abs(rendered.height()-record["logicalHeight"]*scale)<.1
        assert abs(rendered.x()+rendered.width()/2-base.x()-base.width()/2-record["centerX"]*scale)<.1
        assert abs(rendered.y()+rendered.height()/2-base.y()-base.height()/2-record["centerY"]*scale)<.1
    # The same Texture button is scoped to the selected independent shape.
    click(find(pane,"creationStationCanvasApplyTexture"))
    assert draft.property("textureEnabled") and shapes()[2]["textureEnabled"]
    assert not shapes()[0]["textureEnabled"] and not shapes()[1]["textureEnabled"]
    assert find(left,"creationStationCanvasAppliedTexture_shape-2")
    click(find(pane,"creationStationCanvasShape_shape-1"))
    assert draft.property("selectedShapeId")=="shape-1" and draft.property("cornerRadius")==90
    assert not draft.property("textureEnabled")
    before=shapes()
    for mode in ("layers","holes","format","shape"):
        click(find(frame,"creationStationCanvasMode_"+mode))
        assert shapes()==before
        assert find(frame,"creationStationCanvasSpecimen_shape-1")==right
        assert find(frame,"creationStationCanvasSpecimen_shape-2")==left
    for _ in range(3):click(find(pane,"creationStationCanvasAddShape"))
    assert len(shapes())==6 and not draft.addShape()
    for _ in range(3):
        # remove last explicitly selected extra; base can never be removed.
        id_=shapes()[-1]["id"]
        click(find(pane,"creationStationCanvasShape_"+id_))
        click(find(pane,"creationStationCanvasRemoveShape"))
    assert shapes()==before
    click(find(pane,"creationStationCanvasShape_shape-1"))
    click(find(frame,"managedHeaderClose"))
    click(find(window,"postApolloCreationStationButton"))
    assert shapes()==before and draft.property("selectedShapeId")=="shape-1"
    click(find(frame,"creationStationCanvasRemoveShape"))
    assert [r["id"] for r in shapes()]==["base","shape-2"]
    assert shapes()[0]==before[0] and shapes()[1]==before[2]
    assert draft.property("selectedShapeId")=="base"
    assert find(frame,"creationStationCanvasSpecimen_shape-2")
    assert visual_find(frame,"creationStationCanvasSpecimen_shape-1") is None
    window.close()
print("PASS: actual independent bounded Shape assembly, central base plus two native circles, relative XY geometry, per-shape texture, stable identities and persistence")
